import base64
import binascii
from collections import deque
import csv
from datetime import timedelta
from functools import lru_cache
import hashlib
import json
import logging
from pathlib import Path
from threading import Lock
from time import monotonic
from uuid import UUID, uuid4

import httpx
from fastapi import APIRouter, File, Form, Header, HTTPException, Request, Response, UploadFile
from fastapi.responses import JSONResponse
from pydantic import ValidationError
from sqlalchemy import delete, select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.exc import IntegrityError

from app import local_model, model_api
from app.auth import CurrentUser, Reviewer, normalize_nickname, password_login, signup_email_account, unauthorized
from app.config import settings
from app.db import DB, now
from app.auth import AuthenticatedUser, restriction
from app.models import UserSanction
from app.models import PendingSignup, PortfolioSummary, SchoolVerification, User, UserCertification
from app.policy import CURRENT_POLICY_VERSIONS
from app.portfolio import AI_ANALYSIS_POLICY_VERSION, is_ai_analysis_consented, refresh_keywords
from app.schemas import AccessToken, BioAnalysis, CertificationInput, CertificationView, Credentials
from app.schemas import PortfolioLinksInput, PortfolioLinksView, Profile, ProfilePatch
from app.schemas import SchoolApplication, SchoolDecision, SchoolReview, ScoreBreakdown, SignupRegistration, SignupResponse
from app.scoring import compute_user_score_breakdown, recalculate_user_scores, settle_expired_team_evaluations

router = APIRouter(prefix="/v1", tags=["Account and school verification"])
logger = logging.getLogger(__name__)
CERTIFICATION_CATALOG = Path(__file__).resolve().parents[1] / "dataSet" / "nationalCerti.csv"
MAX_EVIDENCE_BYTES = 2 * 1024 * 1024

_signup_rate_lock = Lock()
_signup_rate_windows: dict[str, deque[float]] = {}


def reset_signup_rate_limiter() -> None:
    with _signup_rate_lock:
        _signup_rate_windows.clear()


def _enforce_signup_rate_limit(client_key: str) -> None:
    limit = settings.signup_rate_limit_per_minute
    if limit <= 0:
        return
    current = monotonic()
    cutoff = current - 60.0
    with _signup_rate_lock:
        bucket = _signup_rate_windows.setdefault(client_key, deque())
        while bucket and bucket[0] <= cutoff:
            bucket.popleft()
        if len(bucket) >= limit:
            raise HTTPException(429, "signup_rate_limited")
        bucket.append(current)


def detect_evidence_mime(data: bytes) -> str | None:
    if data.startswith(b"\xFF\xD8\xFF"):
        return "image/jpeg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    if data.startswith(b"%PDF-"):
        return "application/pdf"
    return None


def cleanup_expired_pending_signups(db) -> int:
    result = db.execute(
        update(PendingSignup)
        .where(PendingSignup.status == "PENDING", PendingSignup.expires_at <= now())
        .values(status="EXPIRED", evidence=None)
    )
    return result.rowcount or 0


def _validation_error_response(errors: list[dict]) -> JSONResponse:
    return JSONResponse(status_code=422, content={"detail": errors})


def _signup_request_hash(
    *,
    normalized_email: str,
    school_id: str,
    department: str,
    grade: int,
    academic_status: str,
    primary_role: str,
    normalized_name: str,
    consents: dict,
    evidence_sha256: str,
) -> str:
    canonical = json.dumps(
        {
            "email": normalized_email,
            "school_id": school_id,
            "department": department,
            "grade": grade,
            "academic_status": academic_status,
            "primary_role": primary_role,
            "nickname": normalized_name,
            "consents": consents,
            "evidence_sha256": evidence_sha256,
        },
        sort_keys=True,
        ensure_ascii=False,
    )
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


@router.post("/auth/signup", status_code=202, response_model=SignupResponse)
def signup(
    request: Request,
    db: DB,
    registration: str = Form(...),
    evidence: UploadFile = File(...),
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key"),
):
    client_host = request.client.host if request.client else "unknown"
    _enforce_signup_rate_limit(client_host)

    clean_key = idempotency_key.strip() if idempotency_key else None
    if clean_key == "":
        clean_key = None
    if clean_key is not None and len(clean_key) > 128:
        return _validation_error_response([
            {"loc": ["header", "Idempotency-Key"], "msg": "Idempotency-Key is too long", "type": "string_too_long"}
        ])

    try:
        raw_payload = json.loads(registration)
    except json.JSONDecodeError:
        return _validation_error_response([
            {"loc": ["body", "registration"], "msg": "invalid registration JSON", "type": "json_invalid"}
        ])
    if not isinstance(raw_payload, dict):
        return _validation_error_response([
            {"loc": ["body", "registration"], "msg": "registration must be a JSON object", "type": "model_type"}
        ])

    try:
        reg = SignupRegistration.model_validate(raw_payload)
    except ValidationError as exc:
        # Never echo raw password or user input in error responses.
        return _validation_error_response([
            {"loc": ["body", "registration", *err["loc"]], "msg": err["msg"], "type": err["type"]}
            for err in exc.errors()
        ])

    if (
        reg.consents.terms.policy_version != CURRENT_POLICY_VERSIONS["terms"]
        or reg.consents.privacy.policy_version != CURRENT_POLICY_VERSIONS["privacy"]
        or reg.consents.matching_notifications.policy_version != CURRENT_POLICY_VERSIONS["matching_notifications"]
    ):
        raise HTTPException(409, "policy_version_outdated")

    evidence_bytes = evidence.file.read(MAX_EVIDENCE_BYTES + 1)
    if len(evidence_bytes) == 0:
        return _validation_error_response([
            {"loc": ["body", "evidence"], "msg": "evidence file is required", "type": "value_error"}
        ])
    if len(evidence_bytes) > MAX_EVIDENCE_BYTES:
        raise HTTPException(413, "evidence_too_large")

    evidence_mime = detect_evidence_mime(evidence_bytes)
    if evidence_mime is None:
        return _validation_error_response([
            {"loc": ["body", "evidence"], "msg": "unsupported evidence file type", "type": "value_error"}
        ])

    normalized_email = reg.email.strip().lower()
    display_name, normalized_name = normalize_nickname(reg.nickname)
    evidence_sha256 = hashlib.sha256(evidence_bytes).hexdigest()
    consent_summary = {
        "terms": {"policy_version": reg.consents.terms.policy_version, "accepted": reg.consents.terms.accepted},
        "privacy": {"policy_version": reg.consents.privacy.policy_version, "accepted": reg.consents.privacy.accepted},
        "matching_notifications": {
            "policy_version": reg.consents.matching_notifications.policy_version,
            "accepted": reg.consents.matching_notifications.accepted,
        },
    }
    req_hash = _signup_request_hash(
        normalized_email=normalized_email,
        school_id=reg.school_id,
        department=reg.department,
        grade=reg.grade,
        academic_status=reg.academic_status,
        primary_role=reg.primary_role,
        normalized_name=normalized_name,
        consents=consent_summary,
        evidence_sha256=evidence_sha256,
    )

    cleanup_expired_pending_signups(db)

    pending: PendingSignup | None = None
    if clean_key is not None:
        existing = db.scalar(select(PendingSignup).where(PendingSignup.idempotency_key == clean_key))
        if existing is not None:
            if existing.request_hash != req_hash:
                db.commit()
                raise HTTPException(409, "idempotency_key_reused_with_different_payload")
            if existing.status in {"CONSUMED", "EXISTING_ACCOUNT"} or existing.consumed_user_id is not None:
                db.commit()
                return SignupResponse()
            pending = existing

    nickname_owner = db.scalar(select(User).where(User.normalized_name == normalized_name))
    if nickname_owner is not None and nickname_owner.email.strip().lower() != normalized_email:
        db.commit()
        raise HTTPException(409, "nickname_unavailable")

    current_time = now()
    recorded_at = current_time.isoformat()
    consents_record = {
        f"terms:{reg.consents.terms.policy_version}/{recorded_at}": {
            "accepted": reg.consents.terms.accepted,
            "recorded_at": recorded_at,
        },
        f"privacy:{reg.consents.privacy.policy_version}/{recorded_at}": {
            "accepted": reg.consents.privacy.accepted,
            "recorded_at": recorded_at,
        },
        f"matching_notifications:{reg.consents.matching_notifications.policy_version}/{recorded_at}": {
            "accepted": reg.consents.matching_notifications.accepted,
            "recorded_at": recorded_at,
        },
    }
    expires_at = current_time + timedelta(minutes=max(5, settings.signup_pending_ttl_minutes))

    if pending is None:
        pending = PendingSignup(
            signup_ref=uuid4(),
            idempotency_key=clean_key,
            request_hash=req_hash,
            email=reg.email,
            normalized_email=normalized_email,
            name=display_name,
            normalized_name=normalized_name,
            school_id=reg.school_id,
            department=reg.department,
            grade=reg.grade,
            academic_status=reg.academic_status,
            primary_role=reg.primary_role,
            consents=consents_record,
            evidence=evidence_bytes,
            evidence_sha256=evidence_sha256,
            evidence_mime=evidence_mime,
            status="PENDING",
            expires_at=expires_at,
        )
        db.add(pending)
        try:
            db.commit()
        except IntegrityError as exc:
            db.rollback()
            if clean_key is not None:
                existing = db.scalar(select(PendingSignup).where(PendingSignup.idempotency_key == clean_key))
                if existing is not None:
                    if existing.request_hash != req_hash:
                        raise HTTPException(409, "idempotency_key_reused_with_different_payload") from exc
                    if existing.status in {"CONSUMED", "EXISTING_ACCOUNT"} or existing.consumed_user_id is not None:
                        return SignupResponse()
                    pending = existing
                else:
                    raise HTTPException(503, "signup_unavailable") from exc
            else:
                raise HTTPException(503, "signup_unavailable") from exc
    else:
        pending.status = "PENDING"
        pending.evidence = evidence_bytes
        pending.consents = consents_record
        pending.expires_at = expires_at
        db.commit()

    signup_ref = pending.signup_ref
    try:
        auth_response = signup_email_account(reg.email, reg.password, signup_ref)
    except (httpx.RequestError, RuntimeError) as exc:
        refreshed = db.get(PendingSignup, signup_ref, populate_existing=True)
        if refreshed is not None and (refreshed.status == "CONSUMED" or refreshed.consumed_user_id is not None):
            return SignupResponse()
        if refreshed is not None:
            refreshed.status = "FAILED"
            refreshed.evidence = None
            db.commit()
        raise HTTPException(503, "auth_unavailable") from exc

    refreshed = db.get(PendingSignup, signup_ref, populate_existing=True)
    if refreshed is not None and (refreshed.status == "CONSUMED" or refreshed.consumed_user_id is not None):
        if refreshed.evidence is not None:
            refreshed.evidence = None
            db.commit()
        return SignupResponse()

    if auth_response.status_code == 429:
        if refreshed is not None:
            refreshed.status = "FAILED"
            refreshed.evidence = None
            db.commit()
        raise HTTPException(429, "auth_rate_limited")

    if 200 <= auth_response.status_code < 300:
        # Trigger did not consume signup_ref: email already exists in Auth. Do not overwrite or leak existence.
        if refreshed is not None:
            refreshed.status = "EXISTING_ACCOUNT"
            refreshed.evidence = None
            refreshed.response_status = 202
            refreshed.response_body = {"status": "EMAIL_CONFIRMATION_REQUIRED"}
            db.commit()
        return SignupResponse()

    error_text = ""
    try:
        err_json = auth_response.json()
        if isinstance(err_json, dict):
            error_text = " ".join(
                str(err_json.get(field, "")) for field in ("error_code", "code", "msg", "message", "error")
            ).lower()
    except ValueError:
        error_text = auth_response.text.lower()

    if auth_response.status_code in {400, 422} and (
        "email_exists" in error_text
        or "already_exists" in error_text
        or "already registered" in error_text
        or "user_already_exists" in error_text
    ):
        if refreshed is not None:
            refreshed.status = "EXISTING_ACCOUNT"
            refreshed.evidence = None
            refreshed.response_status = 202
            refreshed.response_body = {"status": "EMAIL_CONFIRMATION_REQUIRED"}
            db.commit()
        return SignupResponse()

    # Check if a concurrent signup claimed the nickname and caused trigger unique_violation.
    racing_owner = db.scalar(select(User).where(User.normalized_name == normalized_name))
    if racing_owner is not None and racing_owner.email.strip().lower() != normalized_email:
        if refreshed is not None:
            refreshed.status = "FAILED"
            refreshed.evidence = None
            db.commit()
        raise HTTPException(409, "nickname_unavailable")

    if refreshed is not None:
        refreshed.status = "FAILED"
        refreshed.evidence = None
        db.commit()

    if auth_response.status_code in {400, 422}:
        raise HTTPException(422, "signup_rejected")
    raise HTTPException(503, "auth_unavailable")


@router.post("/auth/token", response_model=AccessToken)
def token(body: Credentials):
    try:
        return password_login(body.email, body.password)
    except httpx.HTTPStatusError as exc:
        code = exc.response.status_code
        if code in {400, 401, 403, 422}:
            raise unauthorized("email_login_failed") from exc
        if code == 429:
            raise HTTPException(429, "auth_rate_limited") from exc
        raise HTTPException(503, "auth_unavailable") from exc
    except httpx.RequestError as exc:
        raise HTTPException(503, "auth_unavailable") from exc


def user_verifications(db, user_id):
    return select(SchoolVerification).where(SchoolVerification.user_id == user_id).order_by(
        SchoolVerification.requested_at.desc(), SchoolVerification.verification_id
    )


def _ensure_summary(db, user_id: UUID) -> PortfolioSummary:
    summary = db.get(PortfolioSummary, user_id, with_for_update=True, populate_existing=True)
    if summary is None:
        db.execute(
            insert(PortfolioSummary).values(user_id=user_id)
            .on_conflict_do_nothing(index_elements=[PortfolioSummary.user_id])
        )
        summary = db.get(PortfolioSummary, user_id, with_for_update=True, populate_existing=True)
    return summary


def _analyze_and_save_bio(db, user_id: UUID, saved_bio: str) -> None:
    clean_input = local_model.sanitize_bio_text(saved_bio, 3000)
    try:
        raw_output = model_api.analyze_bio(clean_input)
        validated = local_model.validate_bio_analysis(raw_output)
    except (ValueError, RuntimeError):
        logger.warning("Bio LLM analysis failed for %s; falling back to local extractor", user_id)
        validated = local_model.analyze_bio(clean_input)

    locked_user = db.get(User, user_id, with_for_update=True, populate_existing=True)
    if locked_user is None or locked_user.bio != saved_bio:
        db.rollback()
        return
    summary = _ensure_summary(db, user_id)
    summary.bio_analysis = validated
    refresh_keywords(db, user_id)
    db.commit()


@router.get("/me", response_model=Profile)
def profile(db: DB, user: AuthenticatedUser):
    if settle_expired_team_evaluations(db, user_id=user.user_id):
        db.commit()
    summary = db.get(PortfolioSummary, user.user_id, populate_existing=True)
    latest = db.scalar(user_verifications(db, user.user_id).limit(1))
    breakdown = compute_user_score_breakdown(db, user)
    personal_score = summary.personal_score if summary is not None else breakdown.total_score
    peer_rating = summary.peer_rating if summary is not None else breakdown.peer_rating
    keywords = summary.keywords if summary is not None else []
    bio_analysis = (
        BioAnalysis.model_validate(summary.bio_analysis)
        if summary is not None and isinstance(summary.bio_analysis, dict)
        else None
    )
    return Profile(
        restriction=restriction(db, user.user_id),
        pending_warnings=[
            {"sanction_id": str(row.sanction_id), "reason": row.reason}
            for row in db.scalars(select(UserSanction).where(
                UserSanction.user_id == user.user_id, UserSanction.sanction_type == "WARNING",
                UserSanction.acknowledged_at.is_(None),
            ).order_by(UserSanction.starts_at))
        ],
        user_id=user.user_id, name=user.name, email=user.email, school=user.school,
        department=user.department, grade=user.grade, friend_code=user.friend_code,
        is_reviewer=user.is_reviewer, consents=user.consents,
        bio=user.bio, bio_analysis=bio_analysis,
        academic_status=user.academic_status, primary_role=user.primary_role,
        school_verification_status=latest.status if latest else None,
        keywords=keywords, personal_score=personal_score, peer_rating=peer_rating,
        signup_source=user.signup_source,
        onboarding_status=user.onboarding_status,
        onboarding_bio_checked=user.onboarding_bio_checked,
        portfolio_links=list(user.portfolio_links or []),
        score_breakdown=ScoreBreakdown(
            score_version=breakdown.score_version,
            base_score=breakdown.base_score,
            inactivity_penalty=breakdown.inactivity_penalty,
            onboarding_bio_bonus=breakdown.onboarding_bio_bonus,
            onboarding_bio_cap=breakdown.onboarding_bio_cap,
            onboarding_project_bonus=breakdown.onboarding_project_bonus,
            onboarding_project_cap=breakdown.onboarding_project_cap,
            project_bonus=breakdown.project_bonus,
            project_cap=breakdown.project_cap,
            portfolio_update_bonus=breakdown.portfolio_update_bonus,
            portfolio_update_cap=breakdown.portfolio_update_cap,
            certification_bonus=breakdown.certification_bonus,
            certification_cap=breakdown.certification_cap,
            peer_delta=breakdown.peer_delta,
            peer_bonus_cap=breakdown.peer_bonus_cap,
            total_score=breakdown.total_score,
        ),
    )


@router.post("/me/bio/analyze", response_model=Profile)
def reanalyze_bio(db: DB, user: CurrentUser):
    locked = db.get(User, user.user_id, with_for_update=True, populate_existing=True)
    if not is_ai_analysis_consented(locked):
        raise HTTPException(403, "ai_consent_required")
    saved_bio = (locked.bio or "").strip()
    if not saved_bio:
        summary = _ensure_summary(db, locked.user_id)
        summary.bio_analysis = None
        refresh_keywords(db, locked.user_id)
        db.commit()
        return profile(db, locked)
    raw_bio = locked.bio
    db.commit()
    _analyze_and_save_bio(db, locked.user_id, raw_bio)
    return profile(db, db.get(User, locked.user_id, populate_existing=True))


@router.get("/me/portfolio-links", response_model=PortfolioLinksView)
def get_portfolio_links(user: CurrentUser):
    return PortfolioLinksView(links=list(user.portfolio_links or []))


@router.put("/me/portfolio-links", response_model=PortfolioLinksView)
def put_portfolio_links(body: PortfolioLinksInput, db: DB, user: CurrentUser):
    locked = db.get(User, user.user_id, with_for_update=True, populate_existing=True)
    locked.portfolio_links = list(body.links)
    db.commit()
    return PortfolioLinksView(links=list(locked.portfolio_links))


@router.post("/me/onboarding/complete", response_model=Profile)
def complete_onboarding(db: DB, user: CurrentUser):
    locked = db.get(User, user.user_id, with_for_update=True, populate_existing=True)
    if locked.onboarding_status == "PENDING":
        locked.onboarding_status = "COMPLETED"
        locked.onboarding_completed_at = now()
        locked.onboarding_bio_checked = True
        recalculate_user_scores(db, locked.user_id)
        db.commit()
    return profile(db, locked)


@router.patch("/me", response_model=Profile)
def patch_profile(body: ProfilePatch, db: DB, user: CurrentUser):
    user = db.get(User, user.user_id, with_for_update=True, populate_existing=True)
    old_bio = user.bio
    fields = body.model_dump(exclude_unset=True, exclude={"consent", "bio_analysis"})
    has_manual_analysis = "bio_analysis" in body.model_fields_set
    if "name" in fields and fields["name"] is None:
        raise HTTPException(422, "name_required")
    if "school" in fields and fields["school"] != user.school:
        approved = db.scalar(
            user_verifications(db, user.user_id).where(SchoolVerification.status == "APPROVED").limit(1)
        )
        if approved is not None:
            raise HTTPException(409, "school_change_requires_verification")
    if "name" in fields:
        display_name, norm_name = normalize_nickname(fields["name"])
        fields["name"] = display_name
        user.normalized_name = norm_name
    for field, value in fields.items():
        setattr(user, field, value)
    if body.consent:
        version = body.consent.policy_version
        history = dict(user.consents)
        record = {"accepted": body.consent.accepted, "recorded_at": now().isoformat()}
        # Keep each change, including later withdrawal of the same policy version.
        history[f"{version}/{record['recorded_at']}"] = record
        user.consents = history
        if version == AI_ANALYSIS_POLICY_VERSION:
            refresh_keywords(db, user.user_id)

    existing_summary = db.get(PortfolioSummary, user.user_id, populate_existing=True)
    had_analysis = existing_summary is not None and isinstance(existing_summary.bio_analysis, dict)

    if has_manual_analysis:
        summary = _ensure_summary(db, user.user_id)
        if body.bio_analysis is None:
            summary.bio_analysis = None
        else:
            existing_keywords = (
                summary.bio_analysis.get("keywords", [])
                if isinstance(summary.bio_analysis, dict) and isinstance(summary.bio_analysis.get("keywords"), list)
                else []
            )
            merged_keywords = (
                body.bio_analysis.keywords
                if body.bio_analysis.keywords is not None
                else [*existing_keywords, *body.bio_analysis.strength_roles, *body.bio_analysis.interest_projects]
            )
            summary.bio_analysis = local_model.validate_bio_analysis({
                "strength_roles": body.bio_analysis.strength_roles,
                "interest_projects": body.bio_analysis.interest_projects,
                "collaboration_styles": body.bio_analysis.collaboration_styles,
                "keywords": merged_keywords,
            })
        refresh_keywords(db, user.user_id)

    bio_updated = "bio" in fields
    if bio_updated:
        if (
            user.score_version == 2
            and user.onboarding_status == "PENDING"
            and not user.onboarding_bio_checked
        ):
            user.onboarding_bio_checked = True
            user.onboarding_bio_bonus = 5.0 if len((user.bio or "").strip()) >= 500 else 0.0
        if not (user.bio or "").strip() and not has_manual_analysis:
            summary = _ensure_summary(db, user.user_id)
            summary.bio_analysis = None
            refresh_keywords(db, user.user_id)
        recalculate_user_scores(db, user.user_id)
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(409, "nickname_unavailable") from exc

    if bio_updated and not has_manual_analysis and (user.bio or "").strip() and is_ai_analysis_consented(user):
        if user.bio != old_bio or not had_analysis:
            _analyze_and_save_bio(db, user.user_id, user.bio)
            user = db.get(User, user.user_id, populate_existing=True)

    return profile(db, user)


@lru_cache(maxsize=1)
def certification_difficulties() -> dict[str, float]:
    with CERTIFICATION_CATALOG.open(encoding="utf-8-sig", newline="") as catalog:
        return {
            row["자격증명"].strip(): float(row["난이도점수(5점만점)"])
            for row in csv.DictReader(catalog)
        }


@router.get("/me/certifications", response_model=list[CertificationView])
def certifications(db: DB, user: CurrentUser):
    return db.scalars(
        select(UserCertification).where(UserCertification.user_id == user.user_id)
        .order_by(UserCertification.created_at.desc(), UserCertification.certification_id)
    ).all()


@router.post("/me/certifications", status_code=201, response_model=CertificationView)
def add_certification(body: CertificationInput, db: DB, user: CurrentUser):
    difficulty = body.difficulty_score
    if difficulty is None:
        difficulty = certification_difficulties().get(body.name, 1.0)
    certification = UserCertification(
        user_id=user.user_id, name=body.name, category=body.category,
        difficulty_score=difficulty, acquired_at=body.acquired_at,
    )
    db.add(certification)
    recalculate_user_scores(db, user.user_id)
    db.commit()
    return certification


@router.delete("/me/certifications/{certification_id}", status_code=204, responses={404: {"description": "Certification not found"}})
def delete_certification(certification_id: UUID, db: DB, user: CurrentUser):
    deleted_id = db.scalar(
        delete(UserCertification).where(
            UserCertification.certification_id == certification_id,
            UserCertification.user_id == user.user_id,
        ).returning(UserCertification.certification_id)
    )
    if deleted_id is None:
        raise HTTPException(404, "certification_not_found")
    recalculate_user_scores(db, user.user_id)
    db.commit()
    return Response(status_code=204)


@router.get("/me/school-verifications", response_model=list[SchoolReview])
def my_verifications(db: DB, user: CurrentUser):
    return db.scalars(user_verifications(db, user.user_id)).all()


@router.post("/me/school-verifications", status_code=201, response_model=SchoolReview)
def apply_school(body: SchoolApplication, db: DB, user: CurrentUser):
    try:
        evidence = base64.b64decode(body.evidence_base64, validate=True)
    except (ValueError, binascii.Error) as exc:
        raise HTTPException(422, "evidence_must_be_base64") from exc
    if not 0 < len(evidence) <= MAX_EVIDENCE_BYTES:
        raise HTTPException(422, "evidence_size_out_of_range")

    user = db.get(User, user.user_id, with_for_update=True, populate_existing=True)
    pending = db.scalar(user_verifications(db, user.user_id).where(SchoolVerification.status == "PENDING"))
    if pending:
        raise HTTPException(409, "verification_pending")
    verification = SchoolVerification(user_id=user.user_id, school=body.school, evidence=evidence)
    db.add(verification)
    db.commit()
    return verification


@router.get("/me/school-verifications/{verification_id}/evidence")
def read_evidence(verification_id: UUID, db: DB, user: CurrentUser):
    verification = db.get(SchoolVerification, verification_id)
    if verification is None or (verification.user_id != user.user_id and not user.is_reviewer):
        raise HTTPException(404, "verification_not_found")
    return Response(
        verification.evidence, media_type="application/octet-stream",
        headers={
            "Content-Disposition": 'attachment; filename="school-evidence.bin"',
            "Cache-Control": "private, no-store",
            "X-Content-Type-Options": "nosniff",
        },
    )


def school_review_query(status: str):
    return (
        select(SchoolVerification)
        .join(User, User.user_id == SchoolVerification.user_id)
        .where(
            SchoolVerification.status == status,
            User.email_confirmed_at.is_not(None),
        )
    )


@router.get("/admin/school-verifications", response_model=list[SchoolReview])
def review_queue(db: DB, reviewer: Reviewer, status: str = "PENDING"):
    return db.scalars(school_review_query(status).order_by(
        SchoolVerification.requested_at, SchoolVerification.verification_id
    )).all()


@router.put("/admin/school-verifications/{verification_id}/response", response_model=SchoolReview)
def review_school(verification_id: UUID, body: SchoolDecision, db: DB, reviewer: Reviewer):
    verification = db.get(SchoolVerification, verification_id, with_for_update=True)
    if verification is None:
        raise HTTPException(404, "verification_not_found")
    if verification.status != "PENDING":
        raise HTTPException(409, "verification_already_reviewed")
    if verification.user_id == reviewer.user_id:
        raise HTTPException(403, "self_review_forbidden")
    if body.status == "APPROVED":
        student = db.get(User, verification.user_id, with_for_update=True, populate_existing=True)
        student.school = verification.school
    verification.status = body.status
    verification.reviewed_at = now()
    verification.reviewer_id = reviewer.user_id
    verification.review_note = body.note
    db.commit()
    return verification

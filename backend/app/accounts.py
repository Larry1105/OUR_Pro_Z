import base64
import binascii
import csv
from functools import lru_cache
from pathlib import Path
from uuid import UUID

import httpx
from fastapi import APIRouter, HTTPException, Response
from sqlalchemy import delete, select

from app.auth import CurrentUser, Reviewer, password_login, unauthorized
from app.db import DB, now
from app.models import PortfolioSummary, SchoolVerification, User, UserCertification
from app.schemas import AccessToken, CertificationInput, CertificationView, Credentials, Profile, ProfilePatch
from app.schemas import SchoolApplication, SchoolDecision, SchoolReview
from app.scoring import recalculate_user_scores

router = APIRouter(prefix="/v1", tags=["Account and school verification"])
CERTIFICATION_CATALOG = Path(__file__).resolve().parents[1] / "dataSet" / "nationalCerti.csv"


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


@router.get("/me", response_model=Profile)
def profile(db: DB, user: CurrentUser):
    summary = db.get(PortfolioSummary, user.user_id)
    latest = db.scalar(user_verifications(db, user.user_id).limit(1))
    return Profile(
        user_id=user.user_id, name=user.name, email=user.email, school=user.school,
        department=user.department, grade=user.grade, friend_code=user.friend_code,
        is_reviewer=user.is_reviewer, consents=user.consents,
        bio=user.bio, academic_status=user.academic_status, primary_role=user.primary_role,
        school_verification_status=latest.status if latest else None,
        keywords=summary.keywords, personal_score=summary.personal_score, peer_rating=summary.peer_rating,
    )


@router.patch("/me", response_model=Profile)
def patch_profile(body: ProfilePatch, db: DB, user: CurrentUser):
    user = db.get(User, user.user_id, with_for_update=True, populate_existing=True)
    fields = body.model_dump(exclude_unset=True, exclude={"consent"})
    if "name" in fields and fields["name"] is None:
        raise HTTPException(422, "name_required")
    if "school" in fields and fields["school"] != user.school:
        approved = db.scalar(
            user_verifications(db, user.user_id).where(SchoolVerification.status == "APPROVED").limit(1)
        )
        if approved is not None:
            raise HTTPException(409, "school_change_requires_verification")
    for field, value in fields.items():
        setattr(user, field, value)
    if body.consent:
        version = body.consent.policy_version
        history = dict(user.consents)
        record = {"accepted": body.consent.accepted, "recorded_at": now().isoformat()}
        # Keep each change, including later withdrawal of the same policy version.
        history[f"{version}/{record['recorded_at']}"] = record
        user.consents = history
    if "bio" in fields:
        recalculate_user_scores(db, user.user_id)
    db.commit()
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
    if not 0 < len(evidence) <= 2 * 1024 * 1024:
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


@router.get("/admin/school-verifications", response_model=list[SchoolReview])
def review_queue(db: DB, reviewer: Reviewer, status: str = "PENDING"):
    return db.scalars(
        select(SchoolVerification).where(SchoolVerification.status == status)
        .order_by(SchoolVerification.requested_at, SchoolVerification.verification_id)
    ).all()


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

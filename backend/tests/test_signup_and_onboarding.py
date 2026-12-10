from concurrent.futures import ThreadPoolExecutor
from dataclasses import replace
from datetime import timedelta
import json
from threading import Barrier
from uuid import UUID, uuid4

import httpx
import jwt
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import func, select, text
from sqlalchemy.orm import sessionmaker
from sqlalchemy.schema import CreateSchema, DropSchema

from app import accounts, auth, model_api
from app.db import Base, SCHEMA, engine, now, session
from app.main import app
from app.models import PendingSignup, PortfolioItem, PortfolioSummary, SchoolVerification, User
from app.policy import CURRENT_POLICY_VERSIONS
from app.schools import campus_departments, is_valid_catalog_school_department, school_region

SECRET = "signup onboarding test jwt key / do not reuse"
VALID_PNG = (
    b"\x89PNG\r\n\x1a\n"
    b"\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89"
    b"\x00\x00\x00\nIDATx\x9cc\x00\x01\x00\x00\x05\x00\x01\r\n-\xb4"
    b"\x00\x00\x00\x00IEND\xaeB`\x82"
)


def _sample_school_and_department() -> tuple[str, str]:
    catalog = campus_departments()
    school_id = next(iter(catalog))
    department = next(iter(catalog[school_id]))
    return school_id, department


def _auth_header(user_id: UUID, email: str | None = None) -> dict[str, str]:
    claims = {
        "sub": str(user_id),
        "email": email or f"{user_id}@test.example",
        "role": "authenticated",
        "iss": auth.settings.issuer,
        "aud": "authenticated",
        "exp": now() + timedelta(minutes=10),
    }
    return {"Authorization": f"Bearer {jwt.encode(claims, SECRET, algorithm='HS256')}"}


def _registration_payload(**overrides) -> dict:
    school_id, department = _sample_school_and_department()
    payload = {
        "email": f"new_{uuid4().hex[:8]}@univ.ac.kr",
        "password": "ValidPass!2026",
        "school_id": school_id,
        "department": department,
        "grade": 3,
        "academic_status": "EXPECTED_GRADUATION",
        "primary_role": "백엔드 개발자",
        "nickname": f"메이커{uuid4().hex[:4]}",
        "consents": {
            "terms": {"policy_version": CURRENT_POLICY_VERSIONS["terms"], "accepted": True},
            "privacy": {"policy_version": CURRENT_POLICY_VERSIONS["privacy"], "accepted": True},
            "matching_notifications": {
                "policy_version": CURRENT_POLICY_VERSIONS["matching_notifications"],
                "accepted": False,
            },
        },
    }
    payload.update(overrides)
    return payload


def _simulate_auth_trigger_commit(factory, signup_ref: UUID, auth_user_id: UUID | None = None, email_confirmed: bool = False) -> UUID:
    """Replicate dalrigi.handle_auth_user_signup() transaction atomically inside test schema."""
    uid = auth_user_id or uuid4()
    with factory.begin() as db:
        pending = db.get(PendingSignup, signup_ref, with_for_update=True)
        assert pending is not None and pending.status == "PENDING"
        assert pending.evidence is not None
        db.add(User(
            user_id=uid,
            name=pending.name,
            normalized_name=pending.normalized_name,
            email=pending.email,
            school=None,
            department=pending.department,
            grade=pending.grade,
            bio=None,
            academic_status=pending.academic_status,
            primary_role=pending.primary_role,
            friend_code=uid.hex[:24],
            is_reviewer=False,
            consents=pending.consents,
            signup_source="SIGNUP",
            score_version=2,
            onboarding_status="PENDING",
            onboarding_bio_checked=False,
            onboarding_bio_bonus=0.0,
            email_confirmed_at=now() if email_confirmed else None,
            last_active_at=now(),
            inactivity_penalty_applied=False,
        ))
        db.flush()
        db.add(PortfolioSummary(user_id=uid, keywords=[], personal_score=45.0, peer_rating=None))
        db.add(SchoolVerification(
            user_id=uid,
            school=pending.school_id,
            status="PENDING",
            evidence=pending.evidence,
        ))
        pending.status = "CONSUMED"
        pending.consumed_user_id = uid
        pending.consumed_at = now()
        pending.evidence = None
        pending.response_status = 202
        pending.response_body = {"status": "EMAIL_CONFIRMATION_REQUIRED"}
    return uid


@pytest.fixture
def env(monkeypatch):
    accounts.reset_signup_rate_limiter()
    monkeypatch.setattr(model_api, "settings", replace(model_api.settings, portfolio_model=None, matching_model=None))
    schema_name = "dalrigi_signup_test_" + uuid4().hex[:16]
    isolated = engine.execution_options(schema_translate_map={SCHEMA: schema_name})
    with engine.begin() as conn:
        conn.execute(CreateSchema(schema_name))
    try:
        Base.metadata.create_all(isolated)
        factory = sessionmaker(isolated, expire_on_commit=False)
        reviewer_id = uuid4()
        legacy_id = uuid4()
        with factory.begin() as db:
            db.add_all([
                User(
                    user_id=reviewer_id,
                    email="reviewer@test.example",
                    name="검수자",
                    normalized_name="검수자",
                    school="hanbit",
                    department="컴퓨터공학",
                    grade=4,
                    friend_code="reviewer01",
                    is_reviewer=True,
                ),
                User(
                    user_id=legacy_id,
                    email="legacy@test.example",
                    name="기존유저",
                    normalized_name="기존유저",
                    school="hanbit",
                    department="컴퓨터공학",
                    grade=2,
                    friend_code="legacy01",
                    is_reviewer=False,
                ),
            ])
            db.flush()
            db.add_all([
                PortfolioSummary(user_id=reviewer_id, personal_score=50.0),
                PortfolioSummary(user_id=legacy_id, personal_score=50.0),
            ])

        def isolated_session():
            with factory() as db:
                yield db

        monkeypatch.setattr(auth, "settings", replace(auth.settings, jwt_secret=SECRET, audience="authenticated"))
        app.dependency_overrides[session] = isolated_session
        with TestClient(app) as client:
            yield client, factory, reviewer_id, legacy_id, schema_name
    finally:
        app.dependency_overrides.pop(session, None)
        accounts.reset_signup_rate_limiter()
        with engine.begin() as conn:
            conn.execute(DropSchema(schema_name, cascade=True))


def test_school_catalog_loads_univs_csv_and_keeps_legacy_regions():
    school_id, department = _sample_school_and_department()
    assert is_valid_catalog_school_department(school_id, department)
    assert not is_valid_catalog_school_department(school_id, "존재하지않는학과")
    assert school_region("hanbit") == "seoul"
    assert school_region("badagil") == "busan"
    assert school_region(school_id) is not None


def test_signup_happy_path_auto_confirms_without_email_and_approves_school(env, monkeypatch):
    client, factory, reviewer_id, legacy_id, _ = env
    payload = _registration_payload(email="fresh@hanyang.ac.kr", nickname="새유저")
    created_ids: list[UUID] = []

    def fake_auth_signup(email: str, password: str, signup_ref: UUID):
        assert password == payload["password"]
        # Admin createUser with email_confirm=True populates email_confirmed_at immediately without sending email.
        uid = _simulate_auth_trigger_commit(factory, signup_ref, email_confirmed=True)
        created_ids.append(uid)
        return httpx.Response(200, json={"id": str(uid), "email": email})

    monkeypatch.setattr(accounts, "signup_email_account", fake_auth_signup)

    resp = client.post(
        "/v1/auth/signup",
        headers={"Idempotency-Key": "signup-key-1"},
        data={"registration": json.dumps(payload)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert resp.status_code == 202, resp.text
    assert resp.json() == {"status": "EMAIL_CONFIRMATION_REQUIRED"}
    assert "access_token" not in resp.text

    new_uid = created_ids[0]
    # Temporary evidence in pending_signups is cleared after consumption.
    with factory() as db:
        pending = db.scalar(select(PendingSignup).where(PendingSignup.idempotency_key == "signup-key-1"))
        assert pending is not None
        assert pending.status == "CONSUMED"
        assert pending.evidence is None

    # User can immediately log in without email verification and sees profile, consents, PENDING verification, score 45.
    me_resp = client.get("/v1/me", headers=_auth_header(new_uid, payload["email"]))
    assert me_resp.status_code == 200
    me = me_resp.json()
    assert me["school"] is None
    assert me["department"] == payload["department"]
    assert me["grade"] == 3
    assert me["academic_status"] == "EXPECTED_GRADUATION"
    assert me["school_verification_status"] == "PENDING"
    assert me["signup_source"] == "SIGNUP"
    assert me["onboarding_status"] == "PENDING"
    assert me["personal_score"] == 45.0
    assert me["score_breakdown"]["base_score"] == 45.0
    assert len(me["consents"]) == 3

    # Evidence is private: owner and reviewer can download, other user gets 404.
    verifications = client.get("/v1/me/school-verifications", headers=_auth_header(new_uid)).json()
    vid = verifications[0]["verification_id"]
    assert client.get(f"/v1/me/school-verifications/{vid}/evidence", headers=_auth_header(new_uid)).content == VALID_PNG
    assert client.get(f"/v1/me/school-verifications/{vid}/evidence", headers=_auth_header(reviewer_id)).content == VALID_PNG
    assert client.get(f"/v1/me/school-verifications/{vid}/evidence", headers=_auth_header(legacy_id)).status_code == 404

    # Reviewer sees confirmed verification and approves -> user.school is populated on GET /v1/me.
    queue_after = client.get("/v1/admin/school-verifications", headers=_auth_header(reviewer_id)).json()
    assert len(queue_after) == 1
    assert queue_after[0]["verification_id"] == vid
    approved = client.put(
        f"/v1/admin/school-verifications/{vid}/response",
        headers=_auth_header(reviewer_id),
        json={"status": "APPROVED"},
    )
    assert approved.status_code == 200
    me_after = client.get("/v1/me", headers=_auth_header(new_uid)).json()
    assert me_after["school"] == payload["school_id"]
    assert me_after["school_verification_status"] == "APPROVED"


def test_signup_validation_rejects_bad_inputs_without_leaking_secrets(env):
    client, _, _, _, _ = env

    # Weak password must return 422 without echoing password value.
    secret_pw = "weakonly123"
    bad_pw = _registration_payload(password=secret_pw)
    r = client.post(
        "/v1/auth/signup",
        data={"registration": json.dumps(bad_pw)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert r.status_code == 422
    assert secret_pw not in r.text

    # Mismatched school & department -> 422
    bad_dept = _registration_payload(department="존재하지않는학과")
    assert client.post(
        "/v1/auth/signup",
        data={"registration": json.dumps(bad_dept)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    ).status_code == 422

    # Missing mandatory consent -> 422
    bad_consent = _registration_payload()
    bad_consent["consents"]["privacy"]["accepted"] = False
    assert client.post(
        "/v1/auth/signup",
        data={"registration": json.dumps(bad_consent)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    ).status_code == 422

    # Outdated policy version -> 409 policy_version_outdated
    old_policy = _registration_payload()
    old_policy["consents"]["terms"]["policy_version"] = "2020-01"
    r_old = client.post(
        "/v1/auth/signup",
        data={"registration": json.dumps(old_policy)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert r_old.status_code == 409
    assert r_old.json()["detail"] == "policy_version_outdated"

    # Spoofed image file (text disguised as .jpg) -> 422
    r_spoof = client.post(
        "/v1/auth/signup",
        data={"registration": json.dumps(_registration_payload())},
        files={"evidence": ("fake.jpg", b"<html>not a jpeg</html>", "image/jpeg")},
    )
    assert r_spoof.status_code == 422

    # Oversized file (> 2 MiB) -> 413
    oversized = VALID_PNG + (b"\x00" * (2 * 1024 * 1024))
    r_big = client.post(
        "/v1/auth/signup",
        data={"registration": json.dumps(_registration_payload())},
        files={"evidence": ("big.png", oversized, "image/png")},
    )
    assert r_big.status_code == 413

    # Taken nickname -> 409 nickname_unavailable
    taken_nick = _registration_payload(nickname="기존유저")
    r_nick = client.post(
        "/v1/auth/signup",
        data={"registration": json.dumps(taken_nick)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert r_nick.status_code == 409
    assert r_nick.json()["detail"] == "nickname_unavailable"


def test_signup_idempotency_existing_email_and_timeout_recovery(env, monkeypatch):
    client, factory, _, legacy_id, _ = env
    calls = 0

    def fake_auth_signup(email: str, password: str, signup_ref: UUID):
        nonlocal calls
        calls += 1
        uid = _simulate_auth_trigger_commit(factory, signup_ref)
        return httpx.Response(200, json={"id": str(uid), "email": email})

    monkeypatch.setattr(accounts, "signup_email_account", fake_auth_signup)

    payload = _registration_payload(email="idem@univ.ac.kr", nickname="아이뎀유저")
    r1 = client.post(
        "/v1/auth/signup",
        headers={"Idempotency-Key": "same-key"},
        data={"registration": json.dumps(payload)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert r1.status_code == 202
    assert calls == 1

    # Replaying same key + same payload reuses result without calling Auth again.
    r2 = client.post(
        "/v1/auth/signup",
        headers={"Idempotency-Key": "same-key"},
        data={"registration": json.dumps(payload)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert r2.status_code == 202
    assert calls == 1

    # Reusing same key with different payload returns 409.
    other = dict(payload, nickname="다른이름")
    r3 = client.post(
        "/v1/auth/signup",
        headers={"Idempotency-Key": "same-key"},
        data={"registration": json.dumps(other)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert r3.status_code == 409

    # Existing email: Admin API returns 422 email_exists without triggering insert -> 202, no overwrite!
    def admin_existing_email(email: str, password: str, signup_ref: UUID):
        return httpx.Response(
            422,
            json={"code": 422, "error_code": "email_exists", "msg": "A user with this email address has already been registered"},
        )

    monkeypatch.setattr(accounts, "signup_email_account", admin_existing_email)
    existing_payload = _registration_payload(email="legacy@test.example", nickname="기존유저")
    r_existing = client.post(
        "/v1/auth/signup",
        headers={"Idempotency-Key": "existing-email-key"},
        data={"registration": json.dumps(existing_payload)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert r_existing.status_code == 202
    with factory() as db:
        legacy_user = db.get(User, legacy_id)
        assert legacy_user.school == "hanbit"
        assert legacy_user.name == "기존유저"
        assert db.scalar(select(func.count()).select_from(SchoolVerification).where(SchoolVerification.user_id == legacy_id)) == 0

    # Auth timeout AFTER DB trigger committed -> server checks pending.status == CONSUMED and returns 202!
    def timeout_after_commit(email: str, password: str, signup_ref: UUID):
        _simulate_auth_trigger_commit(factory, signup_ref)
        raise httpx.ReadTimeout("timed out after commit")

    monkeypatch.setattr(accounts, "signup_email_account", timeout_after_commit)
    timeout_payload = _registration_payload(email="timeout@univ.ac.kr", nickname="타임아웃유저")
    r_timeout = client.post(
        "/v1/auth/signup",
        headers={"Idempotency-Key": "timeout-key"},
        data={"registration": json.dumps(timeout_payload)},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert r_timeout.status_code == 202


def test_onboarding_bio_projects_updates_dedup_and_inactivity_scoring(env):
    client, factory, _, legacy_id, _ = env

    # Helper to create a v2 newly signed-up user in PENDING onboarding state.
    def make_v2_user(nickname: str) -> UUID:
        uid = uuid4()
        with factory.begin() as db:
            db.add(User(
                user_id=uid,
                email=f"{uid.hex[:8]}@univ.ac.kr",
                name=nickname,
                normalized_name=nickname.casefold(),
                school=None,
                department="컴퓨터공학과",
                grade=3,
                academic_status="ENROLLED",
                primary_role="백엔드 개발자",
                friend_code=uid.hex[:24],
                is_reviewer=False,
                consents={},
                signup_source="SIGNUP",
                score_version=2,
                onboarding_status="PENDING",
                onboarding_bio_checked=False,
                onboarding_bio_bonus=0.0,
                email_confirmed_at=now(),
                last_active_at=now(),
                inactivity_penalty_applied=False,
            ))
            db.flush()
            db.add(PortfolioSummary(user_id=uid, keywords=[], personal_score=45.0, peer_rating=None))
        return uid

    # Case A: 499-char first bio save -> stays 45, later 500-char edit does NOT grant bio bonus, update cap is 15.
    u_short = make_v2_user("짧은자소서")
    r_499 = client.patch("/v1/me", headers=_auth_header(u_short), json={"bio": "a" * 499})
    assert r_499.status_code == 200
    assert r_499.json()["personal_score"] == 45.0
    assert r_499.json()["score_breakdown"]["portfolio_update_cap"] == 15.0

    r_500_later = client.patch("/v1/me", headers=_auth_header(u_short), json={"bio": "a" * 500})
    assert r_500_later.status_code == 200
    assert r_500_later.json()["personal_score"] == 45.0
    assert r_500_later.json()["score_breakdown"]["onboarding_bio_bonus"] == 0.0

    # Case B: 500-char first bio save -> 50, re-save never double-grants, update cap is 10.
    u_long = make_v2_user("긴자소서")
    r_500 = client.patch("/v1/me", headers=_auth_header(u_long), json={"bio": f" {'b' * 500} "})
    assert r_500.status_code == 200
    assert r_500.json()["personal_score"] == 50.0
    assert r_500.json()["score_breakdown"]["portfolio_update_cap"] == 10.0

    # Re-saving bio keeps 50.0 (no double bonus).
    r_resave = client.patch("/v1/me", headers=_auth_header(u_long), json={"bio": "c" * 600})
    assert r_resave.json()["personal_score"] == 50.0

    # Add 2 onboarding projects (plus 1 duplicate & 1 idempotency retry -> must still count as 2 = +4 pts!).
    p1 = client.post(
        "/v1/me/portfolio-items",
        headers={**_auth_header(u_long), "Idempotency-Key": "p-key-1"},
        json={"title": "프로젝트 1", "raw_text": "역할: 백엔드"},
    )
    assert p1.status_code == 201
    # Retry same Idempotency-Key -> returns same item, no double score
    p1_retry = client.post(
        "/v1/me/portfolio-items",
        headers={**_auth_header(u_long), "Idempotency-Key": "p-key-1"},
        json={"title": "프로젝트 1", "raw_text": "역할: 백엔드"},
    )
    assert p1_retry.json()["item_id"] == p1.json()["item_id"]
    # Duplicate content without same key -> still only counted once
    client.post(
        "/v1/me/portfolio-items",
        headers=_auth_header(u_long),
        json={"title": "프로젝트 1", "raw_text": "역할: 백엔드"},
    )
    # Second distinct onboarding project
    p2 = client.post(
        "/v1/me/portfolio-items",
        headers=_auth_header(u_long),
        json={"title": "프로젝트 2", "raw_text": "역할: 프론트엔드"},
    )
    assert p2.status_code == 201

    # Complete onboarding -> onboarding_project_bonus = 4, post project_cap = 16!
    completed = client.post("/v1/me/onboarding/complete", headers=_auth_header(u_long)).json()
    assert completed["onboarding_status"] == "COMPLETED"
    assert completed["score_breakdown"]["onboarding_project_bonus"] == 4.0
    assert completed["score_breakdown"]["project_cap"] == 16.0
    assert completed["personal_score"] == 54.0  # 45 + 5 + 4

    # Portfolio PATCH: no-op change gives 0; distinct update gives +1; concurrent identical PATCH gives only +1!
    item_id = p2.json()["item_id"]
    client.patch(
        f"/v1/me/portfolio-items/{item_id}",
        headers=_auth_header(u_long),
        json={"title": "프로젝트 2", "raw_text": "역할: 프론트엔드"},
    )
    assert client.get("/v1/me", headers=_auth_header(u_long)).json()["personal_score"] == 54.0

    start = Barrier(2, timeout=10)

    def patch_concurrent():
        start.wait()
        return client.patch(
            f"/v1/me/portfolio-items/{item_id}",
            headers=_auth_header(u_long),
            json={"raw_text": "역할: 프론트엔드 및 배포"},
        )

    with ThreadPoolExecutor(max_workers=2) as pool:
        futures = [pool.submit(patch_concurrent) for _ in range(2)]
        for f in futures:
            assert f.result(timeout=15).status_code == 200

    after_patch = client.get("/v1/me", headers=_auth_header(u_long)).json()
    assert after_patch["score_breakdown"]["portfolio_update_bonus"] == 1.0
    assert after_patch["personal_score"] == 55.0

    # 6-month inactivity penalty applies once (-6) and never exceeds 6 even after a second 6-month gap!
    with factory.begin() as db:
        u = db.get(User, u_long)
        u.last_active_at = now() - timedelta(days=190)

    after_inactive = client.get("/v1/me", headers=_auth_header(u_long)).json()
    assert after_inactive["score_breakdown"]["inactivity_penalty"] == 6.0
    assert after_inactive["personal_score"] == 49.0

    with factory.begin() as db:
        u = db.get(User, u_long)
        u.last_active_at = now() - timedelta(days=220)

    after_second_inactive = client.get("/v1/me", headers=_auth_header(u_long)).json()
    assert after_second_inactive["score_breakdown"]["inactivity_penalty"] == 6.0
    assert after_second_inactive["personal_score"] == 49.0

    # Legacy account retains base 50 formula.
    legacy_me = client.get("/v1/me", headers=_auth_header(legacy_id)).json()
    assert legacy_me["signup_source"] == "LEGACY"
    assert legacy_me["score_breakdown"]["score_version"] == 1
    assert legacy_me["personal_score"] == 50.0


def test_signup_email_account_uses_admin_api_with_email_confirm_true(monkeypatch):
    captured = {}

    def fake_post(url, *, headers=None, json=None, timeout=None):
        captured["url"] = url
        captured["headers"] = headers
        captured["json"] = json
        return httpx.Response(200, json={"id": str(uuid4())})

    monkeypatch.setattr(auth, "settings", replace(auth.settings, supabase_url="https://proj.supabase.co", admin_key="eyJtestkey"))
    monkeypatch.setattr(auth.httpx, "post", fake_post)

    ref = uuid4()
    res = auth.signup_email_account("test@univ.ac.kr", "ValidPass!2026", ref)
    assert res.status_code == 200
    assert captured["url"] == "https://proj.supabase.co/auth/v1/admin/users"
    assert captured["headers"] == {"apikey": "eyJtestkey", "Authorization": "Bearer eyJtestkey"}
    assert captured["json"] == {
        "email": "test@univ.ac.kr",
        "password": "ValidPass!2026",
        "email_confirm": True,
        "user_metadata": {"signup_ref": str(ref)},
    }


def test_signup_rate_limit_returns_429(env, monkeypatch):
    client, factory, _, _, _ = env
    monkeypatch.setattr(accounts, "settings", replace(accounts.settings, signup_rate_limit_per_minute=2))

    def fake_auth_signup(email: str, password: str, signup_ref: UUID):
        uid = _simulate_auth_trigger_commit(factory, signup_ref)
        return httpx.Response(200, json={"id": str(uid), "email": email})

    monkeypatch.setattr(accounts, "signup_email_account", fake_auth_signup)

    for _ in range(2):
        r = client.post(
            "/v1/auth/signup",
            data={"registration": json.dumps(_registration_payload())},
            files={"evidence": ("card.png", VALID_PNG, "image/png")},
        )
        assert r.status_code == 202

    r_limited = client.post(
        "/v1/auth/signup",
        data={"registration": json.dumps(_registration_payload())},
        files={"evidence": ("card.png", VALID_PNG, "image/png")},
    )
    assert r_limited.status_code == 429
    assert r_limited.json()["detail"] == "signup_rate_limited"


def test_postgres_signup_trigger_atomicity_and_metadata_isolation(env):
    import importlib.util
    from pathlib import Path
    from sqlalchemy.exc import DBAPIError

    _, factory, _, _, schema_name = env
    migration_path = (
        Path(__file__).resolve().parents[1]
        / "migrations"
        / "versions"
        / "0004_signup_onboarding_scoring.py"
    )
    spec = importlib.util.spec_from_file_location("m0004", migration_path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)

    # Install the exact trigger function rewritten to the isolated test schema and attach to a mock auth_users table.
    trigger_sql = mod.TRIGGER_FUNCTIONS_SQL.replace("dalrigi.", f"{schema_name}.").replace(
        "SET search_path = dalrigi, pg_temp",
        f"SET search_path = {schema_name}, pg_temp",
    )
    with engine.begin() as conn:
        conn.execute(text(f"""
            CREATE TABLE {schema_name}.mock_auth_users (
                id UUID PRIMARY KEY,
                email TEXT,
                raw_user_meta_data JSONB NOT NULL DEFAULT '{{}}'::jsonb,
                raw_app_meta_data JSONB NOT NULL DEFAULT '{{}}'::jsonb,
                email_confirmed_at TIMESTAMPTZ
            )
        """))
        conn.execute(text(trigger_sql))
        conn.execute(text(f"""
            CREATE TRIGGER trg_test_signup
                AFTER INSERT ON {schema_name}.mock_auth_users
                FOR EACH ROW
                EXECUTE FUNCTION {schema_name}.handle_auth_user_signup();
            CREATE TRIGGER trg_test_confirmed
                AFTER UPDATE OF email_confirmed_at ON {schema_name}.mock_auth_users
                FOR EACH ROW
                WHEN (OLD.email_confirmed_at IS NULL AND NEW.email_confirmed_at IS NOT NULL)
                EXECUTE FUNCTION {schema_name}.handle_auth_user_confirmed();
        """))

    # 1. Public signup without signup_ref must fail and roll back.
    with pytest.raises(DBAPIError):
        with engine.begin() as conn:
            conn.execute(
                text(f"INSERT INTO {schema_name}.mock_auth_users (id, email) VALUES (:id, :email)"),
                {"id": uuid4(), "email": "nosignupref@univ.ac.kr"},
            )

    # 2. Admin/seed marker skips trigger cleanly.
    seed_uid = uuid4()
    with engine.begin() as conn:
        conn.execute(
            text(f"""
                INSERT INTO {schema_name}.mock_auth_users (id, email, raw_app_meta_data)
                VALUES (:id, :email, '{{"dalrigi_provision_mode": "admin_seed"}}'::jsonb)
            """),
            {"id": seed_uid, "email": "seed@dalrigi.example"},
        )
    with factory() as db:
        assert db.get(User, seed_uid) is None

    # 3. Valid pending_signup with spoofed metadata: trigger ignores metadata nickname/is_reviewer and commits atomically!
    school_id, dept = _sample_school_and_department()
    ref = uuid4()
    with factory.begin() as db:
        db.add(PendingSignup(
            signup_ref=ref,
            idempotency_key="trig-key-1",
            request_hash="h" * 64,
            email="trig@univ.ac.kr",
            normalized_email="trig@univ.ac.kr",
            name="트리거유저",
            normalized_name="트리거유저",
            school_id=school_id,
            department=dept,
            grade=2,
            academic_status="ENROLLED",
            primary_role="백엔드 개발자",
            consents={"terms:2026-12/now": {"accepted": True, "recorded_at": now().isoformat()}},
            evidence=VALID_PNG,
            evidence_sha256="e" * 64,
            evidence_mime="image/png",
            status="PENDING",
            expires_at=now() + timedelta(minutes=30),
        ))

    auth_uid = uuid4()
    with engine.begin() as conn:
        conn.execute(
            text(f"""
                INSERT INTO {schema_name}.mock_auth_users (id, email, raw_user_meta_data)
                VALUES (:id, :email, CAST(:meta AS jsonb))
            """),
            {
                "id": auth_uid,
                "email": "trig@univ.ac.kr",
                "meta": json.dumps({"signup_ref": str(ref), "nickname": "해커", "is_reviewer": True}),
            },
        )

    with factory() as db:
        user = db.get(User, auth_uid)
        assert user is not None
        assert user.name == "트리거유저"
        assert user.is_reviewer is False
        assert user.school is None
        assert user.email_confirmed_at is None
        assert user.score_version == 2
        assert user.onboarding_status == "PENDING"
        summary = db.get(PortfolioSummary, auth_uid)
        assert summary.personal_score == 45.0
        verification = db.scalar(select(SchoolVerification).where(SchoolVerification.user_id == auth_uid))
        assert verification is not None and verification.status == "PENDING"
        pending = db.get(PendingSignup, ref)
        assert pending.status == "CONSUMED" and pending.evidence is None

    # 4. Email confirmation update trigger syncs email_confirmed_at!
    with engine.begin() as conn:
        conn.execute(
            text(f"UPDATE {schema_name}.mock_auth_users SET email_confirmed_at = now() WHERE id = :id"),
            {"id": auth_uid},
        )
    with factory() as db:
        assert db.get(User, auth_uid).email_confirmed_at is not None

    # 5. Duplicate nickname rolls back mock_auth_users INSERT completely!
    ref2 = uuid4()
    with factory.begin() as db:
        db.add(PendingSignup(
            signup_ref=ref2,
            idempotency_key="trig-key-2",
            request_hash="j" * 64,
            email="trig2@univ.ac.kr",
            normalized_email="trig2@univ.ac.kr",
            name="트리거유저",
            normalized_name="트리거유저",
            school_id=school_id,
            department=dept,
            grade=2,
            academic_status="ENROLLED",
            primary_role="백엔드 개발자",
            consents={},
            evidence=VALID_PNG,
            evidence_sha256="e" * 64,
            evidence_mime="image/png",
            status="PENDING",
            expires_at=now() + timedelta(minutes=30),
        ))
    dup_uid = uuid4()
    with pytest.raises(DBAPIError):
        with engine.begin() as conn:
            conn.execute(
                text(f"""
                    INSERT INTO {schema_name}.mock_auth_users (id, email, raw_user_meta_data)
                    VALUES (:id, :email, CAST(:meta AS jsonb))
                """),
                {"id": dup_uid, "email": "trig2@univ.ac.kr", "meta": json.dumps({"signup_ref": str(ref2)})},
            )
    with engine.connect() as conn:
        cnt = conn.execute(
            text(f"SELECT count(*) FROM {schema_name}.mock_auth_users WHERE id = :id"),
            {"id": dup_uid},
        ).scalar()
        assert cnt == 0


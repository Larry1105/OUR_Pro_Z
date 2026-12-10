from dataclasses import replace
from datetime import timedelta
from uuid import UUID, uuid4

import jwt
import pytest
from fastapi.testclient import TestClient
from sqlalchemy.orm import sessionmaker
from sqlalchemy.schema import CreateSchema, DropSchema

from app import auth, local_model, model_api
from app.db import Base, SCHEMA, engine, now, session
from app.main import app
from app.models import PortfolioSummary, User

SECRET = "bio analysis test jwt key / do not reuse"


def _token(user_id: UUID) -> dict[str, str]:
    claims = {
        "sub": str(user_id),
        "email": f"{user_id}@test.example",
        "role": "authenticated",
        "iss": auth.settings.issuer,
        "aud": "authenticated",
        "exp": now() + timedelta(minutes=10),
    }
    return {"Authorization": f"Bearer {jwt.encode(claims, SECRET, algorithm='HS256')}"}


@pytest.fixture
def env(monkeypatch):
    monkeypatch.setattr(model_api, "settings", replace(model_api.settings, portfolio_model=None, matching_model=None))
    schema_name = "dalrigi_bio_test_" + uuid4().hex[:16]
    isolated = engine.execution_options(schema_translate_map={SCHEMA: schema_name})
    with engine.begin() as conn:
        conn.execute(CreateSchema(schema_name))
    try:
        Base.metadata.create_all(isolated)
        factory = sessionmaker(isolated, expire_on_commit=False)
        uid = uuid4()
        with factory.begin() as db:
            db.add(User(
                user_id=uid,
                email="student@test.example",
                name="분석유저",
                normalized_name="분석유저",
                school="hanbit",
                department="컴퓨터공학",
                grade=3,
                friend_code="bio01",
            ))
            db.flush()
            db.add(PortfolioSummary(user_id=uid, keywords=[], personal_score=50.0))

        def isolated_session():
            with factory() as db:
                yield db

        monkeypatch.setattr(auth, "settings", replace(auth.settings, jwt_secret=SECRET, audience="authenticated"))
        app.dependency_overrides[session] = isolated_session
        with TestClient(app) as client:
            yield client, factory, uid
    finally:
        app.dependency_overrides.pop(session, None)
        with engine.begin() as conn:
            conn.execute(DropSchema(schema_name, cascade=True))


def test_local_model_analyze_bio_extracts_tags_and_strips_pii():
    text = (
        "저는 FastAPI 백엔드 개발과 UI/UX 디자인, AI/데이터 분석 추천 시스템에 관심이 많습니다. "
        "캠퍼스 문제를 해결하는 모바일 앱을 만들고 싶고, 노션 문서 정리와 일정 관리를 잘합니다.\n"
        "연락처: hidden@secret.example https://private.example/me docs/ui/ux ai/report.pdf\n"
        "keywords: fastapi, llm"
    )
    result = local_model.analyze_bio(text)
    assert "백엔드 개발" in result["strength_roles"]
    assert "UI·UX 디자인" in result["strength_roles"]
    assert "AI·데이터 분석" in result["strength_roles"]
    assert "모바일 앱" in result["interest_projects"]
    assert "일정 관리" in result["collaboration_styles"]
    assert "문서 정리" in result["collaboration_styles"]
    assert "fastapi" in result["keywords"]
    assert "llm" in result["keywords"]
    assert "분석" not in result["keywords"]
    for values in result.values():
        assert all(
            "secret.example" not in v and "private.example" not in v and "report.pdf" not in v
            for v in values
        )


def test_patch_bio_runs_llm_merges_keywords_falls_back_and_supports_manual_edit(env, monkeypatch):
    client, _, uid = env
    headers = _token(uid)

    # First add a portfolio item so we can verify its keywords are preserved alongside bio keywords.
    p_resp = client.post(
        "/v1/me/portfolio-items",
        headers=headers,
        json={"title": "지도 프로젝트", "raw_text": "role: 백엔드\ncontribution: 지도 API\nkeywords: campus-map"},
    )
    assert p_resp.status_code == 201

    # Mock LLM analyze_bio response
    calls = []

    def fake_analyze_bio(clean_text: str) -> dict:
        calls.append(clean_text)
        return {
            "strength_roles": ["백엔드 개발", "서비스 기획"],
            "interest_projects": ["모바일 앱", "AI·데이터"],
            "collaboration_styles": ["일정 관리", "문서 정리"],
            "keywords": ["fastapi", "llm", "모바일 앱"],
        }

    monkeypatch.setattr(model_api, "analyze_bio", fake_analyze_bio)

    patched = client.patch(
        "/v1/me",
        headers=headers,
        json={"bio": "백엔드와 AI 서비스 기획에 관심이 있습니다. email@hidden.test"},
    )
    assert patched.status_code == 200
    body = patched.json()
    assert len(calls) == 1
    assert "hidden.test" not in calls[0]
    assert body["bio_analysis"]["strength_roles"] == ["백엔드 개발", "서비스 기획"]
    assert body["bio_analysis"]["interest_projects"] == ["모바일 앱", "AI·데이터"]
    assert set(body["keywords"]) >= {"campus-map", "fastapi", "llm", "모바일 앱"}

    # Manual tag edit via PATCH /v1/me does NOT re-call LLM and persists user edits.
    edited = client.patch(
        "/v1/me",
        headers=headers,
        json={
            "bio_analysis": {
                "strength_roles": ["백엔드 개발"],
                "interest_projects": ["웹 서비스"],
                "collaboration_styles": ["원활한 소통"],
            }
        },
    )
    assert edited.status_code == 200
    assert len(calls) == 1
    assert edited.json()["bio_analysis"]["strength_roles"] == ["백엔드 개발"]
    assert edited.json()["bio_analysis"]["interest_projects"] == ["웹 서비스"]

    # Explicit POST /v1/me/bio/analyze re-runs LLM analysis.
    reanalyzed = client.post("/v1/me/bio/analyze", headers=headers)
    assert reanalyzed.status_code == 200
    assert len(calls) == 2
    assert reanalyzed.json()["bio_analysis"]["strength_roles"] == ["백엔드 개발", "서비스 기획"]

    # When LLM fails, PATCH /v1/me still succeeds and falls back to local_model.analyze_bio.
    def failing_llm(_: str):
        raise RuntimeError("model_unavailable")

    monkeypatch.setattr(model_api, "analyze_bio", failing_llm)
    fallback = client.patch(
        "/v1/me",
        headers=headers,
        json={"bio": "플러터 모바일 앱 개발과 일정 관리를 잘합니다."},
    )
    assert fallback.status_code == 200
    assert "모바일 앱" in fallback.json()["bio_analysis"]["interest_projects"]
    assert "일정 관리" in fallback.json()["bio_analysis"]["collaboration_styles"]

    # Clearing bio clears bio_analysis while preserving portfolio keywords.
    cleared = client.patch("/v1/me", headers=headers, json={"bio": ""})
    assert cleared.status_code == 200
    assert cleared.json()["bio_analysis"] is None
    assert cleared.json()["keywords"] == ["campus-map"]

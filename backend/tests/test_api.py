import json
from concurrent.futures import ThreadPoolExecutor
from dataclasses import replace
from datetime import timedelta
from http.server import BaseHTTPRequestHandler, HTTPServer
from threading import Barrier, Thread
from uuid import UUID, uuid4

import httpx
import jwt
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import func, select
from sqlalchemy.orm import sessionmaker
from sqlalchemy.schema import CreateSchema, DropSchema

from app import auth, local_model, model_api
from app.config import OPENAI_CHAT_URL, OPENAI_DECISIONS_URL, ModelEndpoint, Settings, model_endpoint
from app.db import Base, SCHEMA, engine, now, session
from app.main import app
from app.models import ActiveReservation, MatchProposal, MatchRequest, Notification, PortfolioItem
from app.models import PortfolioSummary, SchoolVerification, Team, TeamMember, User
from app.portfolio import save_normalized
from app.worker import MAX_FAILURES, recover_leases, run_once

SECRET = "local integration test jwt key / do not reuse"


def token(user_id, **overrides):
    claims = {
        "sub": str(user_id), "email": f"{user_id}@test.example", "role": "authenticated", "iss": auth.settings.issuer,
        "aud": "authenticated", "exp": now() + timedelta(minutes=5), **overrides,
    }
    return {"Authorization": f"Bearer {jwt.encode(claims, SECRET, algorithm='HS256')}"}


@pytest.fixture
def env(monkeypatch):
    # The suite uses local fixtures even when the deployed API has paid models enabled.
    monkeypatch.setattr(model_api, "settings", replace(model_api.settings, portfolio_model=None, matching_model=None))
    name = "dalrigi_test_" + uuid4().hex[:16]
    isolated = engine.execution_options(schema_translate_map={SCHEMA: name})
    with engine.begin() as conn:
        conn.execute(CreateSchema(name))
    try:
        Base.metadata.create_all(isolated)
        factory = sessionmaker(isolated, expire_on_commit=False)
        ids = [uuid4() for _ in range(5)]
        with factory.begin() as db:
            for index, uid in enumerate(ids):
                db.add(User(
                    user_id=uid, email=f"student{index}@test.example", name=f"Student {index}",
                    school="hanbit" if index < 2 else "saebom", department="Engineering", grade=2 + index % 2,
                    friend_code=f"test{index}", is_reviewer=index == 4,
                ))
            db.flush()
            db.add_all([PortfolioSummary(user_id=uid) for uid in ids])

        def isolated_session():
            with factory() as db:
                yield db

        monkeypatch.setattr(auth, "settings", replace(auth.settings, jwt_secret=SECRET, audience="authenticated"))
        app.dependency_overrides[session] = isolated_session
        with TestClient(app) as client:
            yield client, factory, ids
    finally:
        app.dependency_overrides.pop(session, None)
        with engine.begin() as conn:
            conn.execute(DropSchema(name, cascade=True))


def call(client, uid, method, path, status=200, **kwargs):
    response = client.request(method, "/v1" + path, headers=token(uid), **kwargs)
    assert response.status_code == status, response.text
    return response.json() if response.content else None


def create(client, uid, **changes):
    result = call(client, uid, "POST", "/match-requests", 201, json={
        "grade_filter": [2, 3], "keywords": ["campus-map"], **changes,
    })
    return f"/match-requests/{result['request_id']}"


def submit(client, uid, path, expected=202):
    return call(client, uid, "POST", path + "/submit", expected)


def approve_schools(factory, *uids):
    with factory.begin() as db:
        for uid in uids:
            db.add(SchoolVerification(
                user_id=uid, school=db.get(User, uid).school, evidence=b"proof", status="APPROVED", reviewed_at=now(),
            ))


def friends(client, first, second):
    call(client, first, "POST", "/friendships", json={"user_id": str(second)})
    return call(client, second, "PUT", f"/friendships/{first}/response", json={"status": "ACCEPTED"})


def queue_team(env):
    client, factory, (a, b, c, d, _) = env
    approve_schools(factory, a, b, c, d)
    friends(client, a, b)
    paths = [create(client, uid) for uid in (a, c, d)]
    call(client, a, "POST", paths[0] + "/invites", 201, json={"user_id": str(b)})
    assert call(client, a, "GET", paths[0])["member_ids"] == [str(a)]
    assert call(client, b, "GET", "/match-requests/invites/incoming")[0]["status"] == "PENDING"
    call(client, b, "PUT", paths[0] + "/invites/response", json={"status": "ACCEPTED"})
    assert set(call(client, a, "GET", paths[0])["member_ids"]) == {str(a), str(b)}
    for uid, path in zip((a, c, d), paths, strict=True):
        assert submit(client, uid, path)["status"] == "QUEUED"
    return paths


def proposal_path(env):
    return f"/match-proposals/{run_once(env[1])}"


def vote(client, uid, path, status=200, decision="ACCEPTED"):
    return call(client, uid, "PUT", path + "/response", status, json={"status": decision})


def test_submit_requires_approved_school_for_every_member(env):
    client, factory, (a, b, c, _, reviewer) = env
    friends(client, a, b)
    request = create(client, a)
    call(client, a, "POST", request + "/invites", 201, json={"user_id": str(b)})
    call(client, b, "PUT", request + "/invites/response", json={"status": "ACCEPTED"})
    # A school saved on the profile is not enough: the leader has no approved verification yet.
    assert submit(client, a, request, 422)["detail"] == "party_school_unverified"
    approve_schools(factory, a)
    # The invited member's verification was rejected, so the party still cannot apply.
    with factory.begin() as db:
        db.add(SchoolVerification(
            user_id=b, school="hanbit", evidence=b"proof", status="REJECTED", reviewed_at=now(), reviewer_id=reviewer,
        ))
    assert submit(client, a, request, 422)["detail"] == "party_school_unverified"
    # Approval for another school does not count for the school on the profile.
    with factory.begin() as db:
        db.add(SchoolVerification(user_id=b, school="saebom", evidence=b"proof", status="APPROVED", reviewed_at=now()))
    assert submit(client, a, request, 422)["detail"] == "party_school_unverified"
    approve_schools(factory, b)
    assert submit(client, a, request)["status"] == "QUEUED"
    solo = create(client, c)
    assert submit(client, c, solo, 422)["detail"] == "party_school_unverified"


def test_school_review_count_matches_queue_after_email_confirmation(env):
    from app.models import SchoolVerification
    client, factory, (a, _, _, _, reviewer) = env
    with factory.begin() as db:
        db.get(User, a).email_confirmed_at = None
        db.add(SchoolVerification(user_id=a, school="hanbit", evidence=b"proof"))

    def check(expected):
        queue = call(client, reviewer, "GET", "/admin/school-verifications?status=PENDING")
        overview = call(client, reviewer, "GET", "/admin/overview")
        assert overview["pending_school_verifications"] == len(queue) == expected
        return queue

    check(0)
    with factory.begin() as db:
        db.get(User, a).email_confirmed_at = now()
    item = check(1)[0]
    call(client, reviewer, "PUT", f"/admin/school-verifications/{item['verification_id']}/response",
         json={"status": "APPROVED"})
    check(0)


def test_profile_consent_and_private_school_review(env):
    client, _, (a, b, _, _, reviewer) = env
    assert client.get("/v1/me").status_code == 401
    newcomer = uuid4()
    assert call(client, newcomer, "GET", "/me")["user_id"] == str(newcomer)
    patch = call(client, newcomer, "PATCH", "/me", json={
        "name": "Test student", "grade": 3, "consent": {"policy_version": "2026-11", "accepted": True},
    })
    assert patch["name"] == "Test student"
    assert list(patch["consents"].values())[0]["accepted"] is True
    requested = call(client, a, "POST", "/me/school-verifications", 201, json={
        "school": "hanbit", "evidence_base64": "cHJvb2Y=",
    })
    assert "evidence" not in requested
    assert call(client, a, "GET", "/me/school-verifications")[0]["status"] == "PENDING"
    call(client, a, "GET", "/admin/school-verifications", 403)
    review_path = f"/admin/school-verifications/{requested['verification_id']}/response"
    call(client, b, "PUT", review_path, 403, json={"status": "APPROVED"})
    assert len(call(client, reviewer, "GET", "/admin/school-verifications")) == 1
    evidence = f"/v1/me/school-verifications/{requested['verification_id']}/evidence"
    assert client.get(evidence, headers=token(a)).content == b"proof"
    assert client.get(evidence, headers=token(reviewer)).content == b"proof"
    assert client.get(evidence, headers=token(b)).status_code == 404
    assert call(client, reviewer, "PUT", review_path, json={"status": "APPROVED"})["status"] == "APPROVED"
    assert call(client, a, "GET", "/me")["school_verification_status"] == "APPROVED"


@pytest.mark.parametrize("invalid", [
    {"iss": "http://other/auth/v1"}, {"aud": "anon"}, {"exp": 1}, {"sub": "not-a-uuid"}, {"role": "anon"},
])
def test_invalid_jwt_claims(env, invalid):
    client, _, ids = env
    assert client.get("/v1/me", headers=token(ids[0], **invalid)).status_code == 401


def test_jwt_signature_is_verified(env):
    client, _, ids = env
    headers = token(ids[0])
    value = headers["Authorization"]
    signature_start = value.rindex(".") + 1
    alternative = "a" if value[signature_start] != "a" else "b"
    headers["Authorization"] = value[:signature_start] + alternative + value[signature_start + 1:]
    assert client.get("/v1/me", headers=headers).status_code == 401


def test_concurrent_final_acceptance_creates_one_four_member_team(env):
    client, factory, (a, b, c, d, stranger) = env
    paths = queue_team(env)
    proposal = proposal_path(env)
    proposal_id = UUID(proposal.rsplit("/", 1)[-1])
    assert call(client, a, "GET", paths[0])["proposal_id"] == str(proposal_id)
    assert len(call(client, a, "GET", proposal)["parties"]) == 3
    assert call(client, b, "GET", proposal)["can_respond"] is False
    call(client, stranger, "GET", proposal, 404)
    vote(client, b, proposal, 403)
    for uid in (a, c):
        assert vote(client, uid, proposal)["status"] == "PENDING"
        assert call(client, a, "GET", "/teams") == []

    start = Barrier(2, timeout=10)

    def accept():
        start.wait()
        return vote(client, d, proposal)

    with ThreadPoolExecutor(max_workers=2) as pool:
        results = [pool.submit(accept) for _ in range(2)]
        team_ids = {future.result(timeout=15)["team_id"] for future in results}
    assert len(team_ids) == 1
    team_id = team_ids.pop()
    assert all(call(client, uid, "GET", f"/teams/{team_id}")["team_id"] == team_id for uid in (a, b, c, d))
    call(client, stranger, "GET", f"/teams/{team_id}", 404)
    assert call(client, stranger, "GET", "/notifications") == []
    vote(client, d, proposal, 409, decision="REJECTED")
    with factory() as db:
        assert db.scalar(select(func.count()).select_from(Team)) == 1
        assert set(db.scalars(select(TeamMember.user_id))) == {a, b, c, d}
        assert db.scalar(select(func.count()).select_from(ActiveReservation)) == 0
        assert db.scalar(select(func.count()).select_from(Notification).where(
            Notification.kind == "TEAM_CONFIRMED", Notification.proposal_id == proposal_id
        )) == 4
    for uid in (a, b, c, d):
        assert {item["kind"] for item in call(client, uid, "GET", "/notifications")} == {
            "PROPOSAL_CREATED", "TEAM_CONFIRMED",
        }


def test_invite_rejection_queue_freeze_and_active_reservation(env):
    client, factory, (a, b, c, _, _) = env
    approve_schools(factory, a)
    friends(client, a, b)
    friends(client, a, c)
    request = create(client, a)
    call(client, a, "POST", request + "/invites", 201, json={"user_id": str(b)})
    call(client, b, "PUT", request + "/invites/response", json={"status": "REJECTED"})
    assert call(client, a, "GET", request)["member_ids"] == [str(a)]
    call(client, a, "POST", request + "/invites", 201, json={"user_id": str(c)})
    submit(client, a, request)
    call(client, c, "PUT", request + "/invites/response", 409, json={"status": "ACCEPTED"})
    other = create(client, a)
    assert submit(client, a, other, 409)["detail"] == "active_request_exists"
    assert run_once(factory) is None
    assert call(client, a, "GET", request)["failure_reason"] == "no_candidates"
    assert call(client, a, "POST", request + "/cancel")["status"] == "CANCELLED"
    assert submit(client, a, other)["status"] == "QUEUED"


def test_partial_team_waits_for_fill_window_then_matches(env):
    client, factory, (a, _, c, d, _) = env
    approve_schools(factory, a, c, d)
    paths = [create(client, uid, min_team_size=3, max_team_size=6) for uid in (a, c, d)]
    for uid, path in zip((a, c, d), paths, strict=True):
        submit(client, uid, path)
    # Three of six seats are filled, so a fresh queue keeps waiting for more people.
    assert run_once(factory) is None
    assert call(client, a, "GET", paths[0])["failure_reason"] == "no_candidates"
    with factory.begin() as db:
        for row in db.scalars(select(MatchRequest)):
            row.requested_at = row.next_attempt_at = now() - timedelta(seconds=121)
    proposal = proposal_path(env)
    assert len(call(client, a, "GET", proposal)["parties"]) == 3


@pytest.mark.parametrize("final_status", ["EXPIRED", "REJECTED"])
def test_proposal_end_releases_every_party_for_new_applications(env, final_status):
    client, factory, (a, b, c, d, _) = env
    paths = queue_team(env)
    proposal = proposal_path(env)
    if final_status == "EXPIRED":
        with factory.begin() as db:
            row = db.get(MatchProposal, UUID(proposal.rsplit("/", 1)[-1]))
            row.expires_at = now() - timedelta(seconds=1)
        assert vote(client, a, proposal, 409)["detail"] == "proposal_expired"
        assert run_once(factory) is None
    else:
        assert vote(client, a, proposal, decision="REJECTED")["status"] == final_status
        assert vote(client, a, proposal, decision="REJECTED")["status"] == final_status
        vote(client, c, proposal, 409)
    for uid, path in zip((a, c, d), paths, strict=True):
        assert call(client, uid, "GET", path)["status"] == final_status
    for uid in (a, b, c, d):
        assert [n["kind"] for n in call(client, uid, "GET", "/notifications")].count("PROPOSAL_" + final_status) == 1
        assert submit(client, uid, create(client, uid))["status"] == "QUEUED"


def test_invalid_model_output_retries_then_fails_and_keeps_model_input_private(env):
    client, factory, (a, b, c, d, _) = env
    raw = "role: engineer\ncontribution: built the map private@hidden.example /private/proof.pdf\nkeywords: campus-map"
    call(client, a, "POST", "/me/portfolio-items", 201, json={
        "title": "Private source", "raw_text": raw, "source_file_ref": "private-bucket/file-key",
    })
    call(client, a, "PATCH", "/me", json={"department": "Engineering contact@hidden.example 010-1234-5678"})
    paths = queue_team(env)
    anchor_id = UUID(paths[0].rsplit("/", 1)[-1])

    def assert_private_payload(payload):
        assert payload["criteria"] == {"role_fit": 0.45, "reliability": 0.25, "related_experience": 0.30}
        assert payload["combinations"] == [["p01", "p02", "p03"]]
        candidates = payload["candidates"]
        assert len(candidates) == 4
        assert all(candidate["peer_rating"] is None for candidate in candidates)
        assert {candidate["party_id"] for candidate in candidates} == {"p01", "p02", "p03"}
        assert any(candidate["projects"] == [{"role": "engineer", "contribution": "built the map", "result": ""}]
                   for candidate in candidates)
        for forbidden in (
            "raw_text", "source_file_ref", "private-bucket", "hidden.example", "010-1234", "proof.pdf",
            *(str(uid) for uid in (a, b, c, d)), "personal_score",
        ):
            assert forbidden not in str(payload)

    seen = []

    def recording(payload):
        seen.append(payload)
        return {"party_ids": ["p01", "p01", "p02"], "reason": "duplicate"}

    for _ in range(MAX_FAILURES):
        with factory.begin() as db:
            db.get(MatchRequest, anchor_id).next_attempt_at = now() - timedelta(seconds=10)
        assert run_once(factory, model=recording) is None
    assert len(seen) == MAX_FAILURES
    for payload in seen:
        assert_private_payload(payload)
    assert call(client, a, "GET", paths[0])["status"] == "FAILED"
    with factory() as db:
        assert db.scalar(select(func.count()).select_from(MatchProposal)) == 0
        assert db.get(ActiveReservation, a) is None
        assert db.get(ActiveReservation, b) is None


def test_model_result_after_lease_expiry_is_discarded_then_recovered(env):
    _, factory, _ = env
    paths = queue_team(env)
    rid = UUID(paths[0].rsplit("/", 1)[-1])

    def slow(payload):
        with factory.begin() as db:
            db.get(MatchRequest, rid).lease_until = now() - timedelta(seconds=1)
        return local_model.choose_parties(payload)

    assert run_once(factory, model=slow) is None
    with factory.begin() as db:
        row = db.get(MatchRequest, rid)
        assert row.status == "PROCESSING"
        assert db.scalar(select(func.count()).select_from(MatchProposal)) == 0
        recover_leases(db)
        assert row.status == "QUEUED" and row.failure_reason == "lease_expired"
        row.next_attempt_at = now() - timedelta(seconds=10)
    assert run_once(factory) is not None


def test_final_save_rechecks_current_filters(env):
    client, factory, (_, _, _, d, _) = env
    paths = queue_team(env)

    def changed(payload):
        # An approved member cannot change school through PATCH /me, so move them directly.
        with factory.begin() as db:
            db.get(User, d).school = "badagil"
        return local_model.choose_parties(payload)

    assert run_once(factory, model=changed) is None
    with factory() as db:
        assert db.scalar(select(func.count()).select_from(MatchProposal)) == 0
        assert db.get(MatchRequest, UUID(paths[0].rsplit("/", 1)[-1])).failure_reason == "candidates_changed"


def test_old_normalization_cannot_overwrite_new_text(env):
    client, factory, (a, b, _, _, _) = env
    base = "/me/portfolio-items"
    item = call(client, a, "POST", base, 201, json={
        "title": "Old", "raw_text": "role: designer\nkeywords: old",
    })
    item_id = UUID(item["item_id"])
    with factory() as db:
        old_revision = db.get(PortfolioItem, item_id).revision
    assert call(client, a, "GET", "/me")["keywords"] == ["old"]
    path = f"{base}/{item_id}"
    call(client, b, "PATCH", path, 404, json={"raw_text": "keywords: other"})
    updated = call(client, a, "PATCH", path, json={"raw_text": "role: coder\nkeywords: fresh"})
    assert updated["normalized_text"]["role"] == "coder"
    with factory() as db:
        assert save_normalized(db, a, item_id, old_revision, local_model.normalize("keywords: old")) is False
    assert call(client, a, "GET", "/me")["keywords"] == ["fresh"]
    call(client, a, "DELETE", path, 204)
    assert call(client, a, "GET", "/me")["keywords"] == []


@pytest.mark.parametrize("matching_protocol", ["task_json", "decisions_predicate"])
def test_both_remote_models_over_http(env, monkeypatch, matching_protocol):
    client, factory, (a, b, c, d, _) = env
    calls = []
    portfolio = {"role": "설계", "contribution": "지도 검색", "result": "발표", "keywords": ["campus-map"]}

    class ModelServer(BaseHTTPRequestHandler):
        def do_POST(self):
            body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            calls.append((self.path, self.headers["Authorization"], body))
            if self.path == "/v1/chat/completions":
                output = {"choices": [{"message": {"content": json.dumps(portfolio)}, "finish_reason": "stop"}]}
            elif self.path == "/v1/decisions":
                output = {"answers": [
                    {"type": "predicate", "name": question["name"], "probability": 0.8}
                    for question in body["questions"]
                ]}
            else:
                output = {"party_ids": body["input"]["combinations"][0], "reason": "관심 키워드 일치"}
            data = json.dumps(output).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def log_message(self, *_):
            pass

    with HTTPServer(("127.0.0.1", 0), ModelServer) as server:
        origin = f"http://127.0.0.1:{server.server_port}"
        monkeypatch.setenv("MODEL_MODE", "api")
        monkeypatch.setenv("PORTFOLIO_MODEL", "general_llm")
        monkeypatch.setenv("MATCHING_MODEL", "system_one")
        monkeypatch.setenv("GENERAL_LLM_PROTOCOL", "chat_completions")
        monkeypatch.setenv("GENERAL_LLM_URL", origin + "/v1/chat/completions")
        monkeypatch.setenv("GENERAL_LLM_MODEL", "general-test")
        monkeypatch.setenv("GENERAL_LLM_API_KEY", "general-test-key")
        matching_path = "/v1/decisions" if matching_protocol == "decisions_predicate" else "/system-one"
        matching_model = "gpt-6-luna" if matching_protocol == "decisions_predicate" else "one-test"
        monkeypatch.setenv("SYSTEM_ONE_PROTOCOL", matching_protocol)
        monkeypatch.setenv("SYSTEM_ONE_URL", origin + matching_path)
        monkeypatch.setenv("SYSTEM_ONE_MODEL", matching_model)
        monkeypatch.setenv("SYSTEM_ONE_API_KEY", "one-test-key")
        monkeypatch.setattr(model_api, "settings", Settings())
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            item = call(client, a, "POST", "/me/portfolio-items", 201, json={
                "title": "private title", "raw_text": "지도 검색 user@hidden.example",
                "source_file_ref": "private-bucket/proof.pdf",
            })
            assert item["normalized_text"] == portfolio
            queue_team(env)
            path = proposal_path(env)
            for leader in (a, c, d):
                result = vote(client, leader, path)
            assert result["status"] == "CONFIRMED"
            if matching_protocol == "decisions_predicate":
                assert result["reason"].endswith("80.0점")
            else:
                assert result["reason"] == "관심 키워드 일치"
            team = call(client, b, "GET", "/teams/" + result["team_id"])
            assert {row["user_id"] for row in team["members"]} == {str(uid) for uid in (a, b, c, d)}
        finally:
            server.shutdown()
            thread.join()

    assert len(calls) == 2
    path, key, body = calls[0]
    assert (path, key, body["model"]) == ("/v1/chat/completions", "Bearer general-test-key", "general-test")
    assert json.loads(body["messages"][1]["content"]) == {"text": "지도 검색"}
    path, key, body = calls[1]
    assert (path, key, body["model"]) == (matching_path, "Bearer one-test-key", matching_model)
    if matching_protocol == "decisions_predicate":
        assert {question["name"] for question in body["questions"]} == {
            "team_0_role_fit", "team_0_reliability", "team_0_related_experience",
        }
        assert all(question["type"] == "predicate" for question in body["questions"])
        payload = json.loads(body["input"])
    else:
        assert body["task"] == "choose_parties"
        payload = body["input"]
    assert len(payload["candidates"]) == 4
    assert any(candidate["projects"] for candidate in payload["candidates"])
    assert all(candidate["peer_rating"] is None for candidate in payload["candidates"])
    for private in ["user@hidden.example", "private-bucket", "private title", *(str(uid) for uid in (a, b, c, d))]:
        assert private not in str(calls)


def test_predicate_matching_uses_weighted_scores_and_rejects_refusal(monkeypatch):
    endpoint = ModelEndpoint("https://provider.test/v1/decisions", "decisions_predicate", "gpt-6-luna", "", 1)
    payload = {"combinations": [["p01", "p02"], ["p01", "p03"]]}
    answers = [
        {"type": "predicate", "name": f"team_{index}_{criterion}", "probability": probability}
        for index, scores in enumerate(((0.95, 0.2, 0.8), (0.6, 0.9, 0.8)))
        for criterion, probability in zip(("role_fit", "reliability", "related_experience"), scores, strict=True)
    ]
    response = {"answers": list(reversed(answers))}
    monkeypatch.setattr(model_api, "post_json", lambda *_: response)
    result = model_api.choose_with_predicates(endpoint, payload)
    assert result["party_ids"] == ["p01", "p03"]
    assert result["reason"].endswith("73.5점")
    response["answers"][0] = {"type": "refusal", "name": answers[-1]["name"]}
    with pytest.raises(model_api.InvalidModelResponse):
        model_api.choose_with_predicates(endpoint, payload)


@pytest.mark.parametrize(("matching_url", "general_url", "matching_key", "expected"), [
    (OPENAI_DECISIONS_URL, OPENAI_CHAT_URL, "", "general-test-key"),
    (OPENAI_DECISIONS_URL, OPENAI_CHAT_URL, "separate-test-key", "separate-test-key"),
    ("https://provider.test/v1/decisions", OPENAI_CHAT_URL, "", ""),
    (OPENAI_DECISIONS_URL, "https://provider.test/v1/chat/completions", "", None),
])
def test_decisions_key_reuse_only_for_openai(monkeypatch, matching_url, general_url, matching_key, expected):
    for name, value in {
        "MODEL_MODE": "api", "MATCHING_MODEL": "system_one", "SYSTEM_ONE_PROTOCOL": "decisions_predicate",
        "SYSTEM_ONE_URL": matching_url, "SYSTEM_ONE_MODEL": "gpt-6-luna", "SYSTEM_ONE_API_KEY": matching_key,
        "GENERAL_LLM_URL": general_url, "GENERAL_LLM_API_KEY": "general-test-key",
    }.items():
        monkeypatch.setenv(name, value)

    if expected is None:
        with pytest.raises(ValueError, match="SYSTEM_ONE_API_KEY"):
            model_endpoint("MATCHING_MODEL", "system_one")
    else:
        assert model_endpoint("MATCHING_MODEL", "system_one").api_key == expected


def test_prompt_file_edits_apply_to_next_model_call(tmp_path, monkeypatch):
    defaults = model_api.PROMPTS_FILE.read_text(encoding="utf-8")
    prompt_file = tmp_path / "model_prompts.toml"
    monkeypatch.setattr(model_api, "PROMPTS_FILE", prompt_file)
    chat_endpoint = ModelEndpoint("https://provider.test/chat", "chat_completions", "test", "", 1)
    decisions_endpoint = replace(chat_endpoint, url="https://provider.test/decisions", protocol="decisions_predicate")
    monkeypatch.setattr(model_api, "settings", replace(
        model_api.settings, portfolio_model=chat_endpoint, matching_model=decisions_endpoint,
    ))
    requests = []

    def fake_post(endpoint, body):
        requests.append(body)
        if endpoint is chat_endpoint:
            return {"choices": [{"message": {"content": "{}"}}]}
        return {"answers": [
            {"type": "predicate", "name": question["name"], "probability": 0.8}
            for question in body["questions"]
        ]}

    monkeypatch.setattr(model_api, "post_json", fake_post)
    for marker in ("첫 문구", "수정된 문구"):
        # Editors may atomically replace a file when saving.
        temporary = prompt_file.with_suffix(".tmp")
        temporary.write_text(defaults.replace("학생 경험에서", marker).replace("구성원의 전공과", marker), encoding="utf-8-sig")
        temporary.replace(prompt_file)
        model_api.normalize("입력 경험")
        model_api.choose_parties({"combinations": [["p01", "p02"]]})
        assert requests[-2]["messages"][0]["content"].startswith(marker)
        assert json.loads(requests[-2]["messages"][1]["content"]) == {"text": "입력 경험"}
        instructions = requests[-1]["questions"][0]["instructions"]
        assert marker in instructions and "p01, p02" in instructions

    prompt_file.write_text("[chat_completions", encoding="utf-8")
    with pytest.raises(RuntimeError, match="model_prompt_config_error"):
        model_api.normalize("입력 경험")
    assert len(requests) == 4


@pytest.mark.parametrize(("response", "reason"), [
    (httpx.Response(503), "model_unavailable"),
    (httpx.Response(200, json={"choices": []}), "invalid_model_response"),
    (httpx.Response(200, json={"choices": [{"message": {"content": "partial"}}]}), "invalid_model_response"),
])
def test_remote_failure_preserves_raw_text_and_requeues(env, monkeypatch, response, reason):
    client, factory, (a, _, _, _, _) = env
    endpoint = ModelEndpoint("http://provider.test/chat", "chat_completions", "test", "", 1)
    monkeypatch.setattr(model_api, "settings", replace(model_api.settings, portfolio_model=endpoint, matching_model=endpoint))
    with httpx.Client(transport=httpx.MockTransport(lambda _: httpx.Response(response.status_code, content=response.content))) as provider:
        monkeypatch.setattr(model_api.httpx, "stream", provider.stream)
        item = call(client, a, "POST", "/me/portfolio-items", 201, json={"title": "지도", "raw_text": "지도 검색"})
        assert item["raw_text"] == "지도 검색" and item["normalized_text"] is None
        paths = queue_team(env)
        assert run_once(factory) is None
    request = call(client, a, "GET", paths[0])
    assert (request["status"], request["failure_reason"], request["proposal_id"]) == ("QUEUED", reason, None)


def test_sanctions_lifecycle(env):
    from app.models import UserSanction
    client, factory, (a, b, _, _, reviewer) = env
    path = "/admin/sanctions"
    body = {"user_id": str(a), "sanction_type": "WARNING", "reason": "경고 사유"}
    call(client, b, "POST", path, 403, json=body)
    call(client, reviewer, "POST", path, 403, json={**body, "user_id": str(reviewer)})
    call(client, reviewer, "POST", path, 422, json={**body, "reason": " "})
    warning = call(client, reviewer, "POST", path, 201, json=body)
    assert call(client, a, "GET", "/me")["pending_warnings"][0]["reason"] == body["reason"]
    ack = f"/me/warnings/{warning['sanction_id']}/acknowledge"
    call(client, b, "POST", ack, 404)
    call(client, a, "POST", ack, 204)
    assert not call(client, a, "GET", "/me")["pending_warnings"]
    body.update(sanction_type="TEMPORARY")
    for days in [None, 0, 2, -1]:
        call(client, reviewer, "POST", path, 422, json={**body, "days": days})
    auth_headers = token(a)
    temp = call(client, reviewer, "POST", path, 201, json={**body, "days": 7})
    call(client, reviewer, "POST", path, 409, json={**body, "days": 7})
    blocked = client.get("/v1/me/certifications", headers=auth_headers)
    assert blocked.status_code == 403
    assert blocked.json()["detail"]["code"] == "ACCOUNT_SUSPENDED"
    assert call(client, a, "GET", "/me")["restriction"]["ends_at"]
    assert call(client, reviewer, "GET", f"/admin/users/{a}")["restricted"]
    item = f"{path}/{temp['sanction_id']}"
    extended = call(client, reviewer, "PATCH", item, json={"days": 3})
    assert extended["ends_at"] > temp["ends_at"]
    with factory.begin() as db:
        row = db.get(UserSanction, UUID(temp["sanction_id"]))
        row.starts_at = now() - timedelta(days=11)
        row.ends_at = now() - timedelta(days=1)
    assert client.get("/v1/me/certifications", headers=auth_headers).status_code == 200
    call(client, reviewer, "PATCH", item, 409, json={"days": 3})
    body.update(sanction_type="PERMANENT")
    permanent = call(client, reviewer, "POST", path, 201, json=body)
    item = f"{path}/{permanent['sanction_id']}"
    assert call(client, a, "GET", "/me")["restriction"]["ends_at"] is None
    call(client, reviewer, "PATCH", item, 409, json={"days": 1})
    call(client, reviewer, "POST", item + "/revoke", json={"reason": "해제"})
    assert client.get("/v1/me/certifications", headers=auth_headers).status_code == 200
    history = call(client, reviewer, "GET", path)
    assert len(history) == 3 and not any(r["active"] for r in history)
    assert history[0]["revoked_by"] == str(reviewer)


def test_report_sanction_atomicity(env):
    client, _, (a, b, c, d, reviewer) = env
    queue_team(env)
    prop = proposal_path(env)
    for leader in (a, c, d):
        res = vote(client, leader, prop)
    report = call(client, a, "POST", f"/teams/{res['team_id']}/reports", 201, json={
        "reported_user_id": str(b), "reason": "욕설", "description": "팀 채팅 욕설",
    })
    path = f"/admin/reports/{report['report_id']}"
    decision = {"sanction_type": "TEMPORARY", "days": 1, "reason": "욕설"}
    body = {"status": "RESOLVED", "sanction": decision}
    call(client, reviewer, "PUT", path, 422, json={**body, "status": "DISMISSED"})
    assert call(client, reviewer, "GET", "/admin/reports")[0]["status"] == "RECEIVED"
    call(client, reviewer, "PUT", path, json=body)
    call(client, reviewer, "PUT", path, 409, json=body)
    assert call(client, reviewer, "GET", "/admin/reports")[0]["status"] == "RESOLVED"
    assert call(client, reviewer, "GET", "/admin/sanctions")[0]["report_id"] == report["report_id"]
    call(client, b, "GET", "/me/certifications", 403)


def test_admin_console_endpoints_and_report_resolution(env):
    client, _, (a, b, c, d, reviewer) = env
    # HTML page loads cleanly with PRO Z admin login gate
    html = client.get("/admin")
    assert html.status_code == 200
    assert "PRO Z 관리자 페이지" in html.text
    assert 'id="login-gate"' in html.text

    # Confirm a 4-person team, send a message, add a rating, and create a report
    queue_team(env)
    prop = proposal_path(env)
    for leader in (a, c, d):
        res = vote(client, leader, prop)
    team_id = res["team_id"]
    assert team_id is not None

    call(client, a, "POST", f"/teams/{team_id}/messages", 201, json={"content": "첫 회의 시간 정해요"})
    blocked = call(client, a, "POST", f"/teams/{team_id}/ratings", 409, json={
        "ratee_user_id": str(b), "score": 5, "comment": "협업이 빨라요",
    })
    assert blocked["detail"] == "team_not_completed"
    first_vote = call(client, a, "POST", f"/teams/{team_id}/complete", 200)
    assert first_vote["status"] == "ACTIVE"
    assert first_vote["complete_vote_count"] == 1
    assert first_vote["required_vote_count"] == 2
    completed = call(client, b, "POST", f"/teams/{team_id}/complete", 200)
    assert completed["status"] == "COMPLETED"
    call(client, a, "POST", f"/teams/{team_id}/ratings", 201, json={
        "ratee_user_id": str(b), "score": 5, "comment": "협업이 빨라요",
    })
    created_report = call(client, a, "POST", f"/teams/{team_id}/reports", 201, json={
        "reported_user_id": str(b), "reason": "연락 두절", "keywords": ["무단 불참"], "description": "회의 불참",
    })
    report_id = created_report["report_id"]

    # Non-reviewers are blocked on all admin endpoints
    call(client, a, "GET", "/admin/overview", 403)
    call(client, a, "GET", "/admin/reports", 403)
    call(client, a, "PUT", f"/admin/reports/{report_id}", 403, json={"status": "RESOLVED"})
    call(client, a, "GET", "/admin/users", 403)
    call(client, a, "GET", "/admin/teams", 403)
    call(client, a, "GET", f"/admin/teams/{team_id}", 403)

    # Overview reflects users, open report, and confirmed team
    summary = call(client, reviewer, "GET", "/admin/overview")
    assert summary["total_users"] == 5
    assert summary["open_reports"] == 1
    assert summary["total_reports"] == 1
    assert summary["total_teams"] == 1

    # Team list & detail expose activity status, messages, ratings, and reports
    team_list = call(client, reviewer, "GET", "/admin/teams?status_filter=REPORTED")
    assert len(team_list) == 1
    assert team_list[0]["activity_status"] == "REPORTED"
    assert team_list[0]["message_count"] == 3
    assert team_list[0]["rating_count"] == 1
    assert team_list[0]["open_report_count"] == 1

    detail = call(client, reviewer, "GET", f"/admin/teams/{team_id}")
    assert len(detail["members"]) == 4
    assert len(detail["recent_messages"]) == 3
    assert detail["recent_messages"][0]["content"] == "첫 회의 시간 정해요"
    assert len(detail["ratings"]) == 1
    assert detail["ratings"][0]["score"] == 5
    assert len(detail["reports"]) == 1

    # User profile detail includes participating teams and received reports
    user_info = call(client, reviewer, "GET", f"/admin/users/{b}")
    assert len(user_info["teams"]) == 1
    assert user_info["teams"][0]["team_id"] == team_id
    assert len(user_info["received_reports"]) == 1

    # Resolving the report records reviewer, note, timestamp and updates status
    resolved = call(client, reviewer, "PUT", f"/admin/reports/{report_id}", json={
        "status": "RESOLVED", "resolution_note": "경고 안내 완료",
    })
    assert resolved["status"] == "RESOLVED"
    assert resolved["resolution_note"] == "경고 안내 완료"
    assert resolved["reviewer_id"] == str(reviewer)
    assert resolved["resolved_at"] is not None

    after_summary = call(client, reviewer, "GET", "/admin/overview")
    assert after_summary["open_reports"] == 0
    after_team = call(client, reviewer, "GET", f"/admin/teams/{team_id}")
    assert after_team["open_report_count"] == 0
    assert after_team["activity_status"] == "ACTIVE"


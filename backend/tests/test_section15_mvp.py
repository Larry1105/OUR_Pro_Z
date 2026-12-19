from dataclasses import replace
from datetime import timedelta
from uuid import UUID, uuid4

import jwt
import pytest
from fastapi.testclient import TestClient
from sqlalchemy.orm import sessionmaker
from sqlalchemy.schema import CreateSchema, DropSchema

from app import auth, model_api
from app.db import Base, SCHEMA, engine, now, session
from app.main import app
from app.models import MatchProposal, PortfolioSummary, Team, TeamMember, User

SECRET = "section15 mvp test jwt key / do not reuse"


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
    schema_name = "dalrigi_s15_test_" + uuid4().hex[:16]
    isolated = engine.execution_options(schema_translate_map={SCHEMA: schema_name})
    with engine.begin() as conn:
        conn.execute(CreateSchema(schema_name))
    try:
        Base.metadata.create_all(isolated)
        factory = sessionmaker(isolated, expire_on_commit=False)
        u1, u2, u3 = uuid4(), uuid4(), uuid4()
        ts = now()
        with factory.begin() as db:
            for idx, (uid, name, code, role) in enumerate([
                (u1, "팀장유저", "s15u1", "서비스 기획"),
                (u2, "팀원유저", "s15u2", "백엔드 개발"),
                (u3, "지원유저", "s15u3", "UI·UX 디자인"),
            ], start=1):
                db.add(User(
                    user_id=uid,
                    email=f"u{idx}@test.example",
                    name=name,
                    normalized_name=name,
                    school="hanbit",
                    department="컴퓨터공학",
                    grade=3,
                    primary_role=role,
                    friend_code=code,
                ))
                db.flush()
                db.add(PortfolioSummary(user_id=uid, keywords=[], personal_score=50.0, peer_rating=4.2))

            prop = MatchProposal(
                proposal_id=uuid4(),
                status="CONFIRMED",
                proposed_at=ts,
                expires_at=ts + timedelta(hours=24),
                reason="test team",
            )
            db.add(prop)
            db.flush()
            team = Team(
                team_id=uuid4(),
                proposal_id=prop.proposal_id,
                keywords=["campus-map", "mobile-app"],
                confirmed_at=ts,
                capacity=3,
            )
            db.add(team)
            db.flush()
            db.add_all([
                TeamMember(team_id=team.team_id, user_id=u1, joined_at=ts),
                TeamMember(team_id=team.team_id, user_id=u2, joined_at=ts),
            ])
            team_id = team.team_id

        def isolated_session():
            with factory() as db:
                yield db

        monkeypatch.setattr(auth, "settings", replace(auth.settings, jwt_secret=SECRET, audience="authenticated"))
        app.dependency_overrides[session] = isolated_session
        with TestClient(app) as client:
            yield client, factory, (u1, u2, u3), team_id
    finally:
        app.dependency_overrides.pop(session, None)
        with engine.begin() as conn:
            conn.execute(DropSchema(schema_name, cascade=True))


def test_ai_consent_withdraw_and_reaccept(env):
    client, _, (u1, _, _), _ = env
    h1 = _token(u1)

    # Seed portfolio item + bio so both portfolio keywords and AI bio keywords exist
    assert client.post(
        "/v1/me/portfolio-items",
        headers=h1,
        json={"title": "지도 앱", "raw_text": "role: 기획\ncontribution: 설계\nkeywords: campus-map"},
    ).status_code == 201
    patched = client.patch(
        "/v1/me",
        headers=h1,
        json={"bio": "FastAPI 백엔드 개발과 모바일 앱 기획을 좋아합니다.\nkeywords: fastapi"},
    )
    assert patched.status_code == 200
    assert "campus-map" in patched.json()["keywords"]
    assert "fastapi" in patched.json()["keywords"]

    # Withdraw AI consent -> AI bio keywords drop out of matching keywords, bio/analyze returns 403
    withdrawn = client.patch(
        "/v1/me",
        headers=h1,
        json={"consent": {"policy_version": "ai-analysis-v1", "accepted": False}},
    )
    assert withdrawn.status_code == 200
    assert "campus-map" in withdrawn.json()["keywords"]
    assert "fastapi" not in withdrawn.json()["keywords"]

    blocked = client.post("/v1/me/bio/analyze", headers=h1)
    assert blocked.status_code == 403
    assert blocked.json()["detail"] == "ai_consent_required"

    # Re-accept AI consent -> AI keywords restored & re-analysis allowed
    reaccepted = client.patch(
        "/v1/me",
        headers=h1,
        json={"consent": {"policy_version": "ai-analysis-v1", "accepted": True}},
    )
    assert reaccepted.status_code == 200
    assert "fastapi" in reaccepted.json()["keywords"]
    assert client.post("/v1/me/bio/analyze", headers=h1).status_code == 200


def test_portfolio_links_crud_and_validation(env):
    client, _, (u1, _, _), _ = env
    h1 = _token(u1)

    bad = client.put("/v1/me/portfolio-links", headers=h1, json={"links": ["ftp://invalid.example"]})
    assert bad.status_code == 422

    saved = client.put(
        "/v1/me/portfolio-links",
        headers=h1,
        json={"links": ["https://github.com/proz", "https://notion.so/proz", "https://github.com/proz"]},
    )
    assert saved.status_code == 200
    assert saved.json()["links"] == ["https://github.com/proz", "https://notion.so/proz"]

    assert client.get("/v1/me/portfolio-links", headers=h1).json()["links"] == [
        "https://github.com/proz",
        "https://notion.so/proz",
    ]
    assert client.get("/v1/me", headers=h1).json()["portfolio_links"] == [
        "https://github.com/proz",
        "https://notion.so/proz",
    ]


def test_team_deliverables_upload_list_and_download(env):
    client, _, (u1, _, u3), team_id = env
    h1, h3 = _token(u1), _token(u3)

    res = client.post(
        f"/v1/teams/{team_id}/deliverables",
        headers=h1,
        data={"title": "최종 발표 자료", "description": "PDF 본문"},
        files={"file": ("final.pdf", b"%PDF-1.4 demo bytes", "application/pdf")},
    )
    assert res.status_code == 201
    body = res.json()
    assert body["title"] == "최종 발표 자료"
    assert body["file_name"] == "final.pdf"
    assert body["file_size"] == len(b"%PDF-1.4 demo bytes")

    listed = client.get(f"/v1/teams/{team_id}/deliverables", headers=h1)
    assert listed.status_code == 200
    assert len(listed.json()) == 1

    dl = client.get(f"/v1/teams/{team_id}/deliverables/{body['deliverable_id']}/file", headers=h1)
    assert dl.status_code == 200
    assert dl.content == b"%PDF-1.4 demo bytes"

    # Non-member cannot access
    assert client.get(f"/v1/teams/{team_id}/deliverables", headers=h3).status_code == 403


def test_team_invite_join_approval_and_recruitment(env):
    client, _, (u1, u2, u3), team_id = env
    h1, h2, h3 = _token(u1), _token(u2), _token(u3)

    # Start recruitment (19-R)
    rec = client.post(
        f"/v1/teams/{team_id}/recruitment",
        headers=h1,
        json={"method": "REMATCH", "roles": ["UI·UX 디자인"]},
    )
    assert rec.status_code == 201
    team_info = client.get(f"/v1/teams/{team_id}", headers=h1).json()
    assert team_info["rematch_status"] == "SEARCHING"
    assert team_info["vacant_roles"] == ["UI·UX 디자인"]

    # Invite u3 (19-K)
    inv = client.post(f"/v1/teams/{team_id}/invites", headers=h1, json={"user_id": str(u3)})
    assert inv.status_code == 201
    invite_id = inv.json()["invite_id"]

    my_invites = client.get("/v1/me/team-invites", headers=h3).json()
    assert len(my_invites) == 1
    assert my_invites[0]["inviter_name"] == "팀장유저"

    # u3 accepts invite -> creates join request with u1 pre-accepted, u2 pending
    accepted = client.post(f"/v1/team-invites/{invite_id}/responses", headers=h3, json={"status": "ACCEPTED"})
    assert accepted.status_code == 200
    req_id = accepted.json()["join_request_id"]
    assert req_id is not None

    reqs = client.get(f"/v1/teams/{team_id}/join-requests", headers=h2).json()
    assert len(reqs) == 1
    assert reqs[0]["status"] == "PENDING"
    assert reqs[0]["applicant"]["name"] == "지원유저"
    statuses = {a["user_id"]: a["status"] for a in reqs[0]["approvals"]}
    assert statuses[str(u1)] == "ACCEPTED"
    assert statuses[str(u2)] == "PENDING"

    # u2 approves -> unanimous! u3 joins team, rematch_status resets to NONE (3/3 full)
    final_req = client.post(
        f"/v1/teams/{team_id}/join-requests/{req_id}/responses",
        headers=h2,
        json={"status": "ACCEPTED"},
    )
    assert final_req.status_code == 200
    assert final_req.json()["status"] == "APPROVED"

    updated_team = client.get(f"/v1/teams/{team_id}", headers=h3).json()
    assert len(updated_team["members"]) == 3
    assert updated_team["rematch_status"] == "NONE"

    # Team is now at capacity (3/3) -> leave returns 409 TEAM_FULL
    leave_blocked = client.post(f"/v1/teams/{team_id}/leave", headers=h3)
    assert leave_blocked.status_code == 409
    assert leave_blocked.json()["detail"] == "TEAM_FULL"


def test_team_leave_complete_evaluations_and_disband(env):
    client, factory, (u1, u2, _), team_id = env
    h1, h2 = _token(u1), _token(u2)

    # Rating on ACTIVE team is blocked until completed
    active_rating = client.post(
        f"/v1/teams/{team_id}/ratings",
        headers=h1,
        json={"ratee_user_id": str(u2), "score": 1, "comment": "아직 진행 중"},
    )
    assert active_rating.status_code == 409
    assert active_rating.json()["detail"] == "team_not_completed"

    # Team has 2/3 members -> 2-member team requires all 2 members to vote COMPLETE.
    first_vote = client.post(f"/v1/teams/{team_id}/complete", headers=h1)
    assert first_vote.status_code == 200
    assert first_vote.json()["status"] == "ACTIVE"
    assert first_vote.json()["complete_vote_count"] == 1
    assert first_vote.json()["required_vote_count"] == 2
    assert first_vote.json()["my_votes"] == ["COMPLETE"]

    # Toggling the same button withdraws the vote and posts a cancel chat message.
    cancelled_vote = client.post(f"/v1/teams/{team_id}/complete", headers=h1)
    assert cancelled_vote.status_code == 200
    assert cancelled_vote.json()["status"] == "ACTIVE"
    assert cancelled_vote.json()["complete_vote_count"] == 0
    assert cancelled_vote.json()["my_votes"] == []

    # Re-vote by u1, then u2 completes the 2-member team.
    assert client.post(f"/v1/teams/{team_id}/complete", headers=h1).json()["status"] == "ACTIVE"
    completed = client.post(f"/v1/teams/{team_id}/complete", headers=h2)
    assert completed.status_code == 200
    assert completed.json()["status"] == "COMPLETED"
    assert completed.json()["evaluation_deadline"] is not None

    # Verify automatic chat logs were posted by the voting users.
    msgs = client.get(f"/v1/teams/{team_id}/messages", headers=h1).json()
    assert len(msgs) == 4
    assert msgs[0]["sender_user_id"] == str(u1)
    assert "[팀 종료 요청]" in msgs[0]["content"] and "(1/2명 동의)" in msgs[0]["content"]
    assert msgs[1]["sender_user_id"] == str(u1)
    assert "[팀 종료 요청 취소]" in msgs[1]["content"] and "(0/2명 동의)" in msgs[1]["content"]
    assert msgs[3]["sender_user_id"] == str(u2)
    assert "팀이 종료되었습니다" in msgs[3]["content"]

    # Evaluation status before rating
    ev1 = client.get(f"/v1/teams/{team_id}/evaluations/status", headers=h1).json()
    assert ev1["days_remaining"] == 2
    assert ev1["is_closed"] is False
    assert all(not m["submitted"] for m in ev1["members"])

    before_u2 = client.get("/v1/me", headers=h2).json()

    # u1 submits rating for u2 -> u1 shows submitted=True, but u2's score & peer_rating stay blind
    assert client.post(
        f"/v1/teams/{team_id}/ratings",
        headers=h1,
        json={"ratee_user_id": str(u2), "score": 1, "comment": "연락이 잘 안 됐어요"},
    ).status_code == 201
    ev2 = client.get(f"/v1/teams/{team_id}/evaluations/status", headers=h1).json()
    by_id = {m["user_id"]: m["submitted"] for m in ev2["members"]}
    assert by_id[str(u1)] is True
    assert by_id[str(u2)] is False
    assert ev2["is_closed"] is False

    blind_u2 = client.get("/v1/me", headers=h2).json()
    assert blind_u2["personal_score"] == before_u2["personal_score"]
    assert blind_u2["peer_rating"] == before_u2["peer_rating"]
    assert blind_u2["score_breakdown"]["peer_delta"] == 0.0

    # Move deadline into the past -> closed, late rating blocked, and /v1/me settles with n=1 conservative penalty (-1.0)
    with factory.begin() as db:
        team = db.get(Team, team_id)
        team.evaluation_deadline = now() - timedelta(minutes=5)
    ev3 = client.get(f"/v1/teams/{team_id}/evaluations/status", headers=h2).json()
    assert ev3["is_closed"] is True
    assert ev3["days_remaining"] == 0
    late_rating = client.post(
        f"/v1/teams/{team_id}/ratings",
        headers=h2,
        json={"ratee_user_id": str(u1), "score": 4},
    )
    assert late_rating.status_code == 409
    assert late_rating.json()["detail"] == "evaluation_deadline_passed"

    settled_u2 = client.get("/v1/me", headers=h2).json()
    assert settled_u2["peer_rating"] == 1.0
    assert settled_u2["score_breakdown"]["peer_delta"] == -1.0
    assert settled_u2["personal_score"] == 49.0

    # Create a second active team (2/3 capacity) to test leave + disband
    ts = now()
    with factory.begin() as db:
        p2 = MatchProposal(
            proposal_id=uuid4(), status="CONFIRMED", proposed_at=ts,
            expires_at=ts + timedelta(hours=24), reason="second team",
        )
        db.add(p2)
        db.flush()
        t2 = Team(team_id=uuid4(), proposal_id=p2.proposal_id, keywords=["web"], confirmed_at=ts, capacity=3)
        db.add(t2)
        db.flush()
        db.add_all([
            TeamMember(team_id=t2.team_id, user_id=u1, joined_at=ts),
            TeamMember(team_id=t2.team_id, user_id=u2, joined_at=ts),
        ])
        t2_id = t2.team_id

    left = client.post(f"/v1/teams/{t2_id}/leave", headers=h2)
    assert left.status_code == 200
    assert left.json()["team_id"] == str(t2_id)

    disbanded = client.post(f"/v1/teams/{t2_id}/disband", headers=h1, json={"reason": "일정 취소"})
    assert disbanded.status_code == 200
    assert disbanded.json()["status"] == "DISBANDED"
    notifs = client.get("/v1/notifications", headers=h1).json()
    assert any(n["kind"] == "TEAM_DISBANDED" and n["team_id"] == str(t2_id) for n in notifs)


def test_blind_ratings_settle_immediately_when_all_members_finish(env):
    from app.scoring import settle_expired_team_evaluations

    client, factory, (u1, u2, u3), team_id = env
    h1, h2, h3 = _token(u1), _token(u2), _token(u3)

    # Add u3 so the team has 3 members (each member must rate 2 teammates; 6 ratings total)
    with factory.begin() as db:
        db.add(TeamMember(team_id=team_id, user_id=u3, joined_at=now()))
        for uid in (u1, u2, u3):
            summary = db.get(PortfolioSummary, uid)
            summary.peer_rating = None
            summary.personal_score = 50.0

    assert client.post(f"/v1/teams/{team_id}/complete", headers=h1).json()["status"] == "ACTIVE"
    assert client.post(f"/v1/teams/{team_id}/complete", headers=h2).json()["status"] == "COMPLETED"

    # u1 rates only u2 -> u1 is not finished yet (submitted=False) and scores stay blind
    assert client.post(
        f"/v1/teams/{team_id}/ratings", headers=h1, json={"ratee_user_id": str(u2), "score": 1}
    ).status_code == 201
    ev_partial = client.get(f"/v1/teams/{team_id}/evaluations/status", headers=h1).json()
    assert {m["user_id"]: m["submitted"] for m in ev_partial["members"]}[str(u1)] is False
    assert ev_partial["is_closed"] is False

    # Submit 4 more ratings (5/6 total) -> still blind for everyone
    for hdr, ratee, score in (
        (h1, u3, 5),
        (h2, u1, 4),
        (h2, u3, 5),
        (h3, u1, 5),
    ):
        assert client.post(
            f"/v1/teams/{team_id}/ratings", headers=hdr, json={"ratee_user_id": str(ratee), "score": score}
        ).status_code == 201

    ev_five = client.get(f"/v1/teams/{team_id}/evaluations/status", headers=h1).json()
    submitted_map = {m["user_id"]: m["submitted"] for m in ev_five["members"]}
    assert submitted_map == {str(u1): True, str(u2): True, str(u3): False}
    assert ev_five["is_closed"] is False
    assert client.get("/v1/me", headers=h2).json()["peer_rating"] is None
    assert client.get("/v1/me", headers=h3).json()["personal_score"] == 50.0

    # Final 6th rating (u3 rates u2 with 1) -> settles immediately before deadline!
    # u2 received [1, 1] (n=2 -> conservative -2.0 instead of -4.0), u3 received [5, 5] (+3.0), u1 received [4, 5] (+3.0)
    assert client.post(
        f"/v1/teams/{team_id}/ratings", headers=h3, json={"ratee_user_id": str(u2), "score": 1}
    ).status_code == 201

    ev_done = client.get(f"/v1/teams/{team_id}/evaluations/status", headers=h1).json()
    assert ev_done["is_closed"] is True
    assert ev_done["days_remaining"] == 0
    assert all(m["submitted"] for m in ev_done["members"])

    me_u1 = client.get("/v1/me", headers=h1).json()
    me_u2 = client.get("/v1/me", headers=h2).json()
    me_u3 = client.get("/v1/me", headers=h3).json()
    assert me_u1["peer_rating"] == 4.5
    assert me_u1["personal_score"] == 53.0
    assert me_u2["peer_rating"] == 1.0
    assert me_u2["score_breakdown"]["peer_delta"] == -2.0
    assert me_u2["personal_score"] == 48.0
    assert me_u3["peer_rating"] == 5.0
    assert me_u3["personal_score"] == 53.0

    # Also verify worker helper settles an expired completed team in the background
    ts = now()
    with factory.begin() as db:
        p3 = MatchProposal(
            proposal_id=uuid4(), status="CONFIRMED", proposed_at=ts,
            expires_at=ts + timedelta(hours=24), reason="expired eval team",
        )
        db.add(p3)
        db.flush()
        t3 = Team(
            team_id=uuid4(), proposal_id=p3.proposal_id, keywords=["ai"],
            confirmed_at=ts, status="COMPLETED", completed_at=ts,
            evaluation_deadline=ts + timedelta(hours=48), capacity=2,
        )
        db.add(t3)
        db.flush()
        db.add_all([
            TeamMember(team_id=t3.team_id, user_id=u1, joined_at=ts),
            TeamMember(team_id=t3.team_id, user_id=u2, joined_at=ts),
        ])
        t3_id = t3.team_id

    assert client.post(
        f"/v1/teams/{t3_id}/ratings", headers=h1, json={"ratee_user_id": str(u2), "score": 2}
    ).status_code == 201

    with factory.begin() as db:
        t3_row = db.get(Team, t3_id)
        t3_row.evaluation_deadline = now() - timedelta(minutes=1)

    with factory.begin() as db:
        assert settle_expired_team_evaluations(db) == 1
        summary_u2 = db.get(PortfolioSummary, u2)
        # Previous team: [1, 1] (-2.0), this team: [2] (n=1 -> -0.5) => total peer_delta -2.5 => 47.5
        assert summary_u2.personal_score == 47.5
        assert summary_u2.peer_rating == 1.33


def test_team_action_vote_thresholds_disband_toggle_and_leave_cleanup(env):
    from app.proposals import required_team_action_votes

    assert [required_team_action_votes(n) for n in (1, 2, 3, 4, 5, 6)] == [1, 2, 2, 2, 3, 3]

    client, factory, (u1, u2, u3), team_id = env
    h1, h2, h3 = _token(u1), _token(u2), _token(u3)

    # 3-member team (capacity=4 so leave is allowed): requires 2 votes for COMPLETE or DISBAND independently
    with factory.begin() as db:
        team = db.get(Team, team_id)
        team.capacity = 4
        db.add(TeamMember(team_id=team_id, user_id=u3, joined_at=now()))

    r1 = client.post(f"/v1/teams/{team_id}/complete", headers=h1).json()
    assert r1["status"] == "ACTIVE"
    assert r1["complete_vote_count"] == 1
    assert r1["disband_vote_count"] == 0
    assert r1["required_vote_count"] == 2

    # Separate DISBAND vote does not combine with COMPLETE vote
    r2 = client.post(f"/v1/teams/{team_id}/disband", headers=h2).json()
    assert r2["status"] == "ACTIVE"
    assert r2["complete_vote_count"] == 1
    assert r2["disband_vote_count"] == 1
    assert r2["my_votes"] == ["DISBAND"]

    # Toggling DISBAND off cancels the vote and posts a cancel message
    r3 = client.post(f"/v1/teams/{team_id}/disband", headers=h2).json()
    assert r3["status"] == "ACTIVE"
    assert r3["disband_vote_count"] == 0
    assert r3["my_votes"] == []

    # u1 leaves -> u1's COMPLETE vote is cleaned up
    assert client.post(f"/v1/teams/{team_id}/leave", headers=h1).status_code == 200
    after_leave = client.get(f"/v1/teams/{team_id}", headers=h2).json()
    assert after_leave["complete_vote_count"] == 0
    assert after_leave["required_vote_count"] == 2  # 2 remaining members -> requires 2

    # Both remaining members (u2, u3) vote DISBAND -> DISBANDED
    assert client.post(f"/v1/teams/{team_id}/disband", headers=h2).json()["status"] == "ACTIVE"
    disbanded = client.post(f"/v1/teams/{team_id}/disband", headers=h3).json()
    assert disbanded["status"] == "DISBANDED"
    msgs = client.get(f"/v1/teams/{team_id}/messages", headers=h2).json()
    assert any("[팀 해산 요청 취소]" in m["content"] and m["sender_user_id"] == str(u2) for m in msgs)
    assert "팀이 해산되었습니다" in msgs[-1]["content"]
    assert msgs[-1]["sender_user_id"] == str(u3)

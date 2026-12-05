"""Drive the public HTTP flow using real email logins and the running worker."""
import argparse
import json
from contextlib import ExitStack, contextmanager
from pathlib import Path
from time import monotonic, sleep

import httpx

from app.config import settings
from app.policy import DEMO_KEYWORD
from app.seed import DEMO_PASSWORD, STUDENTS


def check(step, actual, expected):
    if actual != expected:
        raise RuntimeError(f"{step} | 기대값={expected!r}, 실제값={actual!r}")


def call(client, method, path, status=200, **kwargs):
    response = client.request(method, f"/v1{path}", **kwargs)
    check(f"{method} {path} {response.text[:250] if response.status_code >= 400 else ''}", response.status_code, status)
    return response.json()


def login(client, email):
    payload = call(client, "POST", "/auth/token", json={"email": email, "password": DEMO_PASSWORD})
    client.headers["Authorization"] = f"Bearer {payload['access_token']}"
    me = call(client, "GET", "/me")
    check(f"{email} 학교 인증", me["school_verification_status"], "APPROVED")
    return me


def teams_for(client, proposal_id):
    return [team for team in call(client, "GET", "/teams") if team["proposal_id"] == proposal_id]


@contextmanager
def temporary_portfolio(client, raw_text, source="파일"):
    item = call(client, "POST", "/me/portfolio-items", 201, json={
        "title": "포트폴리오 파일 테스트",
        "raw_text": raw_text,
    })
    try:
        normalized = item["normalized_text"]
        if not normalized or not any(normalized[field] for field in ("role", "contribution", "result")):
            raise RuntimeError(f"{source} 포트폴리오를 정제하지 못했습니다. 모델 설정과 경험 내용을 확인하세요.")
        print(f"{source} 포트폴리오 정제 완료 (키워드 {len(normalized['keywords'])}개)")
        yield {field: normalized[field] for field in ("role", "contribution", "result")}
    finally:
        response = client.delete(f"/v1/me/portfolio-items/{item['item_id']}")
        check("임시 포트폴리오 삭제", response.status_code, 204)


def run_demo(clients, portfolio_text=None):
    students = [login(client, data[0]) for client, data in zip(clients, STUDENTS, strict=True)]
    with ExitStack() as stack:
        project = None
        if portfolio_text is not None:
            project = stack.enter_context(temporary_portfolio(clients[0], portfolio_text))
        run_team_demo(clients, students, project)


def run_team_demo(clients, students, expected_project):
    client_a, client_b, client_c, client_d = clients
    ids = [student["user_id"] for student in students]
    call(client_a, "GET", "/admin/school-verifications", 403)
    friend = call(client_a, "GET", f"/users/by-friend-code/{students[1]['friend_code']}")
    check("친구 코드 검색", friend["user_id"], ids[1])
    friendship = call(client_a, "POST", "/friendships", json={"user_id": ids[1]})
    if friendship["status"] == "PENDING":
        recipient = client_b if friendship["requester_user_id"] == ids[0] else client_a
        sender = friendship["requester_user_id"]
        friendship = call(recipient, "PUT", f"/friendships/{sender}/response", json={"status": "ACCEPTED"})
    check("친구 관계", friendship["status"], "ACCEPTED")

    leaders = [client_a, client_c, client_d]
    criteria = {
        "region_filter": "SAME_REGION", "grade_filter": [2, 3], "keywords": [DEMO_KEYWORD],
        "min_team_size": 4, "max_team_size": 4,
    }
    requests = [call(client, "POST", "/match-requests", 201, json=criteria) for client in leaders]
    paths = [f"/match-requests/{request['request_id']}" for request in requests]
    call(client_a, "POST", paths[0] + "/invites", 201, json={"user_id": ids[1]})
    check("초대 직후 인원", len(call(client_a, "GET", paths[0])["member_ids"]), 1)
    call(client_b, "PUT", paths[0] + "/invites/response", json={"status": "ACCEPTED"})
    check("초대 수락 후 파티", set(call(client_a, "GET", paths[0])["member_ids"]), set(ids[:2]))
    for client, path in zip(leaders, paths, strict=True):
        queued = call(client, "POST", path + "/submit", 202)
        check(f"{path} 대기열 등록", queued["status"], "QUEUED")
    print("신청 3건 제출 (친구 파티 1개, 솔로 2개)")

    proposal_ids = []
    deadline = monotonic() + 45
    while monotonic() < deadline:
        statuses = [call(client, "GET", path) for client, path in zip(leaders, paths, strict=True)]
        proposal_ids = [request["proposal_id"] for request in statuses]
        if all(proposal_ids):
            break
        sleep(0.5)
    check("45초 안에 모든 신청에 제안 생성", len(proposal_ids) == 3 and all(proposal_ids), True)
    check("공통 제안", len(set(proposal_ids)), 1)
    proposal_id = proposal_ids[0]
    proposal_path = f"/match-proposals/{proposal_id}"
    proposal = call(client_a, "GET", proposal_path)
    check("제안 파티 인원", sorted(len(party["members"]) for party in proposal["parties"]), [1, 1, 2])
    if expected_project is not None:
        included = any(
            expected_project in member["projects"]
            for party in proposal["parties"] for member in party["members"]
        )
        if not included:
            call(client_a, "PUT", proposal_path + "/response", json={"status": "REJECTED"})
        check("제안에 파일의 정제 경험 포함", included, True)
        print(f"제안에 파일의 정제 경험 포함. 매칭 결과 {proposal['reason']}")
    call(client_b, "PUT", proposal_path + "/response", 403, json={"status": "ACCEPTED"})

    for number, client in enumerate(leaders, 1):
        response = call(client, "PUT", proposal_path + "/response", json={"status": "ACCEPTED"})
        check(f"수락 {number}건 후 제안", response["status"], "CONFIRMED" if number == 3 else "PENDING")
        check(f"수락 {number}건 후 팀 수", len(teams_for(client_a, proposal_id)), int(number == 3))
        print(f"수락 {number}건 → 해당 제안의 팀 {int(number == 3)}개")

    team_id = response["team_id"]
    for client in clients:
        check("내 팀 목록", [team["team_id"] for team in teams_for(client, proposal_id)], [team_id])
        team = call(client, "GET", f"/teams/{team_id}")
        check("확정 팀원", {member["user_id"] for member in team["members"]}, set(ids))
        check("팀원 수", len(team["members"]), 4)
        inbox = [item for item in call(client, "GET", "/notifications") if item["proposal_id"] == proposal_id]
        check("확정 알림", [(item["kind"], item["team_id"]) for item in inbox if item["kind"] == "TEAM_CONFIRMED"],
              [("TEAM_CONFIRMED", team_id)])
        check("제안 알림", sum(item["kind"] == "PROPOSAL_CREATED" for item in inbox), 1)
    print(json.dumps(
        {"proposal_id": proposal_id, "team_id": team_id, "applications": 3, "acceptances": 3, "teams": 1, "members": 4},
        ensure_ascii=False,
    ))


def read_portfolio_file(path: Path) -> str:
    try:
        text = path.read_text(encoding="utf-8-sig").strip()
    except (OSError, UnicodeError):
        raise ValueError(f"{path.name} 파일을 읽을 수 없습니다. 경로와 UTF-8 인코딩을 확인하세요.") from None
    if not 1 <= len(text) <= 8000:
        raise ValueError(f"{path.name} 파일에 경험을 1~8,000자로 입력하세요.")
    return text


def main():
    parser = argparse.ArgumentParser(description="로컬 4인 팀 매칭 시연")
    parser.add_argument("--portfolio-file", type=Path, help="첫 번째 시연 계정에 등록할 UTF-8 줄글 파일")
    args = parser.parse_args()
    portfolio_text = None
    if args.portfolio_file is not None:
        try:
            portfolio_text = read_portfolio_file(args.portfolio_file)
        except ValueError as exc:
            parser.error(str(exc))

    try:
        with ExitStack() as stack:
            timeout = settings.portfolio_model.timeout + 10 if portfolio_text and settings.portfolio_model else 10
            clients = [
                stack.enter_context(httpx.Client(base_url=settings.demo_url, timeout=timeout))
                for _ in STUDENTS
            ]
            run_demo(clients, portfolio_text)
    except (RuntimeError, httpx.HTTPError) as exc:
        raise SystemExit(f"시연 실패 | {exc}") from exc


if __name__ == "__main__":
    main()

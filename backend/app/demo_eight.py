"""Run two four-person teams from eight local portfolio files."""
import argparse
import json
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from contextlib import ExitStack
from datetime import datetime, timedelta, timezone
from hashlib import sha256
from html import escape
from pathlib import Path
from time import monotonic, sleep
from uuid import uuid4

import httpx

from app.config import settings
from app.demo import call, check, login, read_portfolio_file, teams_for, temporary_portfolio
from app.policy import DEMO_KEYWORD
from app.seed import seed

STUDENTS = tuple(
    (f"portfolio{number:02}@dalrigi.example", f"포트폴리오 참가자 {number:02}",
     "hanbit" if number <= 4 else "saebom", None, 2, f"portfolio{number:02}", None)
    for number in range(1, 9)
)
FILENAMES = tuple(f"{number:02}.txt" for number in range(1, 9))
REPORT_NAME = "matching_results.md"
SNAPSHOT_PREFIX = "<!-- dalrigi-run "


def wait_for_proposals(requests, timeout):
    deadline = monotonic() + timeout
    while monotonic() < deadline:
        groups = defaultdict(list)
        for user_id, (client, path) in requests.items():
            request = call(client, "GET", path)
            if request["status"] in {"FAILED", "CANCELLED", "EXPIRED", "REJECTED"}:
                raise RuntimeError(f"신청 {request['status']} ({request['failure_reason'] or path})")
            if request["proposal_id"]:
                groups[request["proposal_id"]].append(user_id)
        if sum(len(group) for group in groups.values()) == len(requests):
            return groups
        sleep(0.5)
    raise RuntimeError("8건의 매칭 제안을 기다리다 제한 시간을 넘겼습니다. 워커 로그를 확인하세요.")


def release_open_requests(requests):
    for client, path in requests.values():
        try:
            request = call(client, "GET", path)
            if request["status"] in {"DRAFT", "QUEUED"}:
                client.post(f"/v1{path}/cancel")
            elif request["status"] == "PROPOSED":
                client.put(f"/v1/match-proposals/{request['proposal_id']}/response", json={"status": "REJECTED"})
        except (httpx.HTTPError, RuntimeError):
            print(f"자동으로 정리하지 못한 신청 {path}")


def match_eight(clients, profiles, projects):
    # The unique keyword keeps this run separate from the ordinary demo and other queued requests.
    criteria = {
        "region_filter": "SAME_REGION", "grade_filter": [2],
        "keywords": [f"{DEMO_KEYWORD}-demo-{uuid4().hex[:8]}"],
        "min_team_size": 4, "max_team_size": 4,
    }
    requests = {}
    try:
        for user_id, client in clients.items():
            request = call(client, "POST", "/match-requests", 201, json=criteria)
            requests[user_id] = (client, f"/match-requests/{request['request_id']}")

        with ThreadPoolExecutor(max_workers=8) as pool:
            submissions = [
                pool.submit(call, client, "POST", f"{path}/submit", 202)
                for client, path in requests.values()
            ]
            for future in submissions:
                future.result()
        print("파일 8개를 사용한 솔로 신청 8건 제출")

        timeout = max(60, settings.matching_model.timeout * 3 + 10) if settings.matching_model else 60
        groups = wait_for_proposals(requests, timeout)
        check("제안별 인원", sorted(map(len, groups.values())), [4, 4])

        teams = []
        for proposal_id, members in groups.items():
            path = f"/match-proposals/{proposal_id}"
            proposal = call(clients[members[0]], "GET", path)
            check("솔로 파티 4개", [len(party["members"]) for party in proposal["parties"]], [1, 1, 1, 1])
            public_projects = {
                member["name"]: member["projects"]
                for party in proposal["parties"] for member in party["members"]
            }
            for user_id in members:
                name, filename = profiles[user_id]
                check(f"{filename}의 정제 경험 반영", projects[user_id] in public_projects.get(name, []), True)

            for number, user_id in enumerate(members, 1):
                vote = call(clients[user_id], "PUT", f"{path}/response", json={"status": "ACCEPTED"})
                check(f"수락 {number}건 후 제안", vote["status"], "CONFIRMED" if number == 4 else "PENDING")
            team_id = vote["team_id"]
            for user_id in members:
                client = clients[user_id]
                check("계정별 확정 팀", [team["team_id"] for team in teams_for(client, proposal_id)], [team_id])
                team = call(client, "GET", f"/teams/{team_id}")
                check("팀원 ID", {member["user_id"] for member in team["members"]}, set(members))
                notices = call(client, "GET", "/notifications")
                check("팀 확정 알림", [
                    notice["team_id"] for notice in notices
                    if notice["proposal_id"] == proposal_id and notice["kind"] == "TEAM_CONFIRMED"
                ], [team_id])
            teams.append({
                "team_id": team_id,
                "files": sorted(profiles[user_id][1] for user_id in members),
                "reason": proposal["reason"],
            })
        check("확정 팀 ID 수", len({team["team_id"] for team in teams}), 2)
        return {"participants": len(clients), "teams": teams}
    except (RuntimeError, httpx.HTTPError):
        release_open_requests(requests)
        raise


def write_matching_report(path, texts, result):
    snapshot = {
        "inputs": {
            filename: sha256(text.encode("utf-8")).hexdigest()
            for filename, text in zip(FILENAMES, texts, strict=True)
        },
        "teams": sorted(sorted(team["files"]) for team in result["teams"]),
    }
    existing = path.read_text(encoding="utf-8-sig") if path.exists() else ""
    previous = None
    for line in reversed(existing.splitlines()):
        if not line.startswith(SNAPSHOT_PREFIX) or not line.endswith(" -->"):
            continue
        try:
            saved = json.loads(line[len(SNAPSHOT_PREFIX):-4])
        except json.JSONDecodeError:
            continue
        if isinstance(saved, dict) and isinstance(saved.get("inputs"), dict) and isinstance(saved.get("teams"), list):
            previous = saved
            break
    now = datetime.now(timezone(timedelta(hours=9)))
    lines = [f"## {now.isoformat(sep=' ', timespec='seconds')} 실행", ""]
    if previous is not None:
        changed = [
            name for name, digest in snapshot["inputs"].items()
            if digest != previous["inputs"].get(name)
        ]
        lines.append("직전 실행 대비 바뀐 입력 파일 " + (", ".join(changed) if changed else "없음"))
        lines.extend(["", "팀 조합 " + ("동일" if snapshot["teams"] == previous["teams"] else "변경"), ""])
    lines.extend(["| 팀 | 포트폴리오 파일 | 매칭 근거 | 팀 ID |", "| --- | --- | --- | --- |"])
    for number, team in enumerate(result["teams"], 1):
        reason = escape(team["reason"]).replace("|", "\\|")
        lines.append(f"| {number} | {', '.join(team['files'])} | {reason} | `{team['team_id']}` |")
    lines.extend(["", SNAPSHOT_PREFIX + json.dumps(snapshot, sort_keys=True) + " -->", ""])
    prefix = "\n\n" if existing.strip() else "# 8인 매칭 결과\n\n"
    with path.open("a", encoding="utf-8", newline="\n") as report:
        report.write(prefix + "\n".join(lines))


def main():
    parser = argparse.ArgumentParser(description="8개 포트폴리오 파일로 두 팀 매칭 시연")
    parser.add_argument("directory", type=Path, help="01.txt부터 08.txt까지 저장된 폴더")
    args = parser.parse_args()
    try:
        texts = [read_portfolio_file(args.directory / filename) for filename in FILENAMES]
    except ValueError as exc:
        parser.error(str(exc))

    try:
        with ExitStack() as stack:
            timeout = settings.portfolio_model.timeout + 10 if settings.portfolio_model else 10
            seed(STUDENTS)
            clients, profiles, projects = {}, {}, {}
            for student, filename, text in zip(STUDENTS, FILENAMES, texts, strict=True):
                client = stack.enter_context(httpx.Client(base_url=settings.demo_url, timeout=timeout))
                profile = login(client, student[0])
                user_id = profile["user_id"]
                clients[user_id] = client
                profiles[user_id] = (profile["name"], filename)
                projects[user_id] = stack.enter_context(temporary_portfolio(client, text, source=filename))
            result = match_eight(clients, profiles, projects)
    except (RuntimeError, httpx.HTTPError) as exc:
        raise SystemExit(f"8인 시연 실패 | {exc}") from exc

    output = json.dumps(result, ensure_ascii=False)
    try:
        write_matching_report(args.directory / REPORT_NAME, texts, result)
    except (OSError, UnicodeError) as exc:
        print(output)
        raise SystemExit(f"팀은 확정됐으나 {REPORT_NAME}에 저장하지 못했습니다 | {exc}") from exc
    print(f"매칭 결과 저장 완료 ({REPORT_NAME})")
    print(output)


if __name__ == "__main__":
    main()

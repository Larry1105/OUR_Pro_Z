"""Create fictional local Auth accounts and their initial application data."""
from uuid import UUID

import httpx
from app import local_model
from app.auth import normalize_nickname, provision_user
from app.config import settings
from app.db import SessionLocal, now
from app.models import PortfolioItem, PortfolioSummary, SchoolVerification, User
from app.policy import DEMO_KEYWORD

DEMO_PASSWORD = "Dalrigi-local!2026"
STUDENTS = (
    ("student1@dalrigi.example", "가람", "hanbit", "컴퓨터공학", 2, "dalrigi01", "API 개발"),
    ("student2@dalrigi.example", "나래", "hanbit", "디자인", 3, "dalrigi02", "검색 화면 설계"),
    ("student3@dalrigi.example", "다온", "saebom", "데이터과학", 2, "dalrigi03", "장소 데이터 정리"),
    ("student4@dalrigi.example", "라온", "saebom", "정보시스템", 3, "dalrigi04", "지도 데이터 연동"),
)
REVIEWER_EMAIL = "reviewer@dalrigi.example"


def auth_accounts(emails):
    if not settings.admin_key:
        raise RuntimeError("SUPABASE_ADMIN_KEY is missing. Run scripts/configure-local.ps1.")
    headers = {"apikey": settings.admin_key}
    if settings.admin_key.startswith("eyJ"):
        headers["Authorization"] = f"Bearer {settings.admin_key}"

    with httpx.Client(base_url=f"{settings.supabase_url}/auth/v1/", headers=headers, timeout=10) as client:
        known = {}
        page = 1
        while True:
            response = client.get("admin/users", params={"page": page, "per_page": 100})
            response.raise_for_status()
            rows = response.json()["users"]
            known.update({row["email"]: UUID(row["id"]) for row in rows if row.get("email") in emails})
            if len(rows) < 100 or len(known) == len(emails):
                break
            page += 1
        for email in emails:
            if email in known:
                continue
            response = client.post(
                "admin/users",
                json={
                    "email": email,
                    "password": DEMO_PASSWORD,
                    "email_confirm": True,
                    "app_metadata": {"dalrigi_provision_mode": "admin_seed"},
                },
            )
            response.raise_for_status()
            known[email] = UUID(response.json()["id"])
    return known


def seed(students=STUDENTS):
    accounts = auth_accounts([REVIEWER_EMAIL, *(student[0] for student in students)])
    reviewer_id = accounts[REVIEWER_EMAIL]
    with SessionLocal.begin() as db:
        if db.get(User, reviewer_id) is None:
            reviewer = provision_user(db, reviewer_id, REVIEWER_EMAIL)
            reviewer.name, reviewer.normalized_name = normalize_nickname("로컬 검수자")
            reviewer.is_reviewer = True
    for email, name, school, department, grade, code, contribution in students:
        user_id = accounts[email]
        with SessionLocal.begin() as db:
            user = db.get(User, user_id)
            if user is None:
                user = provision_user(db, user_id, email)
                display_name, norm_name = normalize_nickname(name)
                user.name, user.normalized_name = display_name, norm_name
                user.school, user.department, user.grade = school, department, grade
                user.friend_code = code
                db.add(SchoolVerification(
                    user_id=user_id, school=school, evidence=b"Fictional school verification for local demo",
                    status="APPROVED", reviewed_at=now(), reviewer_id=reviewer_id,
                ))
                if contribution is None:
                    continue
                raw = (
                    f"role: {department}\ncontribution: {contribution}\n"
                    f"result: 캠퍼스 지도 시제품 배포\nkeywords: {DEMO_KEYWORD}"
                )
                normalized = local_model.normalize(raw)
                db.add(PortfolioItem(
                    user_id=user_id, title="캠퍼스 지도", raw_text=raw, normalized_text=normalized,
                ))
                summary = db.get(PortfolioSummary, user_id)
                summary.keywords = normalized["keywords"]
    print(f"Local demo accounts ready ({len(students)} students and 1 reviewer).")


if __name__ == "__main__":
    seed()

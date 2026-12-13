from pathlib import Path

from fastapi import FastAPI, HTTPException
from fastapi.exceptions import RequestValidationError
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from app import accounts, admin, friends, messages, portfolio, proposals, ratings, reports, requests, teams_ext
from app.db import DB
from app import sanctions

app = FastAPI(
    title="달리기 백엔드 MVP",
    version="0.2.0",
    description="이메일 로그인, 학교 인증, 포트폴리오·자격증·점수, 친구 파티와 솔로 매칭, 제안 연락·팀 채팅, 팀원 신고 및 운영 조회",
)
for module in (accounts, portfolio, friends, requests, proposals, teams_ext, ratings, messages, reports, admin):
    app.include_router(module.router)
app.include_router(sanctions.router)

DEMO_DIR = Path(__file__).parent / "web"
app.mount("/demo-assets", StaticFiles(directory=DEMO_DIR), name="demo-assets")


@app.get("/", include_in_schema=False)
@app.get("/demo", include_in_schema=False)
def demo_page():
    return FileResponse(DEMO_DIR / "index.html")


@app.get("/admin", include_in_schema=False)
def admin_page():
    return FileResponse(DEMO_DIR / "admin.html")


@app.exception_handler(RequestValidationError)
def validation_error(_, exc):
    # Do not echo credentials, evidence or raw portfolio input in validation responses.
    return JSONResponse(
        status_code=422,
        content={"detail": [
            {"loc": list(error["loc"]), "msg": error["msg"], "type": error["type"]}
            for error in exc.errors()
        ]},
    )


@app.get("/health", tags=["Health"])
def health(db: DB):
    try:
        db.execute(text("SELECT 1 FROM dalrigi.users LIMIT 0"))
    except SQLAlchemyError as exc:
        raise HTTPException(503, "database_unavailable_or_unmigrated") from exc
    return {"status": "ok"}

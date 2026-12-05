from datetime import datetime
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, ConfigDict, Field, StringConstraints
from sqlalchemy import select

from app.auth import CurrentUser
from app.db import DB
from app.messages import require_team_member
from app.models import TeamMember, TeamReport

router = APIRouter(prefix="/v1/teams", tags=["Team reports"])
ReportKeyword = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=40)]


class ReportInput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    reported_user_id: UUID
    reason: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=120)]
    keywords: list[ReportKeyword] = Field(default_factory=list, max_length=10)
    description: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)]


class ReportView(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    report_id: UUID
    team_id: UUID
    reporter_user_id: UUID
    reported_user_id: UUID
    reason: str
    keywords: list[str]
    description: str
    status: str
    created_at: datetime


@router.post("/{team_id}/reports", status_code=201, response_model=ReportView)
def create_report(team_id: UUID, body: ReportInput, db: DB, user: CurrentUser):
    require_team_member(db, team_id, user.user_id)
    if body.reported_user_id == user.user_id:
        raise HTTPException(422, "cannot_report_self")
    if db.get(TeamMember, (team_id, body.reported_user_id)) is None:
        raise HTTPException(422, "reported_user_not_in_team")

    report = TeamReport(team_id=team_id, reporter_user_id=user.user_id, status="RECEIVED", **body.model_dump())
    db.add(report)
    db.commit()
    return report


@router.get("/{team_id}/reports", response_model=list[ReportView])
def my_reports(team_id: UUID, db: DB, user: CurrentUser):
    require_team_member(db, team_id, user.user_id)
    return db.scalars(
        select(TeamReport)
        .where(TeamReport.team_id == team_id, TeamReport.reporter_user_id == user.user_id)
        .order_by(TeamReport.created_at.desc(), TeamReport.report_id)
    ).all()

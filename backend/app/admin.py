from datetime import date, datetime, time, timezone
from uuid import UUID

from fastapi import APIRouter, HTTPException, Query
from pydantic import BaseModel, ConfigDict
from sqlalchemy import String, cast, func, or_, select
from sqlalchemy.orm import aliased

from app.auth import Reviewer
from app.db import DB
from app.models import PortfolioItem, PortfolioSummary, SchoolVerification, Team, TeamMember
from app.models import TeamReport, User, UserCertification
from app.reports import ReportView

router = APIRouter(prefix="/v1/admin", tags=["Operator"])


class AdminReportView(ReportView):
    reporter_name: str
    reported_name: str
    team_name: str


class AdminTeamMember(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    user_id: UUID
    name: str
    email: str
    school: str | None
    department: str | None
    primary_role: str | None


class AdminTeamView(BaseModel):
    team_id: UUID
    proposal_id: UUID
    name: str
    created_at: datetime
    members: list[AdminTeamMember]


class AdminUserSummary(AdminTeamMember):
    grade: int | None
    academic_status: str | None
    personal_score: float
    peer_rating: float | None
    portfolio_count: int
    certification_count: int
    report_count: int


class AdminPortfolioItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    item_id: UUID
    title: str
    raw_text: str
    normalized_text: dict | None
    source_file_ref: str | None
    updated_at: datetime


class AdminCertification(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    certification_id: UUID
    user_id: UUID
    name: str
    category: str
    difficulty_score: float
    acquired_at: str | None
    created_at: datetime


class AdminUserDetail(AdminUserSummary):
    bio: str | None
    friend_code: str
    is_reviewer: bool
    consents: dict
    school_verification_status: str | None
    keywords: list[str]
    portfolio_items: list[AdminPortfolioItem]
    certifications: list[AdminCertification]
    received_reports: list[AdminReportView]


def team_name(team: Team) -> str:
    # Confirmed teams currently store shared keywords and have no separate name field.
    return " · ".join(team.keywords) or f"팀 {str(team.team_id)[:8]}"


def report_query():
    reporter = aliased(User)
    reported = aliased(User)
    return (
        select(TeamReport, reporter.name, reported.name, Team)
        .join(reporter, reporter.user_id == TeamReport.reporter_user_id)
        .join(reported, reported.user_id == TeamReport.reported_user_id)
        .join(Team, Team.team_id == TeamReport.team_id)
        .order_by(TeamReport.created_at.desc(), TeamReport.report_id)
    )


def report_views(rows):
    return [
        AdminReportView(
            **ReportView.model_validate(report).model_dump(),
            reporter_name=reporter_name, reported_name=reported_name, team_name=team_name(team),
        )
        for report, reporter_name, reported_name, team in rows
    ]


def user_summary_query():
    portfolio_count = select(func.count()).where(PortfolioItem.user_id == User.user_id).scalar_subquery()
    certification_count = select(func.count()).where(UserCertification.user_id == User.user_id).scalar_subquery()
    report_count = select(func.count()).where(TeamReport.reported_user_id == User.user_id).scalar_subquery()
    return (
        select(
            User.user_id, User.name, User.email, User.school, User.department, User.grade,
            User.academic_status, User.primary_role,
            func.coalesce(PortfolioSummary.personal_score, 50.0).label("personal_score"),
            PortfolioSummary.peer_rating, portfolio_count.label("portfolio_count"),
            certification_count.label("certification_count"), report_count.label("report_count"),
        )
        .select_from(User)
        .outerjoin(PortfolioSummary, PortfolioSummary.user_id == User.user_id)
    )


@router.get("/reports", response_model=list[AdminReportView])
def reports(db: DB, reviewer: Reviewer, reported_user_id: UUID | None = None,
            limit: int = Query(default=100, ge=1, le=500)):
    statement = report_query().limit(limit)
    if reported_user_id is not None:
        statement = statement.where(TeamReport.reported_user_id == reported_user_id)
    return report_views(db.execute(statement))


@router.get("/users", response_model=list[AdminUserSummary])
def users(db: DB, reviewer: Reviewer, q: str | None = None):
    statement = user_summary_query().order_by(User.name, User.user_id)
    if q and (term := q.strip()):
        statement = statement.where(or_(
            User.name.icontains(term, autoescape=True),
            User.email.icontains(term, autoescape=True),
            cast(User.user_id, String).icontains(term, autoescape=True),
        ))
    return db.execute(statement).mappings().all()


@router.get("/users/{user_id}", response_model=AdminUserDetail)
def user_detail(user_id: UUID, db: DB, reviewer: Reviewer):
    school_status = (
        select(SchoolVerification.status)
        .where(SchoolVerification.user_id == User.user_id)
        .order_by(SchoolVerification.requested_at.desc(), SchoolVerification.verification_id)
        .limit(1)
        .scalar_subquery()
    )
    statement = user_summary_query().add_columns(
        User.bio, User.friend_code, User.is_reviewer, User.consents,
        school_status.label("school_verification_status"), PortfolioSummary.keywords,
    ).where(User.user_id == user_id)
    profile = db.execute(statement).mappings().one_or_none()
    if profile is None:
        raise HTTPException(404, "user_not_found")

    portfolio_items = db.scalars(
        select(PortfolioItem).where(PortfolioItem.user_id == user_id)
        .order_by(PortfolioItem.updated_at.desc(), PortfolioItem.item_id)
    ).all()
    certifications = db.scalars(
        select(UserCertification).where(UserCertification.user_id == user_id)
        .order_by(UserCertification.created_at.desc(), UserCertification.certification_id)
    ).all()
    received_reports = report_views(db.execute(report_query().where(TeamReport.reported_user_id == user_id)))
    return {
        **profile, "keywords": profile["keywords"] or [], "portfolio_items": portfolio_items,
        "certifications": certifications, "received_reports": received_reports,
    }


@router.get("/teams", response_model=list[AdminTeamView])
def teams(db: DB, reviewer: Reviewer, date_from: date | None = None, date_to: date | None = None):
    if date_from and date_to and date_from > date_to:
        raise HTTPException(422, "invalid_date_range")
    statement = (
        select(Team, User)
        .outerjoin(TeamMember, TeamMember.team_id == Team.team_id)
        .outerjoin(User, User.user_id == TeamMember.user_id)
        .order_by(Team.confirmed_at.desc(), Team.team_id, User.name, User.user_id)
    )
    if date_from is not None:
        statement = statement.where(Team.confirmed_at >= datetime.combine(date_from, time.min, timezone.utc))
    if date_to is not None:
        statement = statement.where(Team.confirmed_at <= datetime.combine(date_to, time.max, timezone.utc))

    teams_by_id: dict[UUID, AdminTeamView] = {}
    for team, member in db.execute(statement):
        if team.team_id not in teams_by_id:
            teams_by_id[team.team_id] = AdminTeamView(
                team_id=team.team_id, proposal_id=team.proposal_id, name=team_name(team),
                created_at=team.confirmed_at, members=[],
            )
        if member is not None:
            teams_by_id[team.team_id].members.append(AdminTeamMember.model_validate(member))
    return list(teams_by_id.values())

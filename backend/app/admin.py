from datetime import date, datetime, time, timezone
from typing import Annotated, Literal
from uuid import UUID

from fastapi import APIRouter, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field, StringConstraints
from sqlalchemy import String, case, cast, func, or_, select
from sqlalchemy.orm import aliased

from app.auth import Reviewer
from app.db import DB, now
from app.sanctions import Decision, NamedSanction, history, issue
from app.models import (
    MatchProposal,
    PortfolioItem,
    PortfolioSummary,
    SchoolVerification,
    Team,
    TeamMember,
    TeamMessage,
    TeamRating,
    TeamReport,
    User,
    UserCertification,
    UserSanction,
)
from app.reports import ReportView

router = APIRouter(prefix="/v1/admin", tags=["Operator"])

ReportStatus = Literal["RECEIVED", "IN_REVIEW", "RESOLVED", "DISMISSED"]
VALID_REPORT_STATUSES = {"RECEIVED", "IN_REVIEW", "RESOLVED", "DISMISSED"}
OPEN_REPORT_STATUSES = ("RECEIVED", "IN_REVIEW")
ResolutionNote = Annotated[str, StringConstraints(strip_whitespace=True, max_length=500)]


class AdminOverview(BaseModel):
    total_users: int
    open_reports: int
    total_reports: int
    total_teams: int
    pending_school_verifications: int


class AdminReportView(ReportView):
    reporter_name: str
    reported_name: str
    team_name: str
    reviewer_id: UUID | None = None
    reviewer_name: str | None = None
    resolution_note: str | None = None
    resolved_at: datetime | None = None


class ReportResolutionInput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    status: ReportStatus
    resolution_note: ResolutionNote | None = Field(default=None)
    sanction: Decision | None = None


class AdminTeamMember(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    user_id: UUID
    name: str
    email: str
    school: str | None
    department: str | None
    primary_role: str | None
    joined_at: datetime | None = None


class AdminTeamView(BaseModel):
    team_id: UUID
    proposal_id: UUID
    name: str
    keywords: list[str]
    created_at: datetime
    match_reason: str | None = None
    members: list[AdminTeamMember]
    message_count: int = 0
    last_message_at: datetime | None = None
    rating_count: int = 0
    expected_rating_count: int = 0
    average_rating: float | None = None
    report_count: int = 0
    open_report_count: int = 0
    activity_status: str = "QUIET"


class AdminTeamMessage(BaseModel):
    message_id: UUID
    sender_user_id: UUID
    sender_name: str
    content: str
    created_at: datetime


class AdminTeamRating(BaseModel):
    rating_id: UUID
    rater_user_id: UUID
    rater_name: str
    ratee_user_id: UUID
    ratee_name: str
    score: int
    comment: str | None
    created_at: datetime


class AdminTeamDetail(AdminTeamView):
    recent_messages: list[AdminTeamMessage]
    ratings: list[AdminTeamRating]
    reports: list[AdminReportView]


class AdminUserTeamSummary(BaseModel):
    team_id: UUID
    name: str
    created_at: datetime
    joined_at: datetime
    member_count: int


class AdminUserSummary(AdminTeamMember):
    restricted: bool
    grade: int | None
    academic_status: str | None
    school_verification_status: str | None
    personal_score: float
    peer_rating: float | None
    portfolio_count: int
    certification_count: int
    report_count: int
    team_count: int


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
    sanctions: list[NamedSanction]
    bio: str | None
    friend_code: str
    is_reviewer: bool
    consents: dict
    keywords: list[str]
    teams: list[AdminUserTeamSummary]
    portfolio_items: list[AdminPortfolioItem]
    certifications: list[AdminCertification]
    received_reports: list[AdminReportView]


def team_name(team: Team) -> str:
    return " · ".join(team.keywords) or f"팀 {str(team.team_id)[:8]}"


def _team_activity_status(message_count: int, open_report_count: int) -> str:
    if open_report_count > 0:
        return "REPORTED"
    if message_count > 0:
        return "ACTIVE"
    return "QUIET"


def report_query():
    reporter = aliased(User)
    reported = aliased(User)
    reviewer_user = aliased(User)
    return (
        select(
            TeamReport,
            reporter.name.label("reporter_name"),
            reported.name.label("reported_name"),
            reviewer_user.name.label("reviewer_name"),
            Team,
        )
        .join(reporter, reporter.user_id == TeamReport.reporter_user_id)
        .join(reported, reported.user_id == TeamReport.reported_user_id)
        .outerjoin(reviewer_user, reviewer_user.user_id == TeamReport.reviewer_id)
        .join(Team, Team.team_id == TeamReport.team_id)
        .order_by(TeamReport.created_at.desc(), TeamReport.report_id)
    )


def report_views(rows) -> list[AdminReportView]:
    return [
        AdminReportView(
            **ReportView.model_validate(report).model_dump(),
            reporter_name=reporter_name,
            reported_name=reported_name,
            team_name=team_name(team),
            reviewer_id=report.reviewer_id,
            reviewer_name=reviewer_name,
            resolution_note=report.resolution_note,
            resolved_at=report.resolved_at,
        )
        for report, reporter_name, reported_name, reviewer_name, team in rows
    ]


def user_summary_query():
    portfolio_count = (
        select(func.count()).where(PortfolioItem.user_id == User.user_id).scalar_subquery()
    )
    certification_count = (
        select(func.count()).where(UserCertification.user_id == User.user_id).scalar_subquery()
    )
    report_count = (
        select(func.count()).where(TeamReport.reported_user_id == User.user_id).scalar_subquery()
    )
    team_count = (
        select(func.count()).where(TeamMember.user_id == User.user_id).scalar_subquery()
    )
    school_status = (
        select(SchoolVerification.status)
        .where(SchoolVerification.user_id == User.user_id)
        .order_by(SchoolVerification.requested_at.desc(), SchoolVerification.verification_id)
        .limit(1)
        .scalar_subquery()
    )
    return (
        select(
            User.user_id,
            User.name,
            User.email,
            User.school,
            User.department,
            User.grade,
            User.academic_status,
            User.primary_role,
            school_status.label("school_verification_status"),
            func.coalesce(PortfolioSummary.personal_score, 50.0).label("personal_score"),
            PortfolioSummary.peer_rating,
            portfolio_count.label("portfolio_count"),
            certification_count.label("certification_count"),
            report_count.label("report_count"),
            select(UserSanction.sanction_id).where(
                UserSanction.user_id == User.user_id, UserSanction.active(now())
            ).exists().label("restricted"),
            team_count.label("team_count"),
        )
        .select_from(User)
        .outerjoin(PortfolioSummary, PortfolioSummary.user_id == User.user_id)
    )


def _load_team_stats(db: DB, team_ids: list[UUID]):
    if not team_ids:
        return {}, {}, {}

    msg_rows = db.execute(
        select(
            TeamMessage.team_id,
            func.count(TeamMessage.message_id).label("cnt"),
            func.max(TeamMessage.created_at).label("last_at"),
        )
        .where(TeamMessage.team_id.in_(team_ids))
        .group_by(TeamMessage.team_id)
    ).all()
    msg_stats = {row.team_id: (int(row.cnt), row.last_at) for row in msg_rows}

    rating_rows = db.execute(
        select(
            TeamRating.team_id,
            func.count(TeamRating.rating_id).label("cnt"),
            func.avg(TeamRating.score).label("avg_score"),
        )
        .where(TeamRating.team_id.in_(team_ids))
        .group_by(TeamRating.team_id)
    ).all()
    rating_stats = {
        row.team_id: (int(row.cnt), round(float(row.avg_score), 2) if row.avg_score is not None else None)
        for row in rating_rows
    }

    report_rows = db.execute(
        select(
            TeamReport.team_id,
            func.count(TeamReport.report_id).label("total_cnt"),
            func.sum(
                case((TeamReport.status.in_(OPEN_REPORT_STATUSES), 1), else_=0)
            ).label("open_cnt"),
        )
        .where(TeamReport.team_id.in_(team_ids))
        .group_by(TeamReport.team_id)
    ).all()
    report_stats = {
        row.team_id: (int(row.total_cnt), int(row.open_cnt or 0))
        for row in report_rows
    }
    return msg_stats, rating_stats, report_stats


@router.get("/overview", response_model=AdminOverview)
def overview(db: DB, reviewer: Reviewer):
    total_users = db.scalar(select(func.count(User.user_id))) or 0
    total_reports = db.scalar(select(func.count(TeamReport.report_id))) or 0
    open_reports = (
        db.scalar(
            select(func.count(TeamReport.report_id)).where(
                TeamReport.status.in_(OPEN_REPORT_STATUSES)
            )
        )
        or 0
    )
    total_teams = db.scalar(select(func.count(Team.team_id))) or 0
    pending_schools = (
        db.scalar(
            select(func.count(SchoolVerification.verification_id)).where(
                SchoolVerification.status == "PENDING"
            )
        )
        or 0
    )
    return AdminOverview(
        total_users=int(total_users),
        open_reports=int(open_reports),
        total_reports=int(total_reports),
        total_teams=int(total_teams),
        pending_school_verifications=int(pending_schools),
    )


@router.get("/reports", response_model=list[AdminReportView])
def reports(
    db: DB,
    reviewer: Reviewer,
    reported_user_id: UUID | None = None,
    status: str | None = None,
    q: str | None = None,
    limit: int = Query(default=100, ge=1, le=500),
):
    if status is not None and status not in VALID_REPORT_STATUSES:
        raise HTTPException(422, "invalid_report_status")

    statement = report_query()
    if reported_user_id is not None:
        statement = statement.where(TeamReport.reported_user_id == reported_user_id)
    if status is not None:
        statement = statement.where(TeamReport.status == status)

    items = report_views(db.execute(statement.limit(limit)))
    if q and (term := q.strip().lower()):
        items = [
            item
            for item in items
            if term in item.reported_name.lower()
            or term in item.reporter_name.lower()
            or term in item.team_name.lower()
            or term in item.reason.lower()
            or term in item.description.lower()
            or term in str(item.reported_user_id).lower()
            or term in str(item.team_id).lower()
        ]
    return items


@router.put("/reports/{report_id}", response_model=AdminReportView)
def resolve_report(
    report_id: UUID,
    body: ReportResolutionInput,
    db: DB,
    reviewer: Reviewer,
):
    report = db.get(TeamReport, report_id, with_for_update=True)
    if report is None:
        raise HTTPException(404, "report_not_found")

    if db.scalar(select(UserSanction.sanction_id).where(UserSanction.report_id == report_id)):
        raise HTTPException(409, "report_already_sanctioned")
    if body.sanction:
        if body.status != "RESOLVED":
            raise HTTPException(422, "sanction_requires_resolution")
        if report.status not in OPEN_REPORT_STATUSES:
            raise HTTPException(409, "report_closed")
        issue(db, reviewer, report.reported_user_id, body.sanction, report_id)
    note = body.resolution_note if body.resolution_note else None
    report.status = body.status
    report.resolution_note = note
    report.reviewer_id = reviewer.user_id
    report.resolved_at = (
        datetime.now(timezone.utc) if body.status in ("RESOLVED", "DISMISSED") else None
    )
    db.commit()

    rows = db.execute(report_query().where(TeamReport.report_id == report_id)).all()
    if not rows:
        raise HTTPException(404, "report_not_found")
    return report_views(rows)[0]


@router.get("/users", response_model=list[AdminUserSummary])
def users(
    db: DB,
    reviewer: Reviewer,
    q: str | None = None,
    school: str | None = None,
    has_reports: bool = False,
):
    statement = user_summary_query().order_by(User.name, User.user_id)
    if q and (term := q.strip()):
        statement = statement.where(
            or_(
                User.name.icontains(term, autoescape=True),
                User.email.icontains(term, autoescape=True),
                User.department.icontains(term, autoescape=True),
                User.school.icontains(term, autoescape=True),
                cast(User.user_id, String).icontains(term, autoescape=True),
            )
        )
    if school and (school_term := school.strip()):
        statement = statement.where(User.school == school_term)

    rows = [dict(row) for row in db.execute(statement).mappings().all()]
    if has_reports:
        rows = [row for row in rows if row["report_count"] > 0]
    return rows


@router.get("/users/{user_id}", response_model=AdminUserDetail)
def user_detail(user_id: UUID, db: DB, reviewer: Reviewer):
    statement = user_summary_query().add_columns(
        User.bio,
        User.friend_code,
        User.is_reviewer,
        User.consents,
        PortfolioSummary.keywords,
    ).where(User.user_id == user_id)
    profile = db.execute(statement).mappings().one_or_none()
    if profile is None:
        raise HTTPException(404, "user_not_found")

    team_member_alias = aliased(TeamMember)
    member_count_sq = (
        select(func.count(team_member_alias.user_id))
        .where(team_member_alias.team_id == Team.team_id)
        .correlate(Team)
        .scalar_subquery()
    )
    user_team_rows = db.execute(
        select(Team, TeamMember.joined_at, member_count_sq.label("member_count"))
        .join(TeamMember, TeamMember.team_id == Team.team_id)
        .where(TeamMember.user_id == user_id)
        .order_by(Team.confirmed_at.desc(), Team.team_id)
    ).all()
    user_teams = [
        AdminUserTeamSummary(
            team_id=team.team_id,
            name=team_name(team),
            created_at=team.confirmed_at,
            joined_at=joined_at,
            member_count=int(member_count),
        )
        for team, joined_at, member_count in user_team_rows
    ]

    portfolio_items = db.scalars(
        select(PortfolioItem)
        .where(PortfolioItem.user_id == user_id)
        .order_by(PortfolioItem.updated_at.desc(), PortfolioItem.item_id)
    ).all()
    certifications = db.scalars(
        select(UserCertification)
        .where(UserCertification.user_id == user_id)
        .order_by(UserCertification.created_at.desc(), UserCertification.certification_id)
    ).all()
    received_reports = report_views(
        db.execute(report_query().where(TeamReport.reported_user_id == user_id))
    )
    return {
        **profile,
        "keywords": profile["keywords"] or [],
        "teams": user_teams,
        "portfolio_items": portfolio_items,
        "certifications": certifications,
        "received_reports": received_reports,
        "sanctions": history(db, user_id),
    }


@router.get("/teams", response_model=list[AdminTeamView])
def teams(
    db: DB,
    reviewer: Reviewer,
    date_from: date | None = None,
    date_to: date | None = None,
    q: str | None = None,
    status_filter: Literal["ALL", "REPORTED", "ACTIVE", "QUIET"] = "ALL",
):
    if date_from and date_to and date_from > date_to:
        raise HTTPException(422, "invalid_date_range")

    statement = (
        select(Team, MatchProposal.reason, TeamMember.joined_at, User)
        .outerjoin(MatchProposal, MatchProposal.proposal_id == Team.proposal_id)
        .outerjoin(TeamMember, TeamMember.team_id == Team.team_id)
        .outerjoin(User, User.user_id == TeamMember.user_id)
        .order_by(Team.confirmed_at.desc(), Team.team_id, User.name, User.user_id)
    )
    if date_from is not None:
        statement = statement.where(
            Team.confirmed_at >= datetime.combine(date_from, time.min, timezone.utc)
        )
    if date_to is not None:
        statement = statement.where(
            Team.confirmed_at <= datetime.combine(date_to, time.max, timezone.utc)
        )

    teams_by_id: dict[UUID, AdminTeamView] = {}
    for team, match_reason, joined_at, member in db.execute(statement):
        if team.team_id not in teams_by_id:
            teams_by_id[team.team_id] = AdminTeamView(
                team_id=team.team_id,
                proposal_id=team.proposal_id,
                name=team_name(team),
                keywords=team.keywords or [],
                created_at=team.confirmed_at,
                match_reason=match_reason,
                members=[],
            )
        if member is not None:
            member_view = AdminTeamMember.model_validate(member)
            member_view.joined_at = joined_at
            teams_by_id[team.team_id].members.append(member_view)

    team_ids = list(teams_by_id.keys())
    msg_stats, rating_stats, report_stats = _load_team_stats(db, team_ids)

    results: list[AdminTeamView] = []
    search_term = q.strip().lower() if q and q.strip() else None
    for tid, view in teams_by_id.items():
        msg_cnt, last_msg_at = msg_stats.get(tid, (0, None))
        rating_cnt, avg_rating = rating_stats.get(tid, (0, None))
        rep_cnt, open_rep_cnt = report_stats.get(tid, (0, 0))
        member_n = len(view.members)

        view.message_count = msg_cnt
        view.last_message_at = last_msg_at
        view.rating_count = rating_cnt
        view.expected_rating_count = member_n * max(member_n - 1, 0)
        view.average_rating = avg_rating
        view.report_count = rep_cnt
        view.open_report_count = open_rep_cnt
        view.activity_status = _team_activity_status(msg_cnt, open_rep_cnt)

        if status_filter != "ALL" and view.activity_status != status_filter:
            continue
        if search_term:
            haystack = " ".join(
                [
                    view.name,
                    str(view.team_id),
                    view.match_reason or "",
                    *(m.name for m in view.members),
                    *(m.email for m in view.members),
                ]
            ).lower()
            if search_term not in haystack:
                continue
        results.append(view)
    return results


@router.get("/teams/{team_id}", response_model=AdminTeamDetail)
def team_detail(team_id: UUID, db: DB, reviewer: Reviewer):
    team = db.get(Team, team_id)
    if team is None:
        raise HTTPException(404, "team_not_found")

    proposal = db.get(MatchProposal, team.proposal_id)
    member_rows = db.execute(
        select(User, TeamMember.joined_at)
        .join(TeamMember, TeamMember.user_id == User.user_id)
        .where(TeamMember.team_id == team_id)
        .order_by(TeamMember.joined_at.asc(), User.name, User.user_id)
    ).all()
    members = []
    for member, joined_at in member_rows:
        member_view = AdminTeamMember.model_validate(member)
        member_view.joined_at = joined_at
        members.append(member_view)

    msg_stats, rating_stats, report_stats = _load_team_stats(db, [team_id])
    msg_cnt, last_msg_at = msg_stats.get(team_id, (0, None))
    rating_cnt, avg_rating = rating_stats.get(team_id, (0, None))
    rep_cnt, open_rep_cnt = report_stats.get(team_id, (0, 0))
    member_n = len(members)

    # Fetch latest 20 messages, then display chronologically
    msg_rows = db.execute(
        select(TeamMessage, User.name.label("sender_name"))
        .join(User, User.user_id == TeamMessage.sender_user_id)
        .where(TeamMessage.team_id == team_id)
        .order_by(TeamMessage.created_at.desc(), TeamMessage.message_id.desc())
        .limit(20)
    ).all()
    recent_messages = [
        AdminTeamMessage(
            message_id=msg.message_id,
            sender_user_id=msg.sender_user_id,
            sender_name=sender_name,
            content=msg.content,
            created_at=msg.created_at,
        )
        for msg, sender_name in reversed(msg_rows)
    ]

    rater = aliased(User)
    ratee = aliased(User)
    rating_rows = db.execute(
        select(TeamRating, rater.name.label("rater_name"), ratee.name.label("ratee_name"))
        .join(rater, rater.user_id == TeamRating.rater_user_id)
        .join(ratee, ratee.user_id == TeamRating.ratee_user_id)
        .where(TeamRating.team_id == team_id)
        .order_by(TeamRating.created_at.desc(), TeamRating.rating_id)
    ).all()
    ratings = [
        AdminTeamRating(
            rating_id=rating.rating_id,
            rater_user_id=rating.rater_user_id,
            rater_name=rater_name,
            ratee_user_id=rating.ratee_user_id,
            ratee_name=ratee_name,
            score=rating.score,
            comment=rating.comment,
            created_at=rating.created_at,
        )
        for rating, rater_name, ratee_name in rating_rows
    ]

    team_reports = report_views(
        db.execute(report_query().where(TeamReport.team_id == team_id))
    )

    return AdminTeamDetail(
        team_id=team.team_id,
        proposal_id=team.proposal_id,
        name=team_name(team),
        keywords=team.keywords or [],
        created_at=team.confirmed_at,
        match_reason=proposal.reason if proposal else None,
        members=members,
        message_count=msg_cnt,
        last_message_at=last_msg_at,
        rating_count=rating_cnt,
        expected_rating_count=member_n * max(member_n - 1, 0),
        average_rating=avg_rating,
        report_count=rep_cnt,
        open_report_count=open_rep_cnt,
        activity_status=_team_activity_status(msg_cnt, open_rep_cnt),
        recent_messages=recent_messages,
        ratings=ratings,
        reports=team_reports,
    )

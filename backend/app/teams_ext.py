from datetime import timedelta
import math
from uuid import UUID

from fastapi import APIRouter, File, Form, HTTPException, Response, UploadFile
from sqlalchemy import delete, func, select

from app.auth import CurrentUser
from app.db import DB, now
from app.models import (
    PortfolioSummary,
    Team,
    TeamActionVote,
    TeamDeliverable,
    TeamInvite,
    TeamJoinApproval,
    TeamJoinRequest,
    TeamMember,
    TeamMessage,
    TeamRating,
    TeamRecruitment,
    User,
)
from app.proposals import notify, required_team_action_votes, team_view
from app.schemas import (
    DeliverableView,
    EvaluationMemberStatus,
    EvaluationStatusView,
    JoinApplicantView,
    JoinApprovalView,
    Target,
    TeamDisbandInput,
    TeamInviteResponseView,
    TeamInviteView,
    TeamJoinRequestView,
    TeamLeaveView,
    TeamRecruitmentInput,
    TeamRecruitmentView,
    TeamView,
    Vote,
)

router = APIRouter(prefix="/v1", tags=["Team lifecycle and deliverables"])
MAX_DELIVERABLE_BYTES = 5 * 1024 * 1024
EVALUATION_WINDOW_HOURS = 48


def _lock_team_for_member(db, team_id: UUID, user_id: UUID) -> Team:
    team = db.get(Team, team_id, with_for_update=True, populate_existing=True)
    if team is None:
        raise HTTPException(404, "team_not_found")
    if db.get(TeamMember, (team_id, user_id)) is None:
        raise HTTPException(403, "team_membership_required")
    return team


def _deliverable_view(db, row: TeamDeliverable) -> DeliverableView:
    submitter = db.get(User, row.submitted_by)
    return DeliverableView(
        deliverable_id=row.deliverable_id,
        team_id=row.team_id,
        submitted_by=row.submitted_by,
        submitted_by_name=submitter.name if submitter else "팀원",
        title=row.title,
        description=row.description,
        file_name=row.file_name,
        file_mime=row.file_mime,
        file_size=row.file_size,
        submitted_at=row.submitted_at,
    )


def _join_request_view(db, req: TeamJoinRequest) -> TeamJoinRequestView:
    applicant = db.get(User, req.applicant_user_id)
    summary = db.get(PortfolioSummary, req.applicant_user_id)
    approvals = db.execute(
        select(TeamJoinApproval, User.name)
        .join(User, User.user_id == TeamJoinApproval.approver_user_id)
        .where(TeamJoinApproval.request_id == req.request_id)
        .order_by(User.user_id)
    ).all()
    return TeamJoinRequestView(
        request_id=req.request_id,
        team_id=req.team_id,
        applicant=JoinApplicantView(
            user_id=req.applicant_user_id,
            name=applicant.name if applicant else "지원자",
            primary_role=applicant.primary_role if applicant else None,
            school=applicant.school if applicant else None,
            grade=applicant.grade if applicant else None,
            department=applicant.department if applicant else None,
            peer_rating=summary.peer_rating if summary else None,
        ),
        approvals=[
            JoinApprovalView(
                user_id=approval.approver_user_id,
                name=name,
                status=approval.status,
                responded_at=approval.responded_at,
            )
            for approval, name in approvals
        ],
        status=req.status,
        created_at=req.created_at,
        decided_at=req.decided_at,
    )


def _invite_view(db, invite: TeamInvite) -> TeamInviteView:
    team = db.get(Team, invite.team_id)
    inviter = db.get(User, invite.inviter_user_id)
    member_count = db.scalar(
        select(func.count()).select_from(TeamMember).where(TeamMember.team_id == invite.team_id)
    ) or 0
    return TeamInviteView(
        invite_id=invite.invite_id,
        team_id=invite.team_id,
        team_keywords=list(team.keywords) if team else [],
        inviter_user_id=invite.inviter_user_id,
        inviter_name=inviter.name if inviter else "팀원",
        member_count=member_count,
        capacity=team.capacity if team else 4,
        vacant_roles=list(team.vacant_roles or []) if team else [],
        status=invite.status,
        created_at=invite.created_at,
        responded_at=invite.responded_at,
    )


# ---------------------------------------------------------------------------
# 16-F4 결과물 제출
# ---------------------------------------------------------------------------

@router.get("/teams/{team_id}/deliverables", response_model=list[DeliverableView])
def list_deliverables(team_id: UUID, db: DB, user: CurrentUser):
    if db.get(Team, team_id) is None:
        raise HTTPException(404, "team_not_found")
    if db.get(TeamMember, (team_id, user.user_id)) is None:
        raise HTTPException(403, "team_membership_required")
    rows = db.scalars(
        select(TeamDeliverable)
        .where(TeamDeliverable.team_id == team_id)
        .order_by(TeamDeliverable.submitted_at.desc(), TeamDeliverable.deliverable_id)
    ).all()
    return [_deliverable_view(db, row) for row in rows]


@router.post("/teams/{team_id}/deliverables", status_code=201, response_model=DeliverableView)
def create_deliverable(
    team_id: UUID,
    db: DB,
    user: CurrentUser,
    title: str = Form(...),
    description: str | None = Form(default=None),
    file: UploadFile | None = File(default=None),
):
    team = _lock_team_for_member(db, team_id, user.user_id)
    if team.status == "DISBANDED":
        raise HTTPException(409, "team_disbanded")
    clean_title = title.strip()
    if not 1 <= len(clean_title) <= 160:
        raise HTTPException(422, "invalid_deliverable_title")
    clean_desc = description.strip() if description is not None else None
    if clean_desc == "":
        clean_desc = None
    if clean_desc is not None and len(clean_desc) > 2000:
        raise HTTPException(422, "deliverable_description_too_long")

    file_bytes: bytes | None = None
    file_name: str | None = None
    file_mime: str | None = None
    file_size = 0
    if file is not None:
        raw = file.file.read(MAX_DELIVERABLE_BYTES + 1)
        if len(raw) > MAX_DELIVERABLE_BYTES:
            raise HTTPException(413, "deliverable_file_too_large")
        if raw:
            file_bytes = raw
            file_name = (file.filename or "deliverable.bin")[:255]
            file_mime = (file.content_type or "application/octet-stream")[:100]
            file_size = len(raw)

    row = TeamDeliverable(
        team_id=team_id,
        submitted_by=user.user_id,
        title=clean_title,
        description=clean_desc,
        file_name=file_name,
        file_mime=file_mime,
        file_bytes=file_bytes,
        file_size=file_size,
        submitted_at=now(),
    )
    db.add(row)
    db.commit()
    return _deliverable_view(db, row)


@router.get("/teams/{team_id}/deliverables/{deliverable_id}/file")
def download_deliverable_file(team_id: UUID, deliverable_id: UUID, db: DB, user: CurrentUser):
    if db.get(Team, team_id) is None:
        raise HTTPException(404, "team_not_found")
    if db.get(TeamMember, (team_id, user.user_id)) is None:
        raise HTTPException(403, "team_membership_required")
    row = db.get(TeamDeliverable, deliverable_id)
    if row is None or row.team_id != team_id or row.file_bytes is None:
        raise HTTPException(404, "deliverable_file_not_found")
    return Response(
        row.file_bytes,
        media_type=row.file_mime or "application/octet-stream",
        headers={
            "Content-Disposition": f'attachment; filename="{row.file_name or "deliverable.bin"}"',
            "Cache-Control": "private, no-store",
            "X-Content-Type-Options": "nosniff",
        },
    )


# ---------------------------------------------------------------------------
# 16-K2 평가 기한 · 현황
# ---------------------------------------------------------------------------

@router.get("/teams/{team_id}/evaluations/status", response_model=EvaluationStatusView)
def evaluation_status(team_id: UUID, db: DB, user: CurrentUser):
    team = db.get(Team, team_id)
    if team is None:
        raise HTTPException(404, "team_not_found")
    if db.get(TeamMember, (team_id, user.user_id)) is None:
        raise HTTPException(403, "team_membership_required")

    members = db.execute(
        select(User.user_id, User.name)
        .join(TeamMember, TeamMember.user_id == User.user_id)
        .where(TeamMember.team_id == team_id)
        .order_by(User.user_id)
    ).all()
    member_ids = [uid for uid, _ in members]
    expected_per_rater = max(1, len(member_ids) - 1)
    rater_counts = (
        dict(
            db.execute(
                select(TeamRating.rater_user_id, func.count())
                .where(
                    TeamRating.team_id == team_id,
                    TeamRating.rater_user_id.in_(member_ids),
                    TeamRating.ratee_user_id.in_(member_ids),
                )
                .group_by(TeamRating.rater_user_id)
            ).all()
        )
        if len(member_ids) >= 2
        else {}
    )
    rated_raters = {uid for uid, count in rater_counts.items() if int(count) >= expected_per_rater}
    current = now()
    deadline = team.evaluation_deadline
    days_remaining: int | None = None
    is_closed = team.evaluations_settled_at is not None or (
        len(member_ids) >= 2 and len(rated_raters) == len(member_ids)
    )
    if deadline is not None:
        seconds_left = (deadline - current).total_seconds()
        if seconds_left <= 0 or is_closed:
            days_remaining = 0
            is_closed = True
        else:
            days_remaining = max(1, math.ceil(seconds_left / 86400))

    return EvaluationStatusView(
        team_id=team_id,
        status=team.status,
        deadline=deadline,
        days_remaining=days_remaining,
        is_closed=is_closed,
        members=[
            EvaluationMemberStatus(
                user_id=uid,
                name=name,
                submitted=uid in rated_raters,
            )
            for uid, name in members
        ],
    )


# ---------------------------------------------------------------------------
# 19-J 새 멤버 합류 승인
# ---------------------------------------------------------------------------

def _create_join_request(
    db, team: Team, applicant_user_id: UUID, *, preapproved_by: UUID | None = None
) -> TeamJoinRequest:
    if team.status != "ACTIVE":
        raise HTTPException(409, "team_not_active")
    if db.get(TeamMember, (team.team_id, applicant_user_id)) is not None:
        raise HTTPException(409, "already_team_member")
    member_ids = list(
        db.scalars(select(TeamMember.user_id).where(TeamMember.team_id == team.team_id)).all()
    )
    if len(member_ids) >= team.capacity:
        raise HTTPException(409, "team_full")
    existing = db.scalar(
        select(TeamJoinRequest).where(
            TeamJoinRequest.team_id == team.team_id,
            TeamJoinRequest.applicant_user_id == applicant_user_id,
            TeamJoinRequest.status == "PENDING",
        )
    )
    if existing is not None:
        return existing

    ts = now()
    req = TeamJoinRequest(
        team_id=team.team_id,
        applicant_user_id=applicant_user_id,
        status="PENDING",
        created_at=ts,
    )
    db.add(req)
    db.flush()
    for uid in member_ids:
        approved = preapproved_by is not None and uid == preapproved_by
        db.add(
            TeamJoinApproval(
                request_id=req.request_id,
                approver_user_id=uid,
                status="ACCEPTED" if approved else "PENDING",
                responded_at=ts if approved else None,
            )
        )
    if member_ids and preapproved_by is not None and len(member_ids) == 1 and member_ids[0] == preapproved_by:
        req.status = "APPROVED"
        req.decided_at = ts
        db.add(TeamMember(team_id=team.team_id, user_id=applicant_user_id, joined_at=ts))
        if len(member_ids) + 1 >= team.capacity:
            team.rematch_status = "NONE"
    return req


@router.get("/teams/{team_id}/join-requests", response_model=list[TeamJoinRequestView])
def list_join_requests(team_id: UUID, db: DB, user: CurrentUser):
    if db.get(Team, team_id) is None:
        raise HTTPException(404, "team_not_found")
    if db.get(TeamMember, (team_id, user.user_id)) is None:
        raise HTTPException(403, "team_membership_required")
    rows = db.scalars(
        select(TeamJoinRequest)
        .where(TeamJoinRequest.team_id == team_id)
        .order_by(TeamJoinRequest.created_at.desc(), TeamJoinRequest.request_id)
    ).all()
    return [_join_request_view(db, req) for req in rows]


@router.post("/teams/{team_id}/join-requests", status_code=201, response_model=TeamJoinRequestView)
def create_join_request(team_id: UUID, db: DB, user: CurrentUser):
    team = db.get(Team, team_id, with_for_update=True, populate_existing=True)
    if team is None:
        raise HTTPException(404, "team_not_found")
    req = _create_join_request(db, team, user.user_id)
    db.commit()
    return _join_request_view(db, req)


@router.post("/teams/{team_id}/join-requests/{request_id}/responses", response_model=TeamJoinRequestView)
def respond_join_request(team_id: UUID, request_id: UUID, body: Vote, db: DB, user: CurrentUser):
    team = _lock_team_for_member(db, team_id, user.user_id)
    req = db.get(TeamJoinRequest, request_id, with_for_update=True, populate_existing=True)
    if req is None or req.team_id != team_id:
        raise HTTPException(404, "join_request_not_found")
    if req.status != "PENDING":
        raise HTTPException(409, "join_request_closed")
    approval = db.get(TeamJoinApproval, (request_id, user.user_id))
    if approval is None:
        raise HTTPException(403, "approval_not_assigned")

    ts = now()
    approval.status = body.status
    approval.responded_at = ts

    if body.status == "REJECTED":
        req.status = "REJECTED"
        req.decided_at = ts
    else:
        all_approvals = db.scalars(
            select(TeamJoinApproval).where(TeamJoinApproval.request_id == request_id)
        ).all()
        if all(item.status == "ACCEPTED" for item in all_approvals):
            member_count = db.scalar(
                select(func.count()).select_from(TeamMember).where(TeamMember.team_id == team_id)
            ) or 0
            if member_count >= team.capacity:
                raise HTTPException(409, "team_full")
            req.status = "APPROVED"
            req.decided_at = ts
            if db.get(TeamMember, (team_id, req.applicant_user_id)) is None:
                db.add(TeamMember(team_id=team_id, user_id=req.applicant_user_id, joined_at=ts))
            if member_count + 1 >= team.capacity:
                team.rematch_status = "NONE"

    db.commit()
    return _join_request_view(db, req)


# ---------------------------------------------------------------------------
# 19-K 팀 초대
# ---------------------------------------------------------------------------

@router.get("/me/team-invites", response_model=list[TeamInviteView])
def list_my_team_invites(db: DB, user: CurrentUser):
    rows = db.scalars(
        select(TeamInvite)
        .where(TeamInvite.invitee_user_id == user.user_id)
        .order_by(TeamInvite.created_at.desc(), TeamInvite.invite_id)
    ).all()
    return [_invite_view(db, row) for row in rows]


@router.post("/teams/{team_id}/invites", status_code=201, response_model=TeamInviteView)
def create_team_invite(team_id: UUID, body: Target, db: DB, user: CurrentUser):
    team = _lock_team_for_member(db, team_id, user.user_id)
    if team.status != "ACTIVE":
        raise HTTPException(409, "team_not_active")
    if body.user_id == user.user_id:
        raise HTTPException(422, "self_invite_forbidden")
    if db.get(User, body.user_id) is None:
        raise HTTPException(404, "user_not_found")
    if db.get(TeamMember, (team_id, body.user_id)) is not None:
        raise HTTPException(409, "already_team_member")
    member_count = db.scalar(
        select(func.count()).select_from(TeamMember).where(TeamMember.team_id == team_id)
    ) or 0
    if member_count >= team.capacity:
        raise HTTPException(409, "team_full")
    duplicate = db.scalar(
        select(TeamInvite).where(
            TeamInvite.team_id == team_id,
            TeamInvite.invitee_user_id == body.user_id,
            TeamInvite.status == "PENDING",
        )
    )
    if duplicate is not None:
        raise HTTPException(409, "invite_already_pending")

    invite = TeamInvite(
        team_id=team_id,
        inviter_user_id=user.user_id,
        invitee_user_id=body.user_id,
        status="PENDING",
        created_at=now(),
    )
    db.add(invite)
    db.commit()
    return _invite_view(db, invite)


@router.post("/team-invites/{invite_id}/responses", response_model=TeamInviteResponseView)
def respond_team_invite(invite_id: UUID, body: Vote, db: DB, user: CurrentUser):
    invite = db.get(TeamInvite, invite_id, with_for_update=True, populate_existing=True)
    if invite is None or invite.invitee_user_id != user.user_id:
        raise HTTPException(404, "team_invite_not_found")
    if invite.status != "PENDING":
        raise HTTPException(409, "team_invite_closed")

    ts = now()
    join_request_id: UUID | None = None
    if body.status == "ACCEPTED":
        team = db.get(Team, invite.team_id, with_for_update=True, populate_existing=True)
        if team is None or team.status != "ACTIVE":
            raise HTTPException(409, "team_not_active")
        req = _create_join_request(db, team, user.user_id, preapproved_by=invite.inviter_user_id)
        join_request_id = req.request_id

    invite.status = body.status
    invite.responded_at = ts
    db.commit()
    return TeamInviteResponseView(
        invite_id=invite.invite_id,
        status=invite.status,
        join_request_id=join_request_id,
    )


# ---------------------------------------------------------------------------
# 19-R 빈자리 재모집
# ---------------------------------------------------------------------------

@router.post("/teams/{team_id}/recruitment", status_code=201, response_model=TeamRecruitmentView)
def start_team_recruitment(team_id: UUID, body: TeamRecruitmentInput, db: DB, user: CurrentUser):
    team = _lock_team_for_member(db, team_id, user.user_id)
    if team.status != "ACTIVE":
        raise HTTPException(409, "team_not_active")
    if body.roles:
        team.vacant_roles = list(body.roles)
    if body.method == "REMATCH":
        team.rematch_status = "SEARCHING"
    row = TeamRecruitment(
        team_id=team_id,
        requester_user_id=user.user_id,
        method=body.method,
        roles=list(body.roles),
        status="ACTIVE",
        created_at=now(),
    )
    db.add(row)
    db.commit()
    return TeamRecruitmentView(
        recruitment_id=row.recruitment_id,
        team_id=row.team_id,
        method=row.method,
        roles=list(row.roles),
        status=row.status,
        created_at=row.created_at,
    )


# ---------------------------------------------------------------------------
# 19-X 팀 나가기 · 종료 · 해산
# ---------------------------------------------------------------------------

@router.post("/teams/{team_id}/leave", response_model=TeamLeaveView)
def leave_team(team_id: UUID, db: DB, user: CurrentUser):
    team = _lock_team_for_member(db, team_id, user.user_id)
    if team.status != "ACTIVE":
        raise HTTPException(409, "team_not_active")
    member_count = db.scalar(
        select(func.count()).select_from(TeamMember).where(TeamMember.team_id == team_id)
    ) or 0
    if member_count >= team.capacity:
        raise HTTPException(409, "TEAM_FULL")

    db.execute(
        delete(TeamActionVote).where(
            TeamActionVote.team_id == team_id,
            TeamActionVote.user_id == user.user_id,
        )
    )
    db.execute(
        delete(TeamMember).where(
            TeamMember.team_id == team_id,
            TeamMember.user_id == user.user_id,
        )
    )
    ts = now()
    db.commit()
    return TeamLeaveView(team_id=team_id, left_at=ts)


def _toggle_team_action_vote(
    db: DB,
    team: Team,
    user: User,
    action: str,
    disband_reason: str | None = None,
) -> TeamView:
    member_ids = list(
        db.scalars(select(TeamMember.user_id).where(TeamMember.team_id == team.team_id)).all()
    )
    required = required_team_action_votes(len(member_ids))
    existing = db.get(TeamActionVote, (team.team_id, user.user_id, action))

    if existing is not None:
        db.delete(existing)
        db.flush()
        votes = db.scalar(
            select(func.count())
            .select_from(TeamActionVote)
            .where(TeamActionVote.team_id == team.team_id, TeamActionVote.action == action)
        ) or 0
        content = (
            f"[팀 종료 요청 취소] 프로젝트 종료 요청을 취소했어요. ({votes}/{required}명 동의)"
            if action == "COMPLETE"
            else f"[팀 해산 요청 취소] 팀 해산 요청을 취소했어요. ({votes}/{required}명 동의)"
        )
        db.add(TeamMessage(team_id=team.team_id, sender_user_id=user.user_id, content=content))
        db.commit()
        return team_view(db, team, viewer_user_id=user.user_id)

    db.add(TeamActionVote(team_id=team.team_id, user_id=user.user_id, action=action))
    db.flush()
    votes = db.scalar(
        select(func.count())
        .select_from(TeamActionVote)
        .where(TeamActionVote.team_id == team.team_id, TeamActionVote.action == action)
    ) or 0

    if votes >= required:
        ts = now()
        if action == "COMPLETE":
            team.status = "COMPLETED"
            team.completed_at = ts
            team.evaluation_deadline = ts + timedelta(hours=EVALUATION_WINDOW_HOURS)
            team.rematch_status = "NONE"
            content = (
                f"[팀 종료 요청] 프로젝트 종료를 요청했어요. "
                f"({votes}/{required}명 동의 · 팀이 종료되었습니다. 48시간 안에 팀원 평가를 진행해 주세요.)"
            )
        else:
            team.status = "DISBANDED"
            team.disbanded_at = ts
            team.disband_reason = disband_reason
            team.rematch_status = "NONE"
            notify(db, team.proposal_id, member_ids, "TEAM_DISBANDED", team.team_id)
            content = (
                f"[팀 해산 요청] 팀 해산을 요청했어요. "
                f"({votes}/{required}명 동의 · 팀이 해산되었습니다.)"
            )
    else:
        content = (
            f"[팀 종료 요청] 프로젝트 종료를 요청했어요. ({votes}/{required}명 동의)"
            if action == "COMPLETE"
            else f"[팀 해산 요청] 팀 해산을 요청했어요. ({votes}/{required}명 동의)"
        )
    db.add(TeamMessage(team_id=team.team_id, sender_user_id=user.user_id, content=content))
    db.commit()
    return team_view(db, team, viewer_user_id=user.user_id)


@router.post("/teams/{team_id}/complete", response_model=TeamView)
def complete_team(team_id: UUID, db: DB, user: CurrentUser):
    team = _lock_team_for_member(db, team_id, user.user_id)
    if team.status != "ACTIVE":
        raise HTTPException(409, "team_not_active")
    return _toggle_team_action_vote(db, team, user, "COMPLETE")


@router.post("/teams/{team_id}/disband", response_model=TeamView)
def disband_team(team_id: UUID, db: DB, user: CurrentUser, body: TeamDisbandInput | None = None):
    team = _lock_team_for_member(db, team_id, user.user_id)
    if team.status != "ACTIVE":
        raise HTTPException(409, "team_not_active")
    return _toggle_team_action_vote(
        db,
        team,
        user,
        "DISBAND",
        disband_reason=body.reason if body else None,
    )

from uuid import UUID

from fastapi import APIRouter, HTTPException
from sqlalchemy import delete, select, update
from sqlalchemy.dialects.postgresql import insert

from app.auth import CurrentUser
from app.db import DB, now
from app.friends import friend_pair
from app.models import (
    ActiveReservation, Friendship, MatchInvite, MatchMember, MatchRequest, ProposalRequest, SchoolVerification, User,
)
from app.policy import SCHOOL_REGIONS
from app.schemas import InviteView, RequestInput, RequestView, Target, Vote

router = APIRouter(prefix="/v1/match-requests", tags=["Match requests"])


def members_of(db, request_id):
    return db.scalars(
        select(MatchMember.user_id).where(MatchMember.request_id == request_id).order_by(MatchMember.user_id)
    ).all()


def reservations_for(db, request_ids):
    return db.execute(
        select(ActiveReservation.request_id, ActiveReservation.user_id)
        .where(ActiveReservation.request_id.in_(request_ids))
    ).all()


def release_reservations(db, request_ids):
    db.execute(delete(ActiveReservation).where(ActiveReservation.request_id.in_(request_ids)))


def get_request(db, request_id, lock=False):
    request = db.get(MatchRequest, request_id, with_for_update=lock, populate_existing=lock)
    if request is None:
        raise HTTPException(404, "match_request_not_found")
    return request


def require_leader(db, request, user_id):
    if request.requester_user_id == user_id:
        return
    if db.get(MatchMember, (request.request_id, user_id)) is None:
        raise HTTPException(404, "match_request_not_found")
    raise HTTPException(403, "request_leader_required")


def request_view(db, request):
    member_ids = members_of(db, request.request_id)
    proposal_id = db.scalar(
        select(ProposalRequest.proposal_id).where(ProposalRequest.request_id == request.request_id)
    )
    return RequestView(
        **{field: getattr(request, field) for field in (
            "request_id", "requester_user_id", "region_filter", "grade_filter", "keywords",
            "min_team_size", "max_team_size", "status", "requested_at", "failure_reason",
            "department_filter", "role_filter", "min_personal_score", "max_personal_score",
        )},
        member_ids=member_ids, proposal_id=proposal_id,
    )


@router.post("", status_code=201, response_model=RequestView)
def create_request(body: RequestInput, db: DB, user: CurrentUser):
    request = MatchRequest(requester_user_id=user.user_id, **body.model_dump())
    db.add(request)
    db.flush()
    db.add(MatchMember(request_id=request.request_id, user_id=user.user_id))
    db.commit()
    return request_view(db, request)


@router.get("", response_model=list[RequestView])
def list_requests(db: DB, user: CurrentUser):
    rows = db.scalars(
        select(MatchRequest).join(MatchMember, MatchMember.request_id == MatchRequest.request_id)
        .where(MatchMember.user_id == user.user_id)
        .order_by(MatchRequest.requested_at.desc().nulls_first(), MatchRequest.request_id)
    ).all()
    return [request_view(db, request) for request in rows]


@router.get("/invites/incoming", response_model=list[InviteView])
def incoming_invites(db: DB, user: CurrentUser):
    return db.scalars(
        select(MatchInvite).where(MatchInvite.invitee_user_id == user.user_id)
        .order_by(MatchInvite.invited_at.desc(), MatchInvite.request_id)
    ).all()


@router.get("/{request_id}", response_model=RequestView)
def read_request(request_id: UUID, db: DB, user: CurrentUser):
    request = get_request(db, request_id)
    if db.get(MatchMember, (request_id, user.user_id)) is None:
        raise HTTPException(404, "match_request_not_found")
    return request_view(db, request)


@router.get("/{request_id}/invites", response_model=list[InviteView])
def list_invites(request_id: UUID, db: DB, user: CurrentUser):
    request = get_request(db, request_id)
    query = select(MatchInvite).where(MatchInvite.request_id == request_id)
    if request.requester_user_id != user.user_id:
        if db.get(MatchInvite, (request_id, user.user_id)) is None:
            raise HTTPException(404, "match_request_not_found")
        query = query.where(MatchInvite.invitee_user_id == user.user_id)
    return db.scalars(query.order_by(MatchInvite.invited_at, MatchInvite.invitee_user_id)).all()


@router.post("/{request_id}/invites", status_code=201, response_model=InviteView)
def invite_friend(request_id: UUID, body: Target, db: DB, user: CurrentUser):
    request = get_request(db, request_id, lock=True)
    require_leader(db, request, user.user_id)
    if request.status != "DRAFT":
        raise HTTPException(409, "party_locked")
    friendship = db.get(Friendship, friend_pair(user.user_id, body.user_id))
    if friendship is None or friendship.status != "ACCEPTED":
        raise HTTPException(403, "accepted_friendship_required")
    existing = db.get(MatchInvite, (request_id, body.user_id))
    if existing is not None:
        return existing
    if len(members_of(db, request_id)) >= request.max_team_size:
        raise HTTPException(409, "party_full")
    invite = MatchInvite(request_id=request_id, invitee_user_id=body.user_id)
    db.add(invite)
    db.commit()
    return invite


@router.put("/{request_id}/invites/response", response_model=InviteView)
def respond_to_invite(request_id: UUID, body: Vote, db: DB, user: CurrentUser):
    request = get_request(db, request_id, lock=True)
    invite = db.get(MatchInvite, (request_id, user.user_id), populate_existing=True)
    if invite is None:
        raise HTTPException(404, "invite_not_found")
    if invite.status == body.status:
        return invite
    if request.status != "DRAFT" or invite.status != "PENDING":
        raise HTTPException(409, "invite_closed")
    if body.status == "ACCEPTED":
        if len(members_of(db, request_id)) >= request.max_team_size:
            raise HTTPException(409, "party_full")
        db.add(MatchMember(request_id=request_id, user_id=user.user_id))
    invite.status = body.status
    invite.responded_at = now()
    db.commit()
    return invite


def close_pending_invites(db, request_id):
    db.execute(
        update(MatchInvite).where(MatchInvite.request_id == request_id, MatchInvite.status == "PENDING")
        .values(status="CLOSED")
    )


@router.post("/{request_id}/submit", status_code=202, response_model=RequestView)
def submit(request_id: UUID, db: DB, user: CurrentUser):
    request = get_request(db, request_id, lock=True)
    require_leader(db, request, user.user_id)
    if request.status in {"QUEUED", "PROCESSING", "PROPOSED"}:
        return request_view(db, request)
    if request.status != "DRAFT":
        raise HTTPException(409, "request_not_draft")
    member_ids = members_of(db, request_id)
    participants = db.scalars(
        select(User).where(User.user_id.in_(member_ids)).order_by(User.user_id)
        .with_for_update().execution_options(populate_existing=True)
    ).all()
    if any(member.school not in SCHOOL_REGIONS or member.grade is None for member in participants):
        raise HTTPException(422, "party_profiles_incomplete")
    # Only a school approved by a reviewer counts; a school typed into the profile is not proof.
    verified = set(db.execute(
        select(SchoolVerification.user_id, SchoolVerification.school).where(
            SchoolVerification.user_id.in_(member_ids), SchoolVerification.status == "APPROVED",
        )
    ).tuples())
    if any((member.user_id, member.school) not in verified for member in participants):
        raise HTTPException(422, "party_school_unverified")
    # Insert in user ID order so overlapping submissions acquire unique keys in the same order.
    reserved_ids = db.scalars(
        insert(ActiveReservation)
        .values([{"user_id": uid, "request_id": request_id} for uid in member_ids])
        .on_conflict_do_nothing(index_elements=[ActiveReservation.user_id])
        .returning(ActiveReservation.user_id)
    ).all()
    if len(reserved_ids) != len(member_ids):
        db.rollback()
        raise HTTPException(409, "active_request_exists")
    request.status = "QUEUED"
    request.requested_at = now()
    request.next_attempt_at = request.requested_at
    close_pending_invites(db, request_id)
    db.commit()
    return request_view(db, request)


@router.post("/{request_id}/cancel", response_model=RequestView)
def cancel(request_id: UUID, db: DB, user: CurrentUser):
    request = get_request(db, request_id, lock=True)
    require_leader(db, request, user.user_id)
    if request.status == "CANCELLED":
        return request_view(db, request)
    if request.status not in {"DRAFT", "QUEUED"}:
        raise HTTPException(409, "request_cannot_be_cancelled")
    request.status = "CANCELLED"
    request.failure_reason = None
    request.next_attempt_at = None
    close_pending_invites(db, request_id)
    release_reservations(db, [request_id])
    db.commit()
    return request_view(db, request)

from uuid import UUID

from fastapi import APIRouter, HTTPException
from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert

from app.auth import CurrentUser
from app.db import DB, now
from app.local_model import public_project, sanitize
from app.models import MatchMember, MatchProposal, MatchRequest, Notification, PortfolioItem
from app.models import ProposalRequest, Team, TeamActionVote, TeamMember, User
from app.requests import release_reservations
from app.schemas import NotificationView, ProposalView, TeamView, Vote

router = APIRouter(prefix="/v1", tags=["Proposals and teams"])
FINAL_NOTIFICATION = {
    "CONFIRMED": "TEAM_CONFIRMED", "EXPIRED": "PROPOSAL_EXPIRED", "REJECTED": "PROPOSAL_REJECTED"
}


def proposal_parties(db, proposal_id):
    return db.execute(
        select(ProposalRequest, MatchRequest)
        .join(MatchRequest, MatchRequest.request_id == ProposalRequest.request_id)
        .where(ProposalRequest.proposal_id == proposal_id)
        .order_by(MatchRequest.requested_at, MatchRequest.request_id)
    ).all()


def participants_by_request(db, request_ids):
    groups = {request_id: [] for request_id in request_ids}
    rows = db.execute(
        select(MatchMember.request_id, User)
        .join(User, User.user_id == MatchMember.user_id)
        .where(MatchMember.request_id.in_(request_ids))
        .order_by(MatchMember.request_id, User.user_id)
    )
    for request_id, member in rows:
        groups[request_id].append(member)
    return groups


def notify(db, proposal_id, user_ids, kind, team_id=None):
    db.execute(
        insert(Notification).values([
            {"user_id": user_id, "proposal_id": proposal_id, "kind": kind, "team_id": team_id}
            for user_id in sorted(set(user_ids))
        ]).on_conflict_do_nothing(
            index_elements=[Notification.user_id, Notification.proposal_id, Notification.kind]
        )
    )


def finish_proposal(db, proposal, parties, status, timestamp):
    """Caller holds the proposal lock. Keep every final write in its transaction."""
    requests = [request for _, request in parties]
    request_ids = [request.request_id for request in requests]
    participants = participants_by_request(db, request_ids)
    user_ids = sorted({member.user_id for group in participants.values() for member in group})
    team = None
    if status == "CONFIRMED":
        keywords = set.intersection(*(set(request.keywords) for request in requests))
        team = Team(
            proposal_id=proposal.proposal_id,
            keywords=sorted(keywords),
            confirmed_at=timestamp,
            capacity=max(len(user_ids), 2),
        )
        db.add(team)
        db.flush()
        db.add_all([
            TeamMember(team_id=team.team_id, user_id=user_id, joined_at=timestamp) for user_id in user_ids
        ])
    proposal.status = status
    for request in requests:
        request.status = status
    release_reservations(db, request_ids)
    notify(db, proposal.proposal_id, user_ids, FINAL_NOTIFICATION[status], team.team_id if team else None)


def expire_locked(db, proposal, parties, timestamp):
    if proposal.status == "PENDING" and proposal.expires_at <= timestamp:
        finish_proposal(db, proposal, parties, "EXPIRED", timestamp)
        return True
    return False


def find_my_party(parties, groups, user_id):
    for ballot, request in parties:
        if any(member.user_id == user_id for member in groups[request.request_id]):
            return ballot, request
    raise HTTPException(404, "proposal_not_found")


def projects_by_user(db, user_ids):
    projects = {uid: [] for uid in user_ids}
    rows = db.execute(
        select(PortfolioItem.user_id, PortfolioItem.normalized_text)
        .where(PortfolioItem.user_id.in_(user_ids), PortfolioItem.normalized_text.is_not(None))
        .order_by(PortfolioItem.updated_at.desc(), PortfolioItem.item_id)
    )
    for user_id, normalized in rows:
        projects[user_id].append(normalized)
    return projects


def proposal_view(db, proposal, parties, groups, user_id, timestamp):
    ballot, request = find_my_party(parties, groups, user_id)
    team_id = db.scalar(select(Team.team_id).where(Team.proposal_id == proposal.proposal_id))
    projects = projects_by_user(db, {member.user_id for group in groups.values() for member in group})
    return ProposalView(
        proposal_id=proposal.proposal_id, status=proposal.status, proposed_at=proposal.proposed_at,
        expires_at=proposal.expires_at, reason=proposal.reason, team_id=team_id, my_request_id=request.request_id,
        can_respond=(
            request.requester_user_id == user_id and proposal.status == "PENDING"
            and ballot.response_status == "PENDING" and timestamp < proposal.expires_at
        ),
        parties=[
            {
                "response_status": vote.response_status, "responded_at": vote.responded_at,
                "members": [
                    {
                        "name": member.name, "department": sanitize(member.department or "", 100) or None,
                        "projects": [public_project(project) for project in projects[member.user_id][:5]],
                    }
                    for member in groups[party.request_id]
                ],
            }
            for vote, party in parties
        ],
    )


def load_proposal(db, proposal_id, user_id):
    # Check access before obtaining a row lock, then load live state after acquiring it.
    member = db.scalar(
        select(MatchMember.user_id)
        .join(ProposalRequest, ProposalRequest.request_id == MatchMember.request_id)
        .where(ProposalRequest.proposal_id == proposal_id, MatchMember.user_id == user_id)
        .limit(1)
    )
    if member is None:
        raise HTTPException(404, "proposal_not_found")
    proposal = db.get(MatchProposal, proposal_id, with_for_update=True, populate_existing=True)
    parties = proposal_parties(db, proposal_id)
    groups = participants_by_request(db, [request.request_id for _, request in parties])
    return proposal, parties, groups


@router.get("/match-proposals/{proposal_id}", response_model=ProposalView)
def read_proposal(proposal_id: UUID, db: DB, user: CurrentUser):
    proposal, parties, groups = load_proposal(db, proposal_id, user.user_id)
    timestamp = now()
    if expire_locked(db, proposal, parties, timestamp):
        db.commit()
    return proposal_view(db, proposal, parties, groups, user.user_id, timestamp)


@router.put("/match-proposals/{proposal_id}/response", response_model=ProposalView)
def respond_to_proposal(proposal_id: UUID, body: Vote, db: DB, user: CurrentUser):
    proposal, parties, groups = load_proposal(db, proposal_id, user.user_id)
    ballot, request = find_my_party(parties, groups, user.user_id)
    if request.requester_user_id != user.user_id:
        raise HTTPException(403, "request_leader_required")
    timestamp = now()

    if expire_locked(db, proposal, parties, timestamp):
        db.commit()
    if ballot.response_status == body.status:
        return proposal_view(db, proposal, parties, groups, user.user_id, timestamp)
    if proposal.status != "PENDING" or ballot.response_status != "PENDING":
        raise HTTPException(409, "proposal_expired" if proposal.status == "EXPIRED" else "response_closed")

    ballot.response_status = body.status
    ballot.responded_at = timestamp
    if body.status == "REJECTED":
        finish_proposal(db, proposal, parties, "REJECTED", timestamp)
    elif all(vote.response_status == "ACCEPTED" for vote, _ in parties):
        finish_proposal(db, proposal, parties, "CONFIRMED", timestamp)

    db.commit()
    return proposal_view(db, proposal, parties, groups, user.user_id, timestamp)


def required_team_action_votes(member_count: int) -> int:
    if member_count <= 1:
        return max(member_count, 1)
    if member_count == 2:
        return 2
    return (member_count + 1) // 2


def team_view(db, team, viewer_user_id: UUID | None = None):
    members = db.execute(
        select(User.user_id, User.name, TeamMember.joined_at).join(TeamMember, TeamMember.user_id == User.user_id)
        .where(TeamMember.team_id == team.team_id).order_by(User.user_id)
    ).all()
    votes = db.execute(
        select(TeamActionVote.user_id, TeamActionVote.action)
        .where(TeamActionVote.team_id == team.team_id)
    ).all()
    complete_votes = sum(1 for _, action in votes if action == "COMPLETE")
    disband_votes = sum(1 for _, action in votes if action == "DISBAND")
    my_votes = sorted(action for uid, action in votes if uid == viewer_user_id)
    return TeamView(
        team_id=team.team_id,
        proposal_id=team.proposal_id,
        keywords=team.keywords,
        confirmed_at=team.confirmed_at,
        status=team.status,
        capacity=team.capacity,
        vacant_roles=list(team.vacant_roles or []),
        rematch_status=team.rematch_status,
        completed_at=team.completed_at,
        evaluation_deadline=team.evaluation_deadline,
        disbanded_at=team.disbanded_at,
        complete_vote_count=complete_votes,
        disband_vote_count=disband_votes,
        required_vote_count=required_team_action_votes(len(members)),
        my_votes=my_votes,
        members=[row._mapping for row in members],
    )


@router.get("/teams", response_model=list[TeamView])
def teams(db: DB, user: CurrentUser):
    rows = db.scalars(
        select(Team).join(TeamMember, TeamMember.team_id == Team.team_id)
        .where(TeamMember.user_id == user.user_id)
        .order_by(Team.confirmed_at.desc(), Team.team_id)
    ).all()
    return [team_view(db, team, viewer_user_id=user.user_id) for team in rows]


@router.get("/teams/{team_id}", response_model=TeamView)
def read_team(team_id: UUID, db: DB, user: CurrentUser):
    if db.get(TeamMember, (team_id, user.user_id)) is None:
        raise HTTPException(404, "team_not_found")
    return team_view(db, db.get(Team, team_id), viewer_user_id=user.user_id)


@router.get("/notifications", response_model=list[NotificationView])
def notifications(db: DB, user: CurrentUser):
    return db.scalars(
        select(Notification).where(Notification.user_id == user.user_id)
        .order_by(Notification.created_at.desc(), Notification.notification_id)
    ).all()

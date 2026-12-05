from datetime import datetime, timezone
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, HTTPException, Query
from pydantic import BaseModel, ConfigDict, StringConstraints
from sqlalchemy import select

from app.auth import CurrentUser
from app.db import DB, now
from app.models import MatchMember, MatchProposal, ProposalMessage, ProposalRequest
from app.models import Team, TeamMember, TeamMessage, User

router = APIRouter(prefix="/v1", tags=["Messages"])


class MessageInput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    content: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)]


class MessageView(BaseModel):
    message_id: UUID
    sender_user_id: UUID
    sender_name: str
    content: str
    created_at: datetime


def require_proposal_participant(db: DB, proposal_id: UUID, user_id: UUID) -> None:
    if db.get(MatchProposal, proposal_id) is None:
        raise HTTPException(404, "proposal_not_found")
    participant = db.scalar(
        select(MatchMember.user_id)
        .join(ProposalRequest, ProposalRequest.request_id == MatchMember.request_id)
        .where(ProposalRequest.proposal_id == proposal_id, MatchMember.user_id == user_id)
        .limit(1)
    )
    if participant is None:
        raise HTTPException(403, "proposal_access_denied")


def require_team_member(db: DB, team_id: UUID, user_id: UUID) -> None:
    if db.get(Team, team_id) is None:
        raise HTTPException(404, "team_not_found")
    if db.get(TeamMember, (team_id, user_id)) is None:
        raise HTTPException(403, "team_access_denied")


def list_messages(db, model, conversation, after, limit):
    statement = (
        select(model.message_id, model.sender_user_id, User.name.label("sender_name"),
               model.content, model.created_at)
        .join(User, User.user_id == model.sender_user_id)
        .where(conversation)
        .order_by(model.created_at, model.message_id)
        .limit(limit)
    )
    if after is not None:
        if after.utcoffset() is None:
            after = after.replace(tzinfo=timezone.utc)
        statement = statement.where(model.created_at > after)
    return db.execute(statement).mappings().all()


def save_message(db: DB, message: ProposalMessage | TeamMessage, sender_name: str) -> MessageView:
    db.add(message)
    db.flush()
    view = MessageView(
        message_id=message.message_id, sender_user_id=message.sender_user_id,
        sender_name=sender_name, content=message.content, created_at=message.created_at,
    )
    db.commit()
    return view


@router.get("/match-proposals/{proposal_id}/messages", response_model=list[MessageView])
def proposal_messages(
    proposal_id: UUID, db: DB, user: CurrentUser,
    after: datetime | None = None, limit: int = Query(default=50, ge=1, le=200),
):
    require_proposal_participant(db, proposal_id, user.user_id)
    return list_messages(db, ProposalMessage, ProposalMessage.proposal_id == proposal_id, after, limit)


@router.post("/match-proposals/{proposal_id}/messages", status_code=201, response_model=MessageView)
def send_proposal_message(proposal_id: UUID, body: MessageInput, db: DB, user: CurrentUser):
    require_proposal_participant(db, proposal_id, user.user_id)
    # Use the same row lock as proposal voting and expiry before accepting a write.
    proposal = db.get(MatchProposal, proposal_id, with_for_update=True, populate_existing=True)
    if proposal is None:
        raise HTTPException(404, "proposal_not_found")
    timestamp = now()
    if proposal.status != "PENDING" or proposal.expires_at <= timestamp:
        raise HTTPException(409, "proposal_not_active")
    return save_message(
        db, ProposalMessage(proposal_id=proposal_id, sender_user_id=user.user_id,
                            content=body.content, created_at=timestamp), user.name,
    )


@router.get("/teams/{team_id}/messages", response_model=list[MessageView])
def team_messages(
    team_id: UUID, db: DB, user: CurrentUser,
    after: datetime | None = None, limit: int = Query(default=50, ge=1, le=200),
):
    require_team_member(db, team_id, user.user_id)
    return list_messages(db, TeamMessage, TeamMessage.team_id == team_id, after, limit)


@router.post("/teams/{team_id}/messages", status_code=201, response_model=MessageView)
def send_team_message(team_id: UUID, body: MessageInput, db: DB, user: CurrentUser):
    require_team_member(db, team_id, user.user_id)
    return save_message(db, TeamMessage(team_id=team_id, sender_user_id=user.user_id, content=body.content), user.name)

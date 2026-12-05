from uuid import UUID

from fastapi import APIRouter, HTTPException
from sqlalchemy import or_, select
from sqlalchemy.dialects.postgresql import insert

from app.auth import CurrentUser
from app.db import DB, now
from app.models import Friendship, User
from app.schemas import FriendshipView, PublicProfile, Target, Vote

router = APIRouter(prefix="/v1", tags=["Friends"])


def friend_pair(first, second):
    return tuple(sorted((first, second)))


@router.get("/users/by-friend-code/{code}", response_model=PublicProfile)
def by_code(code: str, db: DB, user: CurrentUser):
    target = db.scalar(select(User).where(User.friend_code == code.strip().lower()))
    if target is None:
        raise HTTPException(404, "friend_code_not_found")
    return target


@router.get("/friendships", response_model=list[FriendshipView])
def list_friends(db: DB, user: CurrentUser):
    return db.scalars(
        select(Friendship).where(or_(Friendship.user_a_id == user.user_id, Friendship.user_b_id == user.user_id))
        .order_by(Friendship.updated_at.desc(), Friendship.user_a_id, Friendship.user_b_id)
    ).all()


@router.post("/friendships", response_model=FriendshipView)
def send_request(body: Target, db: DB, user: CurrentUser):
    if user.user_id == body.user_id:
        raise HTTPException(422, "cannot_add_self")
    if db.get(User, body.user_id) is None:
        raise HTTPException(404, "user_not_found")
    low, high = friend_pair(user.user_id, body.user_id)
    db.execute(
        insert(Friendship).values(user_a_id=low, user_b_id=high, requester_user_id=user.user_id)
        .on_conflict_do_nothing(index_elements=[Friendship.user_a_id, Friendship.user_b_id])
    )
    result = db.get(Friendship, (low, high))
    db.commit()
    return result


@router.put("/friendships/{other_user_id}/response", response_model=FriendshipView)
def respond(other_user_id: UUID, body: Vote, db: DB, user: CurrentUser):
    friendship = db.get(Friendship, friend_pair(user.user_id, other_user_id), with_for_update=True)
    if friendship is None:
        raise HTTPException(404, "friendship_not_found")
    if friendship.requester_user_id == user.user_id:
        raise HTTPException(403, "friend_request_recipient_required")
    if friendship.status == body.status:
        return friendship
    if friendship.status != "PENDING":
        raise HTTPException(409, "friendship_already_answered")
    friendship.status = body.status
    friendship.updated_at = now()
    db.commit()
    return friendship

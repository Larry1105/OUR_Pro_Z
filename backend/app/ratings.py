from uuid import UUID

from fastapi import APIRouter, HTTPException
from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert

from app.auth import CurrentUser
from app.db import DB, now
from app.models import Team, TeamMember, TeamRating
from app.schemas import TeamRatingInput, TeamRatingView
from app.scoring import is_team_evaluation_complete, settle_team_evaluations

router = APIRouter(prefix="/v1/teams/{team_id}/ratings", tags=["Team ratings"])
TEAM_ACCESS_ERRORS = {
    403: {"description": "Team membership required"},
    404: {"description": "Team not found"},
}


def require_team_member(db, team_id, user_id):
    if db.get(Team, team_id) is None:
        raise HTTPException(404, "team_not_found")
    if db.get(TeamMember, (team_id, user_id)) is None:
        raise HTTPException(403, "team_membership_required")


@router.get("", response_model=list[TeamRatingView], responses=TEAM_ACCESS_ERRORS)
def ratings(team_id: UUID, db: DB, user: CurrentUser):
    require_team_member(db, team_id, user.user_id)
    return db.scalars(
        select(TeamRating).where(TeamRating.team_id == team_id, TeamRating.rater_user_id == user.user_id)
        .order_by(TeamRating.created_at.desc(), TeamRating.rating_id)
    ).all()


@router.post(
    "", status_code=201, response_model=TeamRatingView,
    responses={
        **TEAM_ACCESS_ERRORS,
        409: {"description": "Team not completed, evaluation deadline passed, or rating already submitted"},
    },
)
def add_rating(team_id: UUID, body: TeamRatingInput, db: DB, user: CurrentUser):
    team = db.get(Team, team_id, with_for_update=True)
    if team is None:
        raise HTTPException(404, "team_not_found")
    if db.get(TeamMember, (team_id, user.user_id)) is None:
        raise HTTPException(403, "team_membership_required")
    if team.status != "COMPLETED":
        raise HTTPException(409, "team_not_completed")
    ts = now()
    if team.evaluation_deadline is not None and ts > team.evaluation_deadline:
        raise HTTPException(409, "evaluation_deadline_passed")
    if body.ratee_user_id == user.user_id:
        raise HTTPException(422, "self_rating_forbidden")
    if db.get(TeamMember, (team_id, body.ratee_user_id)) is None:
        raise HTTPException(422, "ratee_not_team_member")

    rating = db.scalar(
        insert(TeamRating).values(team_id=team_id, rater_user_id=user.user_id, **body.model_dump())
        .on_conflict_do_nothing(constraint="uq_team_rating_users").returning(TeamRating)
    )
    if rating is None:
        raise HTTPException(409, "rating_already_submitted")
    db.flush()
    if team.evaluations_settled_at is None and is_team_evaluation_complete(db, team_id):
        settle_team_evaluations(db, team, reference_time=ts)
    db.commit()
    return rating

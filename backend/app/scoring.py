from collections import defaultdict
from collections.abc import Iterable
from decimal import ROUND_HALF_UP, Decimal
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.db import now
from app.models import PortfolioItem, PortfolioSummary, TeamRating, User, UserCertification

BASE_SCORE = 50.0
TEAM_SCORE_DELTAS = {5: 3.0, 4: 2.0, 3: 0.0, 2: -2.0, 1: -4.0}


def calculate_scores(
    bio: str | None,
    portfolio_item_count: int,
    certification_scores: Iterable[float],
    ratings: Iterable[tuple[UUID, int]],
) -> tuple[float, float | None]:
    """Return the personal score and mean of individual ratings."""
    bio_bonus = 5.0 if len((bio or "").strip()) >= 500 else 0.0
    portfolio_bonus = min(20.0, portfolio_item_count * 2.0)
    cert_bonus = min(10.0, sum(certification_scores))

    ratings_by_team = defaultdict(list)
    rating_total = rating_count = 0
    for team_id, score in ratings:
        ratings_by_team[team_id].append(score)
        rating_total += score
        rating_count += 1
    peer_rating = round(rating_total / rating_count, 2) if rating_count else None

    raw_peer_delta = 0.0
    for scores in ratings_by_team.values():
        average = Decimal(sum(scores)) / len(scores)
        team_score = int(average.quantize(Decimal("1"), rounding=ROUND_HALF_UP))
        raw_peer_delta += TEAM_SCORE_DELTAS[team_score]
    peer_delta = min(10.0, raw_peer_delta)

    total = round(BASE_SCORE + bio_bonus + portfolio_bonus + cert_bonus + peer_delta, 2)
    personal_score = max(0.0, min(100.0, total))
    return personal_score, peer_rating


def recalculate_user_scores(db: Session, user_id: UUID) -> PortfolioSummary:
    # Flush the caller's activity changes and serialize recalculations before reading their inputs.
    db.flush()
    summary = db.get(PortfolioSummary, user_id, with_for_update=True, populate_existing=True)
    if summary is None:
        db.execute(
            insert(PortfolioSummary).values(user_id=user_id)
            .on_conflict_do_nothing(index_elements=[PortfolioSummary.user_id])
        )
        summary = db.get(PortfolioSummary, user_id, with_for_update=True, populate_existing=True)

    bio = db.scalar(select(User.bio).where(User.user_id == user_id))
    portfolio_item_count = db.scalar(
        select(func.count()).select_from(PortfolioItem).where(PortfolioItem.user_id == user_id)
    )
    certification_scores = db.scalars(
        select(UserCertification.difficulty_score).where(UserCertification.user_id == user_id)
    ).all()
    ratings = db.execute(
        select(TeamRating.team_id, TeamRating.score).where(TeamRating.ratee_user_id == user_id)
    ).tuples()
    summary.personal_score, summary.peer_rating = calculate_scores(
        bio, portfolio_item_count, certification_scores, ratings,
    )
    summary.score_updated_at = now()
    return summary

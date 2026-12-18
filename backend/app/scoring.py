import calendar
from collections import defaultdict
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import datetime
from decimal import ROUND_HALF_UP, Decimal
import hashlib
from uuid import UUID

from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.db import now
from app.models import PortfolioItem, PortfolioSummary, PortfolioUpdateEvent, Team, TeamMember, TeamRating, User, UserCertification

BASE_SCORE = 50.0
V2_BASE_SCORE = 45.0
INACTIVITY_PENALTY_POINTS = 6.0
INACTIVITY_MONTHS = 6
TEAM_SCORE_DELTAS = {5: 3.0, 4: 2.0, 3: 0.0, 2: -2.0, 1: -4.0}
SMALL_SAMPLE_PENALTY_MULTIPLIERS = {1: 0.25, 2: 0.5}


@dataclass(frozen=True)
class ScoreBreakdownData:
    score_version: int
    base_score: float
    inactivity_penalty: float
    onboarding_bio_bonus: float
    onboarding_bio_cap: float
    onboarding_project_bonus: float
    onboarding_project_cap: float
    project_bonus: float
    project_cap: float
    portfolio_update_bonus: float
    portfolio_update_cap: float
    certification_bonus: float
    certification_cap: float
    peer_delta: float
    peer_bonus_cap: float
    total_score: float
    peer_rating: float | None


def add_months(dt: datetime, months: int) -> datetime:
    month_index = dt.month - 1 + months
    year = dt.year + month_index // 12
    month = month_index % 12 + 1
    day = min(dt.day, calendar.monthrange(year, month)[1])
    return dt.replace(year=year, month=month, day=day)


def portfolio_content_fingerprint(title: str, raw_text: str, source_file_ref: str | None = None) -> str:
    normalized = "\x1f".join([
        " ".join(title.strip().split()).casefold(),
        " ".join(raw_text.strip().split()).casefold(),
        (source_file_ref or "").strip(),
    ])
    return hashlib.sha256(normalized.encode("utf-8")).hexdigest()


def _team_representative_score(scores: list[int]) -> int:
    count = len(scores)
    if count >= 3:
        ordered = sorted(scores)
        mid = count // 2
        if count % 2 == 1:
            representative = Decimal(ordered[mid])
        else:
            representative = (Decimal(ordered[mid - 1]) + Decimal(ordered[mid])) / Decimal(2)
    else:
        representative = Decimal(sum(scores)) / Decimal(count)
    return int(representative.quantize(Decimal("1"), rounding=ROUND_HALF_UP))


def _team_peer_delta(scores: list[int]) -> float:
    team_score = _team_representative_score(scores)
    delta = TEAM_SCORE_DELTAS[team_score]
    if delta < 0 and len(scores) in SMALL_SAMPLE_PENALTY_MULTIPLIERS:
        delta *= SMALL_SAMPLE_PENALTY_MULTIPLIERS[len(scores)]
    return delta


def _calculate_peer_scores(ratings: Iterable[tuple[UUID, int]]) -> tuple[float, float | None]:
    ratings_by_team = defaultdict(list)
    rating_total = rating_count = 0
    for team_id, score in ratings:
        ratings_by_team[team_id].append(score)
        rating_total += score
        rating_count += 1
    peer_rating = round(rating_total / rating_count, 2) if rating_count else None

    raw_peer_delta = sum(_team_peer_delta(scores) for scores in ratings_by_team.values())
    peer_delta = min(10.0, raw_peer_delta)
    return peer_delta, peer_rating


def calculate_scores(
    bio: str | None,
    portfolio_item_count: int,
    certification_scores: Iterable[float],
    ratings: Iterable[tuple[UUID, int]],
) -> tuple[float, float | None]:
    """Return the legacy (v1) personal score and mean of individual ratings."""
    bio_bonus = 5.0 if len((bio or "").strip()) >= 500 else 0.0
    portfolio_bonus = min(20.0, portfolio_item_count * 2.0)
    cert_bonus = min(10.0, sum(certification_scores))
    peer_delta, peer_rating = _calculate_peer_scores(ratings)

    total = round(BASE_SCORE + bio_bonus + portfolio_bonus + cert_bonus + peer_delta, 2)
    personal_score = max(0.0, min(100.0, total))
    return personal_score, peer_rating


def calculate_v1_breakdown(
    bio: str | None,
    portfolio_item_count: int,
    certification_scores: Iterable[float],
    ratings: Iterable[tuple[UUID, int]],
) -> ScoreBreakdownData:
    bio_bonus = 5.0 if len((bio or "").strip()) >= 500 else 0.0
    portfolio_bonus = min(20.0, max(0, portfolio_item_count) * 2.0)
    cert_bonus = min(10.0, sum(certification_scores))
    peer_delta, peer_rating = _calculate_peer_scores(ratings)
    total = round(BASE_SCORE + bio_bonus + portfolio_bonus + cert_bonus + peer_delta, 2)
    personal_score = max(0.0, min(100.0, total))
    return ScoreBreakdownData(
        score_version=1,
        base_score=BASE_SCORE,
        inactivity_penalty=0.0,
        onboarding_bio_bonus=bio_bonus,
        onboarding_bio_cap=5.0,
        onboarding_project_bonus=0.0,
        onboarding_project_cap=0.0,
        project_bonus=portfolio_bonus,
        project_cap=20.0,
        portfolio_update_bonus=0.0,
        portfolio_update_cap=0.0,
        certification_bonus=round(cert_bonus, 2),
        certification_cap=10.0,
        peer_delta=round(peer_delta, 2),
        peer_bonus_cap=10.0,
        total_score=personal_score,
        peer_rating=peer_rating,
    )


def calculate_v2_scores(
    *,
    onboarding_bio_bonus: float,
    onboarding_project_count: int,
    post_project_count: int,
    portfolio_update_count: int,
    certification_scores: Iterable[float],
    ratings: Iterable[tuple[UUID, int]],
    inactivity_penalty_applied: bool = False,
    last_active_at: datetime | None = None,
    reference_time: datetime | None = None,
) -> ScoreBreakdownData:
    """Return the v2 personal score breakdown and mean of individual ratings."""
    inactivity_reached = inactivity_penalty_applied or (
        last_active_at is not None
        and reference_time is not None
        and reference_time >= add_months(last_active_at, INACTIVITY_MONTHS)
    )
    inactivity_penalty = INACTIVITY_PENALTY_POINTS if inactivity_reached else 0.0

    bio_bonus = min(5.0, max(0.0, float(onboarding_bio_bonus)))
    onboarding_project_bonus = min(10.0, max(0, onboarding_project_count) * 2.0)
    project_cap = 20.0 - onboarding_project_bonus
    project_bonus = min(project_cap, max(0, post_project_count) * 2.0)
    portfolio_update_cap = 10.0 if bio_bonus >= 5.0 else 15.0
    portfolio_update_bonus = min(portfolio_update_cap, max(0, portfolio_update_count) * 1.0)
    cert_bonus = min(10.0, sum(certification_scores))
    peer_delta, peer_rating = _calculate_peer_scores(ratings)

    total = round(
        V2_BASE_SCORE
        - inactivity_penalty
        + bio_bonus
        + onboarding_project_bonus
        + project_bonus
        + portfolio_update_bonus
        + cert_bonus
        + peer_delta,
        2,
    )
    personal_score = max(0.0, min(100.0, total))
    return ScoreBreakdownData(
        score_version=2,
        base_score=V2_BASE_SCORE,
        inactivity_penalty=inactivity_penalty,
        onboarding_bio_bonus=bio_bonus,
        onboarding_bio_cap=5.0,
        onboarding_project_bonus=onboarding_project_bonus,
        onboarding_project_cap=10.0,
        project_bonus=project_bonus,
        project_cap=project_cap,
        portfolio_update_bonus=portfolio_update_bonus,
        portfolio_update_cap=portfolio_update_cap,
        certification_bonus=round(cert_bonus, 2),
        certification_cap=10.0,
        peer_delta=round(peer_delta, 2),
        peer_bonus_cap=10.0,
        total_score=personal_score,
        peer_rating=peer_rating,
    )


def compute_user_score_breakdown(
    db: Session,
    user: User,
    reference_time: datetime | None = None,
) -> ScoreBreakdownData:
    ref_time = reference_time or now()
    certification_scores = db.scalars(
        select(UserCertification.difficulty_score).where(UserCertification.user_id == user.user_id)
    ).all()
    ratings = db.execute(
        select(TeamRating.team_id, TeamRating.score)
        .join(Team, Team.team_id == TeamRating.team_id)
        .where(
            TeamRating.ratee_user_id == user.user_id,
            Team.status == "COMPLETED",
            (
                Team.evaluations_settled_at.is_not(None)
                | (Team.evaluation_deadline.is_not(None) & (Team.evaluation_deadline <= ref_time))
            ),
        )
    ).tuples()

    if user.score_version == 2:
        portfolio_rows = db.execute(
            select(
                PortfolioItem.item_id,
                PortfolioItem.created_during_onboarding,
                PortfolioItem.content_fingerprint,
            ).where(PortfolioItem.user_id == user.user_id)
        ).all()
        onboarding_keys: set[str] = set()
        post_keys: set[str] = set()
        for item_id, during_onboarding, fingerprint in portfolio_rows:
            key = fingerprint or str(item_id)
            if during_onboarding:
                onboarding_keys.add(key)
            else:
                post_keys.add(key)
        post_keys -= onboarding_keys

        update_count = db.scalar(
            select(func.count())
            .select_from(PortfolioUpdateEvent)
            .where(PortfolioUpdateEvent.user_id == user.user_id)
        ) or 0

        return calculate_v2_scores(
            onboarding_bio_bonus=user.onboarding_bio_bonus,
            onboarding_project_count=len(onboarding_keys),
            post_project_count=len(post_keys),
            portfolio_update_count=int(update_count),
            certification_scores=certification_scores,
            ratings=ratings,
            inactivity_penalty_applied=user.inactivity_penalty_applied,
            last_active_at=user.last_active_at,
            reference_time=ref_time,
        )

    portfolio_item_count = db.scalar(
        select(func.count()).select_from(PortfolioItem).where(PortfolioItem.user_id == user.user_id)
    ) or 0
    return calculate_v1_breakdown(
        user.bio,
        int(portfolio_item_count),
        certification_scores,
        ratings,
    )


def recalculate_user_scores(
    db: Session,
    user_id: UUID,
    reference_time: datetime | None = None,
) -> PortfolioSummary:
    # Flush the caller's activity changes and serialize recalculations before reading their inputs.
    db.flush()
    ref_time = reference_time or now()
    summary = db.get(PortfolioSummary, user_id, with_for_update=True, populate_existing=True)
    if summary is None:
        db.execute(
            insert(PortfolioSummary).values(user_id=user_id)
            .on_conflict_do_nothing(index_elements=[PortfolioSummary.user_id])
        )
        summary = db.get(PortfolioSummary, user_id, with_for_update=True, populate_existing=True)

    user = db.get(User, user_id, populate_existing=True)
    if user is None:
        return summary

    breakdown = compute_user_score_breakdown(db, user, reference_time=ref_time)
    if user.score_version == 2 and breakdown.inactivity_penalty > 0 and not user.inactivity_penalty_applied:
        user.inactivity_penalty_applied = True
    summary.personal_score = breakdown.total_score
    summary.peer_rating = breakdown.peer_rating
    summary.score_updated_at = ref_time
    return summary


def is_team_evaluation_complete(db: Session, team_id: UUID) -> bool:
    member_ids = set(
        db.scalars(select(TeamMember.user_id).where(TeamMember.team_id == team_id)).all()
    )
    if len(member_ids) < 2:
        return False
    expected_pairs = len(member_ids) * (len(member_ids) - 1)
    submitted_pairs = db.scalar(
        select(func.count())
        .select_from(TeamRating)
        .where(
            TeamRating.team_id == team_id,
            TeamRating.rater_user_id.in_(member_ids),
            TeamRating.ratee_user_id.in_(member_ids),
        )
    ) or 0
    return int(submitted_pairs) >= expected_pairs


def settle_team_evaluations(
    db: Session,
    team: Team,
    reference_time: datetime | None = None,
) -> bool:
    if team.status != "COMPLETED" or team.evaluations_settled_at is not None:
        return False
    ref_time = reference_time or now()
    team.evaluations_settled_at = ref_time
    db.flush()
    member_ids = db.scalars(
        select(TeamMember.user_id)
        .where(TeamMember.team_id == team.team_id)
        .order_by(TeamMember.user_id)
    ).all()
    for member_id in member_ids:
        recalculate_user_scores(db, member_id, reference_time=ref_time)
    return True


def settle_expired_team_evaluations(
    db: Session,
    *,
    user_id: UUID | None = None,
    reference_time: datetime | None = None,
) -> int:
    ref_time = reference_time or now()
    query = select(Team).where(
        Team.status == "COMPLETED",
        Team.evaluations_settled_at.is_(None),
        Team.evaluation_deadline.is_not(None),
        Team.evaluation_deadline <= ref_time,
    )
    if user_id is not None:
        query = query.where(
            Team.team_id.in_(
                select(TeamMember.team_id).where(TeamMember.user_id == user_id)
            )
        )
    teams = db.scalars(
        query.order_by(Team.evaluation_deadline, Team.team_id)
        .limit(32)
        .with_for_update(skip_locked=True)
    ).all()
    settled = 0
    for team in teams:
        if settle_team_evaluations(db, team, reference_time=ref_time):
            settled += 1
    return settled

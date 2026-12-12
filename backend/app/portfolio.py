import logging
from uuid import UUID, uuid4

from fastapi import APIRouter, Header, HTTPException, Response
from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert

from app import local_model, model_api
from app.auth import CurrentUser
from app.db import DB, now
from app.models import PortfolioItem, PortfolioSummary, PortfolioUpdateEvent, User
from app.schemas import PortfolioInput, PortfolioItemView, PortfolioPatch
from app.scoring import portfolio_content_fingerprint, recalculate_user_scores

router = APIRouter(prefix="/v1/me/portfolio-items", tags=["Portfolio"])
logger = logging.getLogger(__name__)


def lock_owner(db, user_id) -> User:
    return db.get(User, user_id, with_for_update=True, populate_existing=True)


def owned_item(db, user_id, item_id):
    item = db.get(PortfolioItem, item_id, populate_existing=True)
    if item is None or item.user_id != user_id:
        raise HTTPException(404, "portfolio_item_not_found")
    return item


def _clean_idempotency_key(raw: str | None) -> str | None:
    if raw is None:
        return None
    cleaned = raw.strip()
    if not cleaned:
        return None
    if len(cleaned) > 128:
        raise HTTPException(422, "idempotency_key_too_long")
    return cleaned


AI_ANALYSIS_POLICY_VERSION = "ai-analysis-v1"


def is_ai_analysis_consented(user: User | None) -> bool:
    if user is None or not isinstance(user.consents, dict):
        return True
    latest_ts = ""
    latest_accepted: bool | None = None
    for key, val in user.consents.items():
        if not isinstance(key, str) or not isinstance(val, dict):
            continue
        if key == AI_ANALYSIS_POLICY_VERSION or key.startswith(f"{AI_ANALYSIS_POLICY_VERSION}/"):
            ts = str(val.get("recorded_at") or "")
            if latest_accepted is None or ts >= latest_ts:
                latest_ts = ts
                latest_accepted = bool(val.get("accepted"))
    return True if latest_accepted is None else latest_accepted


def refresh_keywords(db, user_id):
    items = db.scalars(
        select(PortfolioItem.normalized_text).where(
            PortfolioItem.user_id == user_id, PortfolioItem.normalized_text.is_not(None)
        )
    )
    summary = db.get(PortfolioSummary, user_id, populate_existing=True)
    if summary is None:
        return
    owner = db.get(User, user_id, populate_existing=True)
    bio_keywords = []
    if (
        is_ai_analysis_consented(owner)
        and isinstance(summary.bio_analysis, dict)
        and isinstance(summary.bio_analysis.get("keywords"), list)
    ):
        bio_keywords = [word for word in summary.bio_analysis["keywords"] if isinstance(word, str)]
    summary.keywords = sorted({
        *(word for item in items for word in item["keywords"]),
        *bio_keywords,
    })
    summary.keywords_updated_at = now()


def save_normalized(db, user_id, item_id, revision, output):
    required_fields = {*local_model.PROJECT_FIELDS, "keywords"}
    if (
        not isinstance(output, dict) or output.keys() != required_fields
        or any(not isinstance(output[field], str) for field in local_model.PROJECT_FIELDS)
        or not isinstance(output["keywords"], list)
        or any(not isinstance(word, str) for word in output["keywords"])
    ):
        raise ValueError("Invalid portfolio model response")

    lock_owner(db, user_id)
    item = db.get(PortfolioItem, item_id, populate_existing=True)
    if item is None or item.user_id != user_id or item.revision != revision:
        db.rollback()
        return False
    item.normalized_text = {
        **local_model.public_project(output), "keywords": local_model.safe_keywords(output["keywords"]),
    }
    refresh_keywords(db, user_id)
    db.commit()
    return True


def normalize_saved(db, user_id, item):
    item_id, revision, raw = item.item_id, item.revision, item.raw_text
    try:
        clean_input = "\n".join(local_model.sanitize(line, 8000) for line in raw.splitlines())
        output = model_api.normalize(clean_input)
        save_normalized(db, user_id, item_id, revision, output)
    except (ValueError, RuntimeError):
        db.rollback()
        logger.warning("Portfolio normalization failed for %s", item_id)
    return owned_item(db, user_id, item_id)


@router.get("", response_model=list[PortfolioItemView])
def items(db: DB, user: CurrentUser):
    return db.scalars(
        select(PortfolioItem).where(PortfolioItem.user_id == user.user_id)
        .order_by(PortfolioItem.updated_at.desc(), PortfolioItem.item_id)
    ).all()


@router.post("", status_code=201, response_model=PortfolioItemView)
def add_item(
    body: PortfolioInput,
    db: DB,
    user: CurrentUser,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key"),
):
    clean_key = _clean_idempotency_key(idempotency_key)
    owner = lock_owner(db, user.user_id)
    if clean_key is not None:
        existing = db.scalar(
            select(PortfolioItem).where(
                PortfolioItem.user_id == owner.user_id,
                PortfolioItem.idempotency_key == clean_key,
            )
        )
        if existing is not None:
            return existing

    fingerprint = portfolio_content_fingerprint(body.title, body.raw_text, body.source_file_ref)
    created_during_onboarding = owner.score_version == 2 and owner.onboarding_status == "PENDING"
    item = PortfolioItem(
        user_id=owner.user_id,
        created_during_onboarding=created_during_onboarding,
        content_fingerprint=fingerprint,
        idempotency_key=clean_key,
        **body.model_dump(),
    )
    db.add(item)
    recalculate_user_scores(db, owner.user_id)
    db.commit()
    return normalize_saved(db, owner.user_id, item)


@router.patch("/{item_id}", response_model=PortfolioItemView)
def update_item(
    item_id: UUID,
    body: PortfolioPatch,
    db: DB,
    user: CurrentUser,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key"),
):
    clean_key = _clean_idempotency_key(idempotency_key)
    owner = lock_owner(db, user.user_id)
    item = owned_item(db, owner.user_id, item_id)
    old_fingerprint = item.content_fingerprint or portfolio_content_fingerprint(
        item.title, item.raw_text, item.source_file_ref
    )
    for field, value in body.model_dump(exclude_unset=True).items():
        setattr(item, field, value)
    new_fingerprint = portfolio_content_fingerprint(item.title, item.raw_text, item.source_file_ref)
    changed = new_fingerprint != old_fingerprint
    item.content_fingerprint = new_fingerprint
    item.normalized_text = None
    item.revision = uuid4()
    item.updated_at = now()

    if changed and owner.score_version == 2 and owner.onboarding_status == "COMPLETED":
        already_replayed = False
        if clean_key is not None:
            already_replayed = db.scalar(
                select(PortfolioUpdateEvent.event_id).where(
                    PortfolioUpdateEvent.user_id == owner.user_id,
                    PortfolioUpdateEvent.idempotency_key == clean_key,
                )
            ) is not None
        if not already_replayed:
            db.execute(
                insert(PortfolioUpdateEvent)
                .values(
                    event_id=uuid4(),
                    user_id=owner.user_id,
                    item_id=item.item_id,
                    content_fingerprint=new_fingerprint,
                    idempotency_key=clean_key,
                )
                .on_conflict_do_nothing()
            )
        recalculate_user_scores(db, owner.user_id)
    refresh_keywords(db, owner.user_id)
    db.commit()
    return normalize_saved(db, owner.user_id, item)


@router.delete("/{item_id}", status_code=204)
def delete_item(item_id: UUID, db: DB, user: CurrentUser):
    lock_owner(db, user.user_id)
    db.delete(owned_item(db, user.user_id, item_id))
    recalculate_user_scores(db, user.user_id)
    refresh_keywords(db, user.user_id)
    db.commit()
    return Response(status_code=204)

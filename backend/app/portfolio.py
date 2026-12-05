import logging
from uuid import UUID, uuid4

from fastapi import APIRouter, HTTPException, Response
from sqlalchemy import select

from app import local_model, model_api
from app.auth import CurrentUser
from app.db import DB, now
from app.models import PortfolioItem, PortfolioSummary, User
from app.schemas import PortfolioInput, PortfolioItemView, PortfolioPatch
from app.scoring import recalculate_user_scores

router = APIRouter(prefix="/v1/me/portfolio-items", tags=["Portfolio"])
logger = logging.getLogger(__name__)


def lock_owner(db, user_id):
    db.get(User, user_id, with_for_update=True, populate_existing=True)


def owned_item(db, user_id, item_id):
    item = db.get(PortfolioItem, item_id, populate_existing=True)
    if item is None or item.user_id != user_id:
        raise HTTPException(404, "portfolio_item_not_found")
    return item


def refresh_keywords(db, user_id):
    items = db.scalars(
        select(PortfolioItem.normalized_text).where(
            PortfolioItem.user_id == user_id, PortfolioItem.normalized_text.is_not(None)
        )
    )
    summary = db.get(PortfolioSummary, user_id, populate_existing=True)
    summary.keywords = sorted({word for item in items for word in item["keywords"]})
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
def add_item(body: PortfolioInput, db: DB, user: CurrentUser):
    lock_owner(db, user.user_id)
    item = PortfolioItem(user_id=user.user_id, **body.model_dump())
    db.add(item)
    recalculate_user_scores(db, user.user_id)
    db.commit()
    return normalize_saved(db, user.user_id, item)


@router.patch("/{item_id}", response_model=PortfolioItemView)
def update_item(item_id: UUID, body: PortfolioPatch, db: DB, user: CurrentUser):
    lock_owner(db, user.user_id)
    item = owned_item(db, user.user_id, item_id)
    for field, value in body.model_dump(exclude_unset=True).items():
        setattr(item, field, value)
    item.normalized_text = None
    item.revision = uuid4()
    item.updated_at = now()
    refresh_keywords(db, user.user_id)
    db.commit()
    return normalize_saved(db, user.user_id, item)


@router.delete("/{item_id}", status_code=204)
def delete_item(item_id: UUID, db: DB, user: CurrentUser):
    lock_owner(db, user.user_id)
    db.delete(owned_item(db, user.user_id, item_id))
    recalculate_user_scores(db, user.user_id)
    refresh_keywords(db, user.user_id)
    db.commit()
    return Response(status_code=204)

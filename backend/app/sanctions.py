from datetime import datetime, timedelta
from typing import Annotated, Literal
from uuid import UUID

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, ConfigDict, StringConstraints, model_validator
from sqlalchemy import select
from sqlalchemy.orm import aliased

from app.auth import CurrentUser, Reviewer
from app.db import DB, now
from app.models import User, UserSanction

router = APIRouter(prefix="/v1", tags=["Sanctions"])
Duration = Literal[1, 3, 7, 30]
Reason = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=500)]


class Decision(BaseModel):
    model_config = ConfigDict(extra="forbid")
    sanction_type: Literal["WARNING", "TEMPORARY", "PERMANENT"]
    reason: Reason
    days: Duration | None = None

    @model_validator(mode="after")
    def validate_duration(self):
        if (self.sanction_type == "TEMPORARY") != (self.days is not None):
            raise ValueError("only_temporary_sanctions_require_days")
        return self


class DirectDecision(Decision):
    user_id: UUID


class Extension(BaseModel):
    model_config = ConfigDict(extra="forbid")
    days: Duration


class Revocation(BaseModel):
    model_config = ConfigDict(extra="forbid")
    reason: Reason


class SanctionView(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    sanction_id: UUID
    user_id: UUID
    admin_id: UUID
    report_id: UUID | None
    sanction_type: str
    scope: str
    reason: str
    starts_at: datetime
    ends_at: datetime | None
    revoked_at: datetime | None
    revoked_by: UUID | None
    revoke_reason: str | None
    acknowledged_at: datetime | None


class NamedSanction(SanctionView):
    user_name: str
    admin_name: str
    active: bool


def history(db, user_id=None):
    admin = aliased(User)
    query = (select(UserSanction, User.name, admin.name, UserSanction.active(now()))
             .join(User, User.user_id == UserSanction.user_id)
             .join(admin, admin.user_id == UserSanction.admin_id)
             .order_by(UserSanction.starts_at.desc()))
    if user_id is not None:
        query = query.where(UserSanction.user_id == user_id)
    return [NamedSanction(**SanctionView.model_validate(row).model_dump(),
                          user_name=name, admin_name=by, active=active)
            for row, name, by, active in db.execute(query)]


def issue(db, reviewer, user_id, decision, report_id=None):
    # Serialize decisions for this account. The caller owns the transaction.
    target = db.get(User, user_id, with_for_update=True)
    if not target:
        raise HTTPException(404, "user_not_found")
    if target.is_reviewer or target.user_id == reviewer.user_id:
        raise HTTPException(403, "reviewer_protected")
    start = now()
    if decision.sanction_type != "WARNING" and db.scalar(
        select(UserSanction).where(UserSanction.user_id == user_id, UserSanction.active(start))
    ):
        raise HTTPException(409, "already_suspended")
    row = UserSanction(user_id=user_id, admin_id=reviewer.user_id, report_id=report_id,
                       sanction_type=decision.sanction_type, reason=decision.reason, starts_at=start,
                       ends_at=start + timedelta(days=decision.days) if decision.days else None)
    db.add(row)
    db.flush()
    return row


@router.get("/admin/sanctions", response_model=list[NamedSanction])
def list_sanctions(db: DB, reviewer: Reviewer, user_id: UUID | None = None):
    return history(db, user_id)


@router.post("/admin/sanctions", status_code=201, response_model=SanctionView)
def impose(body: DirectDecision, db: DB, reviewer: Reviewer):
    row = issue(db, reviewer, body.user_id, body)
    db.commit()
    return row


def locked_active(db, sanction_id):
    row = db.get(UserSanction, sanction_id, with_for_update=True)
    if not row:
        raise HTTPException(404, "sanction_not_found")
    if not db.scalar(select(UserSanction.active(now())).where(UserSanction.sanction_id == sanction_id)):
        raise HTTPException(409, "sanction_inactive")
    return row


@router.patch("/admin/sanctions/{sanction_id}", response_model=SanctionView)
def extend(sanction_id: UUID, body: Extension, db: DB, reviewer: Reviewer):
    row = locked_active(db, sanction_id)
    if row.ends_at is None:
        raise HTTPException(409, "permanent_sanction")
    row.ends_at += timedelta(days=body.days)
    db.commit()
    return row


@router.post("/admin/sanctions/{sanction_id}/revoke", response_model=SanctionView)
def revoke(sanction_id: UUID, body: Revocation, db: DB, reviewer: Reviewer):
    row = locked_active(db, sanction_id)
    row.revoked_at = now()
    row.revoked_by = reviewer.user_id
    row.revoke_reason = body.reason
    db.commit()
    return row


@router.post("/me/warnings/{sanction_id}/acknowledge", status_code=204)
def acknowledge(sanction_id: UUID, db: DB, user: CurrentUser):
    row = db.scalar(select(UserSanction).where(
        UserSanction.sanction_id == sanction_id, UserSanction.user_id == user.user_id,
        UserSanction.sanction_type == "WARNING",
    ).with_for_update())
    if not row:
        raise HTTPException(404, "warning_not_found")
    if not row.acknowledged_at:
        row.acknowledged_at = now()
        db.commit()

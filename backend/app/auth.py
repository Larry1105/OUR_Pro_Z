from datetime import timedelta
from typing import Annotated
from uuid import UUID

import httpx
import jwt
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy import select
from app.models import UserSanction

from app.config import settings
from app.db import DB, now
from app.models import PortfolioSummary, User
from app.scoring import INACTIVITY_MONTHS, add_months, recalculate_user_scores

bearer = HTTPBearer(auto_error=False)
jwks = jwt.PyJWKClient(
    settings.jwks_url or f"{settings.supabase_url}/auth/v1/.well-known/jwks.json",
    headers={"apikey": settings.public_key} if settings.public_key else None,
    timeout=5,
)


def unauthorized(code="authentication_required"):
    return HTTPException(401, code, {"WWW-Authenticate": "Bearer"})


def normalize_nickname(raw: str) -> tuple[str, str]:
    display = " ".join(raw.strip().split())
    return display, display.casefold()


def verify_token(token: str) -> dict:
    try:
        algorithm = jwt.get_unverified_header(token)["alg"]
        if algorithm == "HS256" and settings.jwt_secret:
            key = settings.jwt_secret
        elif algorithm in {"ES256", "RS256"}:
            key = jwks.get_signing_key_from_jwt(token).key
        else:
            raise jwt.InvalidAlgorithmError()
        claims = jwt.decode(
            token, key, algorithms=[algorithm], issuer=settings.issuer, audience=settings.audience,
            options={"require": ["exp", "iss", "aud", "sub"]},
        )
        if claims.get("role") != "authenticated" or not isinstance(claims.get("email"), str):
            raise jwt.InvalidTokenError()
        claims["sub"] = UUID(claims["sub"])
        return claims
    except jwt.PyJWKClientConnectionError as exc:
        raise HTTPException(503, "auth_keys_unavailable") from exc
    except (jwt.PyJWTError, KeyError, ValueError, TypeError) as exc:
        raise unauthorized("invalid_access_token") from exc


def provision_user(db, user_id: UUID, email: str) -> User:
    timestamp = now()
    display_name, _ = normalize_nickname(email.split("@")[0][:80])
    db.execute(
        insert(User).values(
            user_id=user_id,
            name=display_name or email.split("@")[0][:80],
            normalized_name=None,
            email=email,
            friend_code=user_id.hex[:24],
            email_confirmed_at=timestamp,
            last_active_at=timestamp,
        ).on_conflict_do_nothing(index_elements=[User.user_id])
    )
    db.execute(
        insert(PortfolioSummary).values(user_id=user_id)
        .on_conflict_do_nothing(index_elements=[PortfolioSummary.user_id])
    )
    return db.get(User, user_id)


def _touch_user_activity(db, user: User) -> User:
    current_time = now()
    needs_confirm_sync = user.email_confirmed_at is None
    needs_inactivity_check = (
        user.score_version == 2
        and not user.inactivity_penalty_applied
        and user.last_active_at is not None
        and current_time >= add_months(user.last_active_at, INACTIVITY_MONTHS)
    )
    needs_activity_refresh = (
        user.last_active_at is None
        or (current_time - user.last_active_at) >= timedelta(minutes=5)
    )
    if not (needs_confirm_sync or needs_inactivity_check or needs_activity_refresh):
        return user

    locked = db.get(User, user.user_id, with_for_update=True, populate_existing=True)
    if locked is None:
        return user
    if locked.email_confirmed_at is None:
        locked.email_confirmed_at = current_time
    if (
        locked.score_version == 2
        and not locked.inactivity_penalty_applied
        and locked.last_active_at is not None
        and current_time >= add_months(locked.last_active_at, INACTIVITY_MONTHS)
    ):
        locked.inactivity_penalty_applied = True
        recalculate_user_scores(db, locked.user_id, reference_time=current_time)
    locked.last_active_at = current_time
    db.commit()
    return locked


def current_user(db: DB, credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)]) -> User:
    if credentials is None:
        raise unauthorized()
    claims = verify_token(credentials.credentials)
    user = db.get(User, claims["sub"])
    if user is None:
        user = provision_user(db, claims["sub"], claims["email"])
        db.commit()
    else:
        user = _touch_user_activity(db, user)
    return user


AuthenticatedUser = Annotated[User, Depends(current_user)]


def restriction(db, user_id):
    row = db.scalar(select(UserSanction).where(UserSanction.user_id == user_id, UserSanction.active(now())))
    if row:
        return {"code": "ACCOUNT_SUSPENDED", "reason": row.reason,
                "ends_at": row.ends_at.isoformat() if row.ends_at else None}
    return None


def unrestricted(db: DB, user: AuthenticatedUser):
    blocked = restriction(db, user.user_id)
    if blocked:
        raise HTTPException(403, blocked)
    return user


CurrentUser = Annotated[User, Depends(unrestricted)]


def require_reviewer(user: CurrentUser) -> User:
    if not user.is_reviewer:
        raise HTTPException(403, "reviewer_required")
    return user


Reviewer = Annotated[User, Depends(require_reviewer)]


def password_login(email: str, password: str) -> dict:
    response = httpx.post(
        f"{settings.supabase_url}/auth/v1/token",
        params={"grant_type": "password"},
        headers={"apikey": settings.public_key},
        json={"email": email, "password": password},
        timeout=10,
    )
    response.raise_for_status()
    return response.json()


def signup_email_account(email: str, password: str, signup_ref: UUID) -> httpx.Response:
    if not settings.admin_key:
        raise RuntimeError("SUPABASE_ADMIN_KEY is missing")
    headers = {"apikey": settings.admin_key}
    if settings.admin_key.startswith("eyJ"):
        headers["Authorization"] = f"Bearer {settings.admin_key}"
    return httpx.post(
        f"{settings.supabase_url}/auth/v1/admin/users",
        headers=headers,
        json={
            "email": email,
            "password": password,
            "email_confirm": True,
            "user_metadata": {"signup_ref": str(signup_ref)},
        },
        timeout=10,
    )

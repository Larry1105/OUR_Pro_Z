from typing import Annotated
from uuid import UUID

import httpx
import jwt
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.dialects.postgresql import insert

from app.config import settings
from app.db import DB
from app.models import PortfolioSummary, User

bearer = HTTPBearer(auto_error=False)
jwks = jwt.PyJWKClient(
    settings.jwks_url or f"{settings.supabase_url}/auth/v1/.well-known/jwks.json",
    headers={"apikey": settings.public_key} if settings.public_key else None,
    timeout=5,
)


def unauthorized(code="authentication_required"):
    return HTTPException(401, code, {"WWW-Authenticate": "Bearer"})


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
    db.execute(
        insert(User).values(
            user_id=user_id, name=email.split("@")[0][:80], email=email,
            friend_code=user_id.hex[:24],
        ).on_conflict_do_nothing(index_elements=[User.user_id])
    )
    db.execute(
        insert(PortfolioSummary).values(user_id=user_id)
        .on_conflict_do_nothing(index_elements=[PortfolioSummary.user_id])
    )
    return db.get(User, user_id)


def current_user(db: DB, credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)]) -> User:
    if credentials is None:
        raise unauthorized()
    claims = verify_token(credentials.credentials)
    user = db.get(User, claims["sub"])
    if user is None:
        user = provision_user(db, claims["sub"], claims["email"])
        db.commit()
    return user


CurrentUser = Annotated[User, Depends(current_user)]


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

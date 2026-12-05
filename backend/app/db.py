from datetime import datetime, timezone
from typing import Annotated

from fastapi import Depends
from sqlalchemy import MetaData, create_engine
from sqlalchemy.orm import DeclarativeBase, Session, sessionmaker

from app.config import settings

SCHEMA = "dalrigi"


class Base(DeclarativeBase):
    metadata = MetaData(schema=SCHEMA)


engine = create_engine(
    settings.database_url,
    pool_pre_ping=True,
    connect_args={"options": "-c timezone=UTC"},
)
SessionLocal = sessionmaker(engine, expire_on_commit=False)


def now() -> datetime:
    return datetime.now(timezone.utc)


def session():
    with SessionLocal() as db:
        yield db


DB = Annotated[Session, Depends(session)]

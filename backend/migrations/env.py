from alembic import context
from sqlalchemy import text

from app.db import Base, SCHEMA, engine
from app import models  # noqa: F401 -- register ORM tables


def include_name(name, type_, parent_names):
    return type_ != "schema" or name == SCHEMA


options = {
    "target_metadata": Base.metadata,
    "include_schemas": True,
    "include_name": include_name,
    "version_table_schema": SCHEMA,
}
create_schema = text(f"CREATE SCHEMA IF NOT EXISTS {SCHEMA}")

if context.is_offline_mode():
    context.configure(
        url=engine.url.render_as_string(hide_password=False),
        literal_binds=True,
        **options,
    )
    with context.begin_transaction():
        context.execute(create_schema)
        context.run_migrations()
else:
    with engine.connect() as connection:
        with connection.begin():
            connection.execute(create_schema)
        context.configure(connection=connection, **options)
        with context.begin_transaction():
            context.run_migrations()

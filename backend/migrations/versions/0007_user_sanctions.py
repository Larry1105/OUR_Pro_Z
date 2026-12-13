from alembic import op

revision = "0007_user_sanctions"
down_revision = "0006_section15_mvp"
branch_labels = None
depends_on = None


def upgrade():
    op.execute("""
        CREATE TABLE dalrigi.user_sanctions (
            sanction_id UUID PRIMARY KEY,
            user_id UUID NOT NULL REFERENCES dalrigi.users(user_id),
            admin_id UUID NOT NULL REFERENCES dalrigi.users(user_id),
            report_id UUID UNIQUE REFERENCES dalrigi.team_reports(report_id),
            sanction_type VARCHAR(16) NOT NULL,
            scope VARCHAR(16) NOT NULL DEFAULT 'ALL',
            reason VARCHAR(500) NOT NULL,
            starts_at TIMESTAMPTZ NOT NULL,
            ends_at TIMESTAMPTZ,
            revoked_at TIMESTAMPTZ,
            revoked_by UUID REFERENCES dalrigi.users(user_id),
            revoke_reason VARCHAR(500),
            acknowledged_at TIMESTAMPTZ,
            created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
            CONSTRAINT sanction_type_valid CHECK (sanction_type IN ('WARNING','TEMPORARY','PERMANENT')),
            CONSTRAINT sanction_scope_valid CHECK (scope = 'ALL'),
            CONSTRAINT sanction_duration CHECK ((sanction_type = 'TEMPORARY') = (ends_at IS NOT NULL)),
            CONSTRAINT sanction_period CHECK (ends_at IS NULL OR ends_at > starts_at),
            CONSTRAINT sanction_distinct_users CHECK (user_id <> admin_id)
        );
        CREATE INDEX ix_sanctions_user_start ON dalrigi.user_sanctions(user_id, starts_at);
        ALTER TABLE dalrigi.user_sanctions ENABLE ROW LEVEL SECURITY;
    """)


def downgrade():
    op.drop_table("user_sanctions", schema="dalrigi")

"""Add admin resolution tracking columns to team_reports."""
from alembic import op

revision = "0003_admin_report_resolution"
down_revision = "0002_mvp_extensions"
branch_labels = None
depends_on = None


def upgrade():
    op.execute("""
        ALTER TABLE dalrigi.team_reports
            ADD COLUMN reviewer_id UUID REFERENCES dalrigi.users (user_id),
            ADD COLUMN resolution_note VARCHAR(500),
            ADD COLUMN resolved_at TIMESTAMPTZ,
            ADD CONSTRAINT team_report_status_valid
                CHECK (status IN ('RECEIVED', 'IN_REVIEW', 'RESOLVED', 'DISMISSED'))
    """)
    op.execute(
        "CREATE INDEX ix_team_reports_status_created_at ON dalrigi.team_reports (status, created_at)"
    )


def downgrade():
    op.execute("DROP INDEX dalrigi.ix_team_reports_status_created_at")
    op.execute("""
        ALTER TABLE dalrigi.team_reports
            DROP CONSTRAINT team_report_status_valid,
            DROP COLUMN resolved_at,
            DROP COLUMN resolution_note,
            DROP COLUMN reviewer_id
    """)

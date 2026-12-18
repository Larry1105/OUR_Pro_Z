from alembic import op

revision = "0008_team_evaluation_settlement"
down_revision = "0007_user_sanctions"
branch_labels = None
depends_on = None


def upgrade():
    op.execute("""
        ALTER TABLE dalrigi.teams
            ADD COLUMN IF NOT EXISTS evaluations_settled_at TIMESTAMPTZ;

        UPDATE dalrigi.teams
           SET evaluations_settled_at = COALESCE(evaluation_deadline, completed_at, now())
         WHERE status = 'COMPLETED'
           AND evaluation_deadline IS NOT NULL
           AND evaluation_deadline <= now()
           AND evaluations_settled_at IS NULL;
    """)


def downgrade():
    op.execute("""
        ALTER TABLE dalrigi.teams
            DROP COLUMN IF EXISTS evaluations_settled_at;
    """)

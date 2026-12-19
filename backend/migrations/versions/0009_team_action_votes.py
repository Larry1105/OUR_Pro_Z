"""Add team_action_votes table for majority complete/disband voting."""
from alembic import op

revision = "0009_team_action_votes"
down_revision = "0008_team_evaluation_settlement"
branch_labels = None
depends_on = None


def upgrade():
    op.execute("""
        CREATE TABLE IF NOT EXISTS dalrigi.team_action_votes (
            team_id UUID NOT NULL REFERENCES dalrigi.teams(team_id),
            user_id UUID NOT NULL REFERENCES dalrigi.users(user_id),
            action VARCHAR(16) NOT NULL
                CONSTRAINT team_action_vote_action_valid CHECK (action IN ('COMPLETE', 'DISBAND')),
            created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
            PRIMARY KEY (team_id, user_id, action)
        );
    """)


def downgrade():
    op.execute("""
        DROP TABLE IF EXISTS dalrigi.team_action_votes;
    """)

"""Add profile, match filter, certification, rating, message and report storage."""
from alembic import op

revision = "0002_mvp_extensions"
down_revision = "0001_initial"
branch_labels = None
depends_on = None

TABLES = {
    "user_certifications": """
        certification_id UUID PRIMARY KEY,
        user_id UUID NOT NULL REFERENCES dalrigi.users (user_id),
        name VARCHAR(120) NOT NULL,
        category VARCHAR(60) NOT NULL DEFAULT '기타',
        difficulty_score DOUBLE PRECISION NOT NULL,
        acquired_at VARCHAR(10),
        created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
        CONSTRAINT certification_difficulty_range CHECK (difficulty_score >= 1 AND difficulty_score <= 5)
    """,
    "team_ratings": """
        rating_id UUID PRIMARY KEY,
        team_id UUID NOT NULL REFERENCES dalrigi.teams (team_id),
        rater_user_id UUID NOT NULL REFERENCES dalrigi.users (user_id),
        ratee_user_id UUID NOT NULL REFERENCES dalrigi.users (user_id),
        score INTEGER NOT NULL,
        comment VARCHAR(500),
        created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
        CONSTRAINT uq_team_rating_users UNIQUE (team_id, rater_user_id, ratee_user_id),
        CONSTRAINT team_rating_score_range CHECK (score BETWEEN 1 AND 5),
        CONSTRAINT team_rating_distinct_users CHECK (rater_user_id <> ratee_user_id)
    """,
    "proposal_messages": """
        message_id UUID PRIMARY KEY,
        proposal_id UUID NOT NULL REFERENCES dalrigi.match_proposals (proposal_id),
        sender_user_id UUID NOT NULL REFERENCES dalrigi.users (user_id),
        content VARCHAR(2000) NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT now()
    """,
    "team_messages": """
        message_id UUID PRIMARY KEY,
        team_id UUID NOT NULL REFERENCES dalrigi.teams (team_id),
        sender_user_id UUID NOT NULL REFERENCES dalrigi.users (user_id),
        content VARCHAR(2000) NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT now()
    """,
    "team_reports": """
        report_id UUID PRIMARY KEY,
        team_id UUID NOT NULL REFERENCES dalrigi.teams (team_id),
        reporter_user_id UUID NOT NULL REFERENCES dalrigi.users (user_id),
        reported_user_id UUID NOT NULL REFERENCES dalrigi.users (user_id),
        reason VARCHAR(120) NOT NULL,
        keywords JSONB NOT NULL DEFAULT '[]'::jsonb,
        description VARCHAR(2000) NOT NULL,
        status VARCHAR(24) NOT NULL DEFAULT 'RECEIVED',
        created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
        CONSTRAINT team_report_distinct_users CHECK (reporter_user_id <> reported_user_id)
    """,
}

INDEXES = (
    "ix_dalrigi_user_certifications_user_id ON dalrigi.user_certifications (user_id)",
    "ix_dalrigi_team_ratings_team_id ON dalrigi.team_ratings (team_id)",
    "ix_dalrigi_team_ratings_ratee_user_id ON dalrigi.team_ratings (ratee_user_id)",
    "ix_dalrigi_proposal_messages_proposal_id ON dalrigi.proposal_messages (proposal_id)",
    "ix_proposal_messages_created_at ON dalrigi.proposal_messages (proposal_id, created_at)",
    "ix_dalrigi_team_messages_team_id ON dalrigi.team_messages (team_id)",
    "ix_team_messages_created_at ON dalrigi.team_messages (team_id, created_at)",
    "ix_dalrigi_team_reports_team_id ON dalrigi.team_reports (team_id)",
    "ix_dalrigi_team_reports_reported_user_id ON dalrigi.team_reports (reported_user_id)",
)


def upgrade():
    op.execute("""
        ALTER TABLE dalrigi.users
            ADD COLUMN bio TEXT,
            ADD COLUMN academic_status VARCHAR(24),
            ADD COLUMN primary_role VARCHAR(40),
            ADD CONSTRAINT user_academic_status_valid
                CHECK (academic_status IN ('ENROLLED', 'LEAVE_OF_ABSENCE', 'GRADUATED'))
    """)
    op.execute("""
        ALTER TABLE dalrigi.match_requests
            ADD COLUMN department_filter JSONB,
            ADD COLUMN role_filter JSONB,
            ADD COLUMN min_personal_score INTEGER,
            ADD COLUMN max_personal_score INTEGER,
            ADD CONSTRAINT match_min_personal_score_range
                CHECK (min_personal_score IS NULL OR (min_personal_score BETWEEN 0 AND 100)),
            ADD CONSTRAINT match_max_personal_score_range
                CHECK (max_personal_score IS NULL OR (max_personal_score BETWEEN 0 AND 100)),
            ADD CONSTRAINT match_personal_score_order
                CHECK (min_personal_score IS NULL OR max_personal_score IS NULL
                    OR min_personal_score <= max_personal_score)
    """)
    for table, columns in TABLES.items():
        op.execute(f"CREATE TABLE dalrigi.{table} ({columns})")
    for index in INDEXES:
        op.execute(f"CREATE INDEX {index}")


def downgrade():
    for table in reversed(TABLES):
        op.drop_table(table, schema="dalrigi")
    op.execute("""
        ALTER TABLE dalrigi.match_requests
            DROP CONSTRAINT match_personal_score_order,
            DROP CONSTRAINT match_max_personal_score_range,
            DROP CONSTRAINT match_min_personal_score_range,
            DROP COLUMN max_personal_score,
            DROP COLUMN min_personal_score,
            DROP COLUMN role_filter,
            DROP COLUMN department_filter
    """)
    op.execute("""
        ALTER TABLE dalrigi.users
            DROP CONSTRAINT user_academic_status_valid,
            DROP COLUMN primary_role,
            DROP COLUMN academic_status,
            DROP COLUMN bio
    """)

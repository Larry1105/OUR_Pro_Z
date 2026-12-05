"""Create the application tables in a private PostgreSQL schema."""
from alembic import op

revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None

TABLES = {
    "users": """
        user_id UUID PRIMARY KEY,
        name VARCHAR(80) NOT NULL,
        email VARCHAR(320) NOT NULL,
        school VARCHAR(40),
        department VARCHAR(100),
        grade INTEGER CONSTRAINT user_grade_range CHECK (grade BETWEEN 1 AND 6),
        friend_code VARCHAR(24) NOT NULL UNIQUE,
        is_reviewer BOOLEAN NOT NULL,
        consents JSONB NOT NULL
    """,
    "school_verifications": """
        verification_id UUID PRIMARY KEY,
        user_id UUID NOT NULL REFERENCES dalrigi.users,
        school VARCHAR(40) NOT NULL,
        status VARCHAR(16) NOT NULL,
        evidence BYTEA NOT NULL,
        requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
        reviewed_at TIMESTAMPTZ,
        reviewer_id UUID REFERENCES dalrigi.users,
        review_note VARCHAR(500)
    """,
    "portfolio_items": """
        item_id UUID PRIMARY KEY,
        user_id UUID NOT NULL REFERENCES dalrigi.users,
        title VARCHAR(120) NOT NULL,
        source_file_ref VARCHAR(500),
        raw_text TEXT NOT NULL,
        normalized_text JSONB,
        revision UUID NOT NULL,
        updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
    """,
    "portfolio_summary": """
        user_id UUID PRIMARY KEY REFERENCES dalrigi.users,
        keywords JSONB NOT NULL,
        personal_score DOUBLE PRECISION NOT NULL CONSTRAINT personal_score_range CHECK (personal_score BETWEEN 0 AND 100),
        peer_rating DOUBLE PRECISION CONSTRAINT peer_rating_range CHECK (peer_rating BETWEEN 1 AND 5),
        keywords_updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
        score_updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
    """,
    "friendships": """
        user_a_id UUID REFERENCES dalrigi.users,
        user_b_id UUID REFERENCES dalrigi.users,
        requester_user_id UUID NOT NULL REFERENCES dalrigi.users,
        status VARCHAR(16) NOT NULL,
        requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
        PRIMARY KEY (user_a_id, user_b_id),
        CONSTRAINT ordered_friend_pair CHECK (user_a_id < user_b_id),
        CONSTRAINT friend_requester_in_pair CHECK (requester_user_id IN (user_a_id, user_b_id))
    """,
    "match_requests": """
        request_id UUID PRIMARY KEY,
        requester_user_id UUID NOT NULL REFERENCES dalrigi.users,
        region_filter VARCHAR(16) NOT NULL,
        grade_filter JSONB NOT NULL,
        keywords JSONB NOT NULL,
        min_team_size INTEGER NOT NULL,
        max_team_size INTEGER NOT NULL,
        status VARCHAR(16) NOT NULL,
        requested_at TIMESTAMPTZ,
        lease_token UUID,
        lease_until TIMESTAMPTZ,
        next_attempt_at TIMESTAMPTZ,
        attempts INTEGER NOT NULL,
        failure_reason VARCHAR(64),
        CONSTRAINT match_team_size_range
            CHECK (min_team_size >= 2 AND max_team_size <= 8 AND min_team_size <= max_team_size)
    """,
    "match_request_members": """
        request_id UUID REFERENCES dalrigi.match_requests,
        user_id UUID REFERENCES dalrigi.users,
        PRIMARY KEY (request_id, user_id)
    """,
    "active_match_reservations": """
        user_id UUID PRIMARY KEY,
        request_id UUID NOT NULL,
        FOREIGN KEY (request_id, user_id) REFERENCES dalrigi.match_request_members (request_id, user_id)
    """,
    "match_request_invites": """
        request_id UUID REFERENCES dalrigi.match_requests,
        invitee_user_id UUID REFERENCES dalrigi.users,
        status VARCHAR(16) NOT NULL,
        invited_at TIMESTAMPTZ NOT NULL DEFAULT now(),
        responded_at TIMESTAMPTZ,
        PRIMARY KEY (request_id, invitee_user_id)
    """,
    "match_proposals": """
        proposal_id UUID PRIMARY KEY,
        status VARCHAR(16) NOT NULL,
        proposed_at TIMESTAMPTZ NOT NULL,
        expires_at TIMESTAMPTZ NOT NULL,
        reason VARCHAR(300) NOT NULL
    """,
    "match_proposal_requests": """
        proposal_id UUID REFERENCES dalrigi.match_proposals,
        request_id UUID UNIQUE REFERENCES dalrigi.match_requests,
        response_status VARCHAR(16) NOT NULL,
        responded_at TIMESTAMPTZ,
        PRIMARY KEY (proposal_id, request_id)
    """,
    "teams": """
        team_id UUID PRIMARY KEY,
        proposal_id UUID NOT NULL UNIQUE REFERENCES dalrigi.match_proposals,
        keywords JSONB NOT NULL,
        confirmed_at TIMESTAMPTZ NOT NULL
    """,
    "team_members": """
        team_id UUID REFERENCES dalrigi.teams,
        user_id UUID REFERENCES dalrigi.users,
        joined_at TIMESTAMPTZ NOT NULL,
        PRIMARY KEY (team_id, user_id)
    """,
    "notifications": """
        notification_id UUID PRIMARY KEY,
        user_id UUID NOT NULL REFERENCES dalrigi.users,
        proposal_id UUID NOT NULL REFERENCES dalrigi.match_proposals,
        team_id UUID REFERENCES dalrigi.teams,
        kind VARCHAR(24) NOT NULL,
        created_at TIMESTAMPTZ NOT NULL DEFAULT now()
    """,
}

INDEXES = (
    "UNIQUE INDEX uq_school_pending ON dalrigi.school_verifications (user_id) WHERE status = 'PENDING'",
    "INDEX ix_school_review_queue ON dalrigi.school_verifications (status, requested_at)",
    "INDEX ix_dalrigi_school_verifications_user_id ON dalrigi.school_verifications (user_id)",
    "INDEX ix_dalrigi_portfolio_items_user_id ON dalrigi.portfolio_items (user_id)",
    "INDEX ix_friendships_user_b ON dalrigi.friendships (user_b_id)",
    "INDEX ix_dalrigi_match_requests_requester_user_id ON dalrigi.match_requests (requester_user_id)",
    "INDEX ix_match_queue ON dalrigi.match_requests (status, next_attempt_at, requested_at)",
    "INDEX ix_match_leases ON dalrigi.match_requests (status, lease_until)",
    "INDEX ix_dalrigi_match_request_members_user_id ON dalrigi.match_request_members (user_id)",
    "INDEX ix_dalrigi_active_match_reservations_request_id ON dalrigi.active_match_reservations (request_id)",
    "INDEX ix_dalrigi_match_request_invites_invitee_user_id ON dalrigi.match_request_invites (invitee_user_id)",
    "INDEX ix_proposal_expiry ON dalrigi.match_proposals (status, expires_at)",
    "INDEX ix_dalrigi_team_members_user_id ON dalrigi.team_members (user_id)",
    "INDEX ix_notification_inbox ON dalrigi.notifications (user_id, created_at)",
    "UNIQUE INDEX uq_notification_event ON dalrigi.notifications (user_id, proposal_id, kind)",
)


def upgrade():
    op.execute("REVOKE ALL ON SCHEMA dalrigi FROM PUBLIC")
    for table, columns in TABLES.items():
        op.execute(f"CREATE TABLE dalrigi.{table} ({columns})")
    for index in INDEXES:
        op.execute(f"CREATE {index}")


def downgrade():
    for table in reversed(TABLES):
        op.drop_table(table, schema="dalrigi")

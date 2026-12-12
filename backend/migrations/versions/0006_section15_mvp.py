"""Add section 15 MVP columns and team lifecycle/deliverable/invite/join tables."""
from alembic import op

revision = "0006_section15_mvp"
down_revision = "0005_bio_analysis"
branch_labels = None
depends_on = None


def upgrade():
    op.execute("""
        ALTER TABLE dalrigi.users
            ADD COLUMN portfolio_links JSONB NOT NULL DEFAULT '[]'::jsonb;

        ALTER TABLE dalrigi.teams
            ADD COLUMN status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
            ADD COLUMN capacity INTEGER NOT NULL DEFAULT 4,
            ADD COLUMN vacant_roles JSONB NOT NULL DEFAULT '[]'::jsonb,
            ADD COLUMN rematch_status VARCHAR(24) NOT NULL DEFAULT 'NONE',
            ADD COLUMN completed_at TIMESTAMPTZ,
            ADD COLUMN evaluation_deadline TIMESTAMPTZ,
            ADD COLUMN disbanded_at TIMESTAMPTZ,
            ADD COLUMN disband_reason VARCHAR(500),
            ADD CONSTRAINT team_status_valid CHECK (status IN ('ACTIVE', 'COMPLETED', 'DISBANDED')),
            ADD CONSTRAINT team_rematch_status_valid CHECK (rematch_status IN ('NONE', 'SEARCHING')),
            ADD CONSTRAINT team_capacity_range CHECK (capacity >= 2 AND capacity <= 8);

        CREATE TABLE dalrigi.team_deliverables (
            deliverable_id UUID PRIMARY KEY,
            team_id UUID NOT NULL REFERENCES dalrigi.teams(team_id),
            submitted_by UUID NOT NULL REFERENCES dalrigi.users(user_id),
            title VARCHAR(160) NOT NULL,
            description VARCHAR(2000),
            file_name VARCHAR(255),
            file_mime VARCHAR(100),
            file_bytes BYTEA,
            file_size INTEGER NOT NULL DEFAULT 0,
            submitted_at TIMESTAMPTZ NOT NULL DEFAULT now()
        );
        CREATE INDEX ix_team_deliverables_team ON dalrigi.team_deliverables (team_id, submitted_at);

        CREATE TABLE dalrigi.team_join_requests (
            request_id UUID PRIMARY KEY,
            team_id UUID NOT NULL REFERENCES dalrigi.teams(team_id),
            applicant_user_id UUID NOT NULL REFERENCES dalrigi.users(user_id),
            status VARCHAR(16) NOT NULL DEFAULT 'PENDING'
                CONSTRAINT team_join_request_status_valid CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
            created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
            decided_at TIMESTAMPTZ
        );
        CREATE INDEX ix_team_join_requests_team ON dalrigi.team_join_requests (team_id, created_at);
        CREATE INDEX ix_team_join_requests_applicant ON dalrigi.team_join_requests (applicant_user_id);

        CREATE TABLE dalrigi.team_join_approvals (
            request_id UUID NOT NULL REFERENCES dalrigi.team_join_requests(request_id),
            approver_user_id UUID NOT NULL REFERENCES dalrigi.users(user_id),
            status VARCHAR(16) NOT NULL DEFAULT 'PENDING'
                CONSTRAINT team_join_approval_status_valid CHECK (status IN ('PENDING', 'ACCEPTED', 'REJECTED')),
            responded_at TIMESTAMPTZ,
            PRIMARY KEY (request_id, approver_user_id)
        );

        CREATE TABLE dalrigi.team_invites (
            invite_id UUID PRIMARY KEY,
            team_id UUID NOT NULL REFERENCES dalrigi.teams(team_id),
            inviter_user_id UUID NOT NULL REFERENCES dalrigi.users(user_id),
            invitee_user_id UUID NOT NULL REFERENCES dalrigi.users(user_id),
            status VARCHAR(16) NOT NULL DEFAULT 'PENDING'
                CONSTRAINT team_invite_status_valid CHECK (status IN ('PENDING', 'ACCEPTED', 'REJECTED')),
            created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
            responded_at TIMESTAMPTZ
        );
        CREATE INDEX ix_team_invites_invitee ON dalrigi.team_invites (invitee_user_id, created_at);
        CREATE INDEX ix_team_invites_team ON dalrigi.team_invites (team_id);

        CREATE TABLE dalrigi.team_recruitments (
            recruitment_id UUID PRIMARY KEY,
            team_id UUID NOT NULL REFERENCES dalrigi.teams(team_id),
            requester_user_id UUID NOT NULL REFERENCES dalrigi.users(user_id),
            method VARCHAR(24) NOT NULL
                CONSTRAINT team_recruitment_method_valid CHECK (method IN ('REMATCH', 'POST', 'INVITE_CODE')),
            roles JSONB NOT NULL DEFAULT '[]'::jsonb,
            status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
            created_at TIMESTAMPTZ NOT NULL DEFAULT now()
        );
        CREATE INDEX ix_team_recruitments_team ON dalrigi.team_recruitments (team_id, created_at);
    """)


def downgrade():
    op.execute("""
        DROP TABLE IF EXISTS dalrigi.team_recruitments;
        DROP TABLE IF EXISTS dalrigi.team_invites;
        DROP TABLE IF EXISTS dalrigi.team_join_approvals;
        DROP TABLE IF EXISTS dalrigi.team_join_requests;
        DROP TABLE IF EXISTS dalrigi.team_deliverables;

        ALTER TABLE dalrigi.teams
            DROP CONSTRAINT IF EXISTS team_capacity_range,
            DROP CONSTRAINT IF EXISTS team_rematch_status_valid,
            DROP CONSTRAINT IF EXISTS team_status_valid,
            DROP COLUMN IF EXISTS disband_reason,
            DROP COLUMN IF EXISTS disbanded_at,
            DROP COLUMN IF EXISTS evaluation_deadline,
            DROP COLUMN IF EXISTS completed_at,
            DROP COLUMN IF EXISTS rematch_status,
            DROP COLUMN IF EXISTS vacant_roles,
            DROP COLUMN IF EXISTS capacity,
            DROP COLUMN IF EXISTS status;

        ALTER TABLE dalrigi.users
            DROP COLUMN IF EXISTS portfolio_links;
    """)

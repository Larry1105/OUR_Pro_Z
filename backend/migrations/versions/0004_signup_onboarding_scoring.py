"""Add signup requests, auth triggers, onboarding state, and v2 scoring storage."""
from alembic import op

revision = "0004_signup_onboarding_scoring"
down_revision = "0003_admin_report_resolution"
branch_labels = None
depends_on = None

TRIGGER_FUNCTIONS_SQL = """
CREATE OR REPLACE FUNCTION dalrigi.handle_auth_user_signup()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = dalrigi, pg_temp
AS $$
DECLARE
    v_ref_text TEXT;
    v_ref UUID;
    v_pending dalrigi.pending_signups%ROWTYPE;
    v_email TEXT;
BEGIN
    IF COALESCE(NEW.raw_app_meta_data ->> 'dalrigi_provision_mode', '') = 'admin_seed' THEN
        RETURN NEW;
    END IF;

    v_ref_text := NEW.raw_user_meta_data ->> 'signup_ref';
    IF v_ref_text IS NULL OR btrim(v_ref_text) = '' THEN
        RAISE EXCEPTION 'signup_ref_required' USING ERRCODE = 'P0001';
    END IF;

    BEGIN
        v_ref := v_ref_text::uuid;
    EXCEPTION
        WHEN invalid_text_representation THEN
            RAISE EXCEPTION 'invalid_signup_ref' USING ERRCODE = 'P0001';
    END;

    SELECT *
    INTO v_pending
    FROM dalrigi.pending_signups
    WHERE signup_ref = v_ref
    FOR UPDATE;

    v_email := lower(btrim(COALESCE(NEW.email, '')));
    IF NOT FOUND
       OR v_pending.status <> 'PENDING'
       OR v_pending.expires_at <= now()
       OR v_pending.normalized_email <> v_email
       OR v_pending.evidence IS NULL THEN
        RAISE EXCEPTION 'invalid_or_expired_signup_ref' USING ERRCODE = 'P0001';
    END IF;

    BEGIN
        INSERT INTO dalrigi.users (
            user_id,
            name,
            normalized_name,
            email,
            school,
            department,
            grade,
            bio,
            academic_status,
            primary_role,
            friend_code,
            is_reviewer,
            consents,
            signup_source,
            score_version,
            onboarding_status,
            onboarding_completed_at,
            onboarding_bio_checked,
            onboarding_bio_bonus,
            email_confirmed_at,
            last_active_at,
            inactivity_penalty_applied
        ) VALUES (
            NEW.id,
            v_pending.name,
            v_pending.normalized_name,
            v_pending.email,
            NULL,
            v_pending.department,
            v_pending.grade,
            NULL,
            v_pending.academic_status,
            v_pending.primary_role,
            substr(replace(NEW.id::text, '-', ''), 1, 24),
            FALSE,
            v_pending.consents,
            'SIGNUP',
            2,
            'PENDING',
            NULL,
            FALSE,
            0,
            NEW.email_confirmed_at,
            now(),
            FALSE
        );
    EXCEPTION
        WHEN unique_violation THEN
            RAISE EXCEPTION 'nickname_unavailable' USING ERRCODE = '23505';
    END;

    INSERT INTO dalrigi.portfolio_summary (
        user_id,
        keywords,
        personal_score,
        peer_rating,
        keywords_updated_at,
        score_updated_at
    ) VALUES (
        NEW.id,
        '[]'::jsonb,
        45.0,
        NULL,
        now(),
        now()
    );

    INSERT INTO dalrigi.school_verifications (
        verification_id,
        user_id,
        school,
        status,
        evidence,
        requested_at
    ) VALUES (
        gen_random_uuid(),
        NEW.id,
        v_pending.school_id,
        'PENDING',
        v_pending.evidence,
        now()
    );

    UPDATE dalrigi.pending_signups
    SET status = 'CONSUMED',
        consumed_user_id = NEW.id,
        consumed_at = now(),
        evidence = NULL,
        response_status = 202,
        response_body = '{"status":"EMAIL_CONFIRMATION_REQUIRED"}'::jsonb
    WHERE signup_ref = v_ref;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION dalrigi.handle_auth_user_confirmed()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = dalrigi, pg_temp
AS $$
BEGIN
    UPDATE dalrigi.users
    SET email_confirmed_at = NEW.email_confirmed_at
    WHERE user_id = NEW.id
      AND email_confirmed_at IS NULL;
    RETURN NEW;
END;
$$;
"""

ATTACH_TRIGGERS_SQL = """
DO $$
BEGIN
    IF to_regclass('auth.users') IS NOT NULL THEN
        DROP TRIGGER IF EXISTS trg_dalrigi_auth_user_signup ON auth.users;
        CREATE TRIGGER trg_dalrigi_auth_user_signup
            AFTER INSERT ON auth.users
            FOR EACH ROW
            EXECUTE FUNCTION dalrigi.handle_auth_user_signup();

        DROP TRIGGER IF EXISTS trg_dalrigi_auth_user_confirmed ON auth.users;
        CREATE TRIGGER trg_dalrigi_auth_user_confirmed
            AFTER UPDATE OF email_confirmed_at ON auth.users
            FOR EACH ROW
            WHEN (OLD.email_confirmed_at IS NULL AND NEW.email_confirmed_at IS NOT NULL)
            EXECUTE FUNCTION dalrigi.handle_auth_user_confirmed();
    END IF;
END;
$$;
"""


def upgrade():
    op.execute("""
        ALTER TABLE dalrigi.users
            ALTER COLUMN school TYPE VARCHAR(160),
            DROP CONSTRAINT user_academic_status_valid,
            ADD CONSTRAINT user_academic_status_valid
                CHECK (academic_status IN ('ENROLLED', 'LEAVE_OF_ABSENCE', 'GRADUATED', 'EXPECTED_GRADUATION')),
            ADD COLUMN normalized_name VARCHAR(80),
            ADD COLUMN signup_source VARCHAR(24) NOT NULL DEFAULT 'LEGACY',
            ADD COLUMN score_version INTEGER NOT NULL DEFAULT 1,
            ADD COLUMN onboarding_status VARCHAR(24) NOT NULL DEFAULT 'COMPLETED',
            ADD COLUMN onboarding_completed_at TIMESTAMPTZ,
            ADD COLUMN onboarding_bio_checked BOOLEAN NOT NULL DEFAULT FALSE,
            ADD COLUMN onboarding_bio_bonus DOUBLE PRECISION NOT NULL DEFAULT 0,
            ADD COLUMN email_confirmed_at TIMESTAMPTZ DEFAULT now(),
            ADD COLUMN last_active_at TIMESTAMPTZ NOT NULL DEFAULT now(),
            ADD COLUMN inactivity_penalty_applied BOOLEAN NOT NULL DEFAULT FALSE,
            ADD CONSTRAINT user_signup_source_valid CHECK (signup_source IN ('LEGACY', 'SIGNUP')),
            ADD CONSTRAINT user_onboarding_status_valid CHECK (onboarding_status IN ('PENDING', 'COMPLETED')),
            ADD CONSTRAINT user_score_version_valid CHECK (score_version IN (1, 2))
    """)

    op.execute("""
        WITH normalized AS (
            SELECT
                user_id,
                lower(regexp_replace(btrim(name), '[[:space:]]+', ' ', 'g')) AS norm,
                count(*) OVER (PARTITION BY lower(regexp_replace(btrim(name), '[[:space:]]+', ' ', 'g'))) AS cnt
            FROM dalrigi.users
        )
        UPDATE dalrigi.users u
        SET normalized_name = CASE WHEN n.cnt = 1 AND n.norm <> '' THEN n.norm ELSE NULL END
        FROM normalized n
        WHERE u.user_id = n.user_id
    """)

    op.execute("""
        CREATE UNIQUE INDEX uq_users_normalized_name
            ON dalrigi.users (normalized_name)
            WHERE normalized_name IS NOT NULL
    """)

    op.execute("""
        ALTER TABLE dalrigi.school_verifications
            ALTER COLUMN school TYPE VARCHAR(160)
    """)

    op.execute("""
        ALTER TABLE dalrigi.portfolio_items
            ADD COLUMN created_during_onboarding BOOLEAN NOT NULL DEFAULT FALSE,
            ADD COLUMN content_fingerprint VARCHAR(64),
            ADD COLUMN idempotency_key VARCHAR(128)
    """)

    op.execute("""
        CREATE UNIQUE INDEX uq_portfolio_item_idempotency
            ON dalrigi.portfolio_items (user_id, idempotency_key)
            WHERE idempotency_key IS NOT NULL
    """)

    op.execute("""
        CREATE TABLE dalrigi.portfolio_update_events (
            event_id UUID PRIMARY KEY,
            user_id UUID NOT NULL REFERENCES dalrigi.users (user_id),
            item_id UUID NOT NULL,
            content_fingerprint VARCHAR(64) NOT NULL,
            idempotency_key VARCHAR(128),
            created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
            CONSTRAINT uq_portfolio_update_fingerprint UNIQUE (user_id, item_id, content_fingerprint)
        )
    """)
    op.execute("CREATE INDEX ix_dalrigi_portfolio_update_events_user_id ON dalrigi.portfolio_update_events (user_id)")
    op.execute("CREATE INDEX ix_dalrigi_portfolio_update_events_item_id ON dalrigi.portfolio_update_events (item_id)")
    op.execute("""
        CREATE UNIQUE INDEX uq_portfolio_update_idempotency
            ON dalrigi.portfolio_update_events (user_id, idempotency_key)
            WHERE idempotency_key IS NOT NULL
    """)

    op.execute("""
        CREATE TABLE dalrigi.pending_signups (
            signup_ref UUID PRIMARY KEY,
            idempotency_key VARCHAR(128),
            request_hash VARCHAR(64) NOT NULL,
            email VARCHAR(320) NOT NULL,
            normalized_email VARCHAR(320) NOT NULL,
            name VARCHAR(80) NOT NULL,
            normalized_name VARCHAR(80) NOT NULL,
            school_id VARCHAR(160) NOT NULL,
            department VARCHAR(100) NOT NULL,
            grade INTEGER NOT NULL CONSTRAINT pending_signup_grade_range CHECK (grade BETWEEN 1 AND 6),
            academic_status VARCHAR(24) NOT NULL CONSTRAINT pending_signup_academic_status_valid
                CHECK (academic_status IN ('ENROLLED', 'LEAVE_OF_ABSENCE', 'GRADUATED', 'EXPECTED_GRADUATION')),
            primary_role VARCHAR(40) NOT NULL,
            consents JSONB NOT NULL DEFAULT '{}'::jsonb,
            evidence BYTEA,
            evidence_sha256 VARCHAR(64) NOT NULL,
            evidence_mime VARCHAR(64) NOT NULL,
            status VARCHAR(24) NOT NULL DEFAULT 'PENDING' CONSTRAINT pending_signup_status_valid
                CHECK (status IN ('PENDING', 'CONSUMED', 'EXISTING_ACCOUNT', 'FAILED', 'EXPIRED')),
            response_status INTEGER,
            response_body JSONB,
            consumed_user_id UUID,
            created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
            expires_at TIMESTAMPTZ NOT NULL,
            consumed_at TIMESTAMPTZ
        )
    """)
    op.execute("""
        CREATE UNIQUE INDEX uq_pending_signups_idempotency_key
            ON dalrigi.pending_signups (idempotency_key)
            WHERE idempotency_key IS NOT NULL
    """)
    op.execute("CREATE INDEX ix_pending_signups_email ON dalrigi.pending_signups (normalized_email, created_at)")
    op.execute("CREATE INDEX ix_pending_signups_expires_at ON dalrigi.pending_signups (status, expires_at)")

    op.execute(TRIGGER_FUNCTIONS_SQL)
    op.execute(ATTACH_TRIGGERS_SQL)


def downgrade():
    op.execute("""
        DO $$
        BEGIN
            IF to_regclass('auth.users') IS NOT NULL THEN
                DROP TRIGGER IF EXISTS trg_dalrigi_auth_user_confirmed ON auth.users;
                DROP TRIGGER IF EXISTS trg_dalrigi_auth_user_signup ON auth.users;
            END IF;
        END;
        $$;
    """)
    op.execute("DROP FUNCTION IF EXISTS dalrigi.handle_auth_user_confirmed()")
    op.execute("DROP FUNCTION IF EXISTS dalrigi.handle_auth_user_signup()")

    op.drop_table("pending_signups", schema="dalrigi")
    op.drop_table("portfolio_update_events", schema="dalrigi")

    op.execute("DROP INDEX dalrigi.uq_portfolio_item_idempotency")
    op.execute("""
        ALTER TABLE dalrigi.portfolio_items
            DROP COLUMN idempotency_key,
            DROP COLUMN content_fingerprint,
            DROP COLUMN created_during_onboarding
    """)

    op.execute("ALTER TABLE dalrigi.school_verifications ALTER COLUMN school TYPE VARCHAR(40)")
    op.execute("DROP INDEX dalrigi.uq_users_normalized_name")
    op.execute("""
        ALTER TABLE dalrigi.users
            DROP CONSTRAINT user_score_version_valid,
            DROP CONSTRAINT user_onboarding_status_valid,
            DROP CONSTRAINT user_signup_source_valid,
            DROP COLUMN inactivity_penalty_applied,
            DROP COLUMN last_active_at,
            DROP COLUMN email_confirmed_at,
            DROP COLUMN onboarding_bio_bonus,
            DROP COLUMN onboarding_bio_checked,
            DROP COLUMN onboarding_completed_at,
            DROP COLUMN onboarding_status,
            DROP COLUMN score_version,
            DROP COLUMN signup_source,
            DROP COLUMN normalized_name,
            DROP CONSTRAINT user_academic_status_valid,
            ADD CONSTRAINT user_academic_status_valid
                CHECK (academic_status IN ('ENROLLED', 'LEAVE_OF_ABSENCE', 'GRADUATED')),
            ALTER COLUMN school TYPE VARCHAR(40)
    """)

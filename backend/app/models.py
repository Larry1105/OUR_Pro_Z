from datetime import datetime
from uuid import UUID, uuid4

from sqlalchemy import CheckConstraint, DateTime, ForeignKey, ForeignKeyConstraint, Index
from sqlalchemy import LargeBinary, String, Text, UniqueConstraint, func, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.db import Base


class User(Base):
    __tablename__ = "users"
    __table_args__ = (
        CheckConstraint("grade BETWEEN 1 AND 6", name="user_grade_range"),
        CheckConstraint(
            "academic_status IN ('ENROLLED', 'LEAVE_OF_ABSENCE', 'GRADUATED', 'EXPECTED_GRADUATION')",
            name="user_academic_status_valid",
        ),
        CheckConstraint(
            "signup_source IN ('LEGACY', 'SIGNUP')",
            name="user_signup_source_valid",
        ),
        CheckConstraint(
            "onboarding_status IN ('PENDING', 'COMPLETED')",
            name="user_onboarding_status_valid",
        ),
        CheckConstraint(
            "score_version IN (1, 2)",
            name="user_score_version_valid",
        ),
        Index(
            "uq_users_normalized_name",
            "normalized_name",
            unique=True,
            postgresql_where=text("normalized_name IS NOT NULL"),
        ),
    )

    user_id: Mapped[UUID] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(80))
    normalized_name: Mapped[str | None] = mapped_column(String(80))
    email: Mapped[str] = mapped_column(String(320))
    school: Mapped[str | None] = mapped_column(String(160))
    department: Mapped[str | None] = mapped_column(String(100))
    grade: Mapped[int | None]
    bio: Mapped[str | None] = mapped_column(Text)
    academic_status: Mapped[str | None] = mapped_column(String(24))
    primary_role: Mapped[str | None] = mapped_column(String(40))
    friend_code: Mapped[str] = mapped_column(String(24), unique=True)
    is_reviewer: Mapped[bool] = mapped_column(default=False)
    consents: Mapped[dict] = mapped_column(JSONB, default=dict)
    signup_source: Mapped[str] = mapped_column(String(24), default="LEGACY", server_default="LEGACY")
    score_version: Mapped[int] = mapped_column(default=1, server_default=text("1"))
    onboarding_status: Mapped[str] = mapped_column(String(24), default="COMPLETED", server_default="COMPLETED")
    onboarding_completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    onboarding_bio_checked: Mapped[bool] = mapped_column(default=False, server_default=text("false"))
    onboarding_bio_bonus: Mapped[float] = mapped_column(default=0.0, server_default=text("0"))
    email_confirmed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), server_default=func.now())
    last_active_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    inactivity_penalty_applied: Mapped[bool] = mapped_column(default=False, server_default=text("false"))
    portfolio_links: Mapped[list[str]] = mapped_column(JSONB, default=list, server_default=text("'[]'::jsonb"))


class PendingSignup(Base):
    __tablename__ = "pending_signups"
    __table_args__ = (
        CheckConstraint("grade BETWEEN 1 AND 6", name="pending_signup_grade_range"),
        CheckConstraint(
            "academic_status IN ('ENROLLED', 'LEAVE_OF_ABSENCE', 'GRADUATED', 'EXPECTED_GRADUATION')",
            name="pending_signup_academic_status_valid",
        ),
        CheckConstraint(
            "status IN ('PENDING', 'CONSUMED', 'EXISTING_ACCOUNT', 'FAILED', 'EXPIRED')",
            name="pending_signup_status_valid",
        ),
        Index(
            "uq_pending_signups_idempotency_key",
            "idempotency_key",
            unique=True,
            postgresql_where=text("idempotency_key IS NOT NULL"),
        ),
        Index("ix_pending_signups_email", "normalized_email", "created_at"),
        Index("ix_pending_signups_expires_at", "status", "expires_at"),
    )

    signup_ref: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    idempotency_key: Mapped[str | None] = mapped_column(String(128))
    request_hash: Mapped[str] = mapped_column(String(64))
    email: Mapped[str] = mapped_column(String(320))
    normalized_email: Mapped[str] = mapped_column(String(320))
    name: Mapped[str] = mapped_column(String(80))
    normalized_name: Mapped[str] = mapped_column(String(80))
    school_id: Mapped[str] = mapped_column(String(160))
    department: Mapped[str] = mapped_column(String(100))
    grade: Mapped[int]
    academic_status: Mapped[str] = mapped_column(String(24))
    primary_role: Mapped[str] = mapped_column(String(40))
    consents: Mapped[dict] = mapped_column(JSONB, default=dict)
    evidence: Mapped[bytes | None] = mapped_column(LargeBinary, deferred=True)
    evidence_sha256: Mapped[str] = mapped_column(String(64))
    evidence_mime: Mapped[str] = mapped_column(String(64))
    status: Mapped[str] = mapped_column(String(24), default="PENDING", server_default="PENDING")
    response_status: Mapped[int | None]
    response_body: Mapped[dict | None] = mapped_column(JSONB(none_as_null=True))
    consumed_user_id: Mapped[UUID | None]
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    consumed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class SchoolVerification(Base):
    __tablename__ = "school_verifications"
    __table_args__ = (
        Index("uq_school_pending", "user_id", unique=True, postgresql_where=text("status = 'PENDING'")),
        Index("ix_school_review_queue", "status", "requested_at"),
    )

    verification_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), index=True)
    school: Mapped[str] = mapped_column(String(160))
    status: Mapped[str] = mapped_column(String(16), default="PENDING")
    evidence: Mapped[bytes] = mapped_column(LargeBinary, deferred=True)
    requested_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    reviewed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    reviewer_id: Mapped[UUID | None] = mapped_column(ForeignKey("users.user_id"))
    review_note: Mapped[str | None] = mapped_column(String(500))


class PortfolioItem(Base):
    __tablename__ = "portfolio_items"
    __table_args__ = (
        Index(
            "uq_portfolio_item_idempotency",
            "user_id",
            "idempotency_key",
            unique=True,
            postgresql_where=text("idempotency_key IS NOT NULL"),
        ),
    )

    item_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), index=True)
    title: Mapped[str] = mapped_column(String(120))
    source_file_ref: Mapped[str | None] = mapped_column(String(500))
    raw_text: Mapped[str] = mapped_column(Text)
    normalized_text: Mapped[dict | None] = mapped_column(JSONB(none_as_null=True))
    revision: Mapped[UUID] = mapped_column(default=uuid4)
    created_during_onboarding: Mapped[bool] = mapped_column(default=False, server_default=text("false"))
    content_fingerprint: Mapped[str | None] = mapped_column(String(64))
    idempotency_key: Mapped[str | None] = mapped_column(String(128))
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class PortfolioUpdateEvent(Base):
    __tablename__ = "portfolio_update_events"
    __table_args__ = (
        UniqueConstraint("user_id", "item_id", "content_fingerprint", name="uq_portfolio_update_fingerprint"),
        Index(
            "uq_portfolio_update_idempotency",
            "user_id",
            "idempotency_key",
            unique=True,
            postgresql_where=text("idempotency_key IS NOT NULL"),
        ),
    )

    event_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), index=True)
    item_id: Mapped[UUID] = mapped_column(index=True)
    content_fingerprint: Mapped[str] = mapped_column(String(64))
    idempotency_key: Mapped[str | None] = mapped_column(String(128))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class PortfolioSummary(Base):
    __tablename__ = "portfolio_summary"
    __table_args__ = (
        CheckConstraint("personal_score BETWEEN 0 AND 100", name="personal_score_range"),
        CheckConstraint("peer_rating BETWEEN 1 AND 5", name="peer_rating_range"),
    )

    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), primary_key=True)
    keywords: Mapped[list[str]] = mapped_column(JSONB, default=list)
    bio_analysis: Mapped[dict | None] = mapped_column(JSONB(none_as_null=True))
    personal_score: Mapped[float] = mapped_column(default=50)
    peer_rating: Mapped[float | None]
    keywords_updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    score_updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class UserCertification(Base):
    __tablename__ = "user_certifications"
    __table_args__ = (
        CheckConstraint("difficulty_score >= 1 AND difficulty_score <= 5", name="certification_difficulty_range"),
    )

    certification_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), index=True)
    name: Mapped[str] = mapped_column(String(120))
    category: Mapped[str] = mapped_column(String(60), default="기타", server_default="기타")
    difficulty_score: Mapped[float]
    acquired_at: Mapped[str | None] = mapped_column(String(10))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class Friendship(Base):
    __tablename__ = "friendships"
    __table_args__ = (
        CheckConstraint("user_a_id < user_b_id", name="ordered_friend_pair"),
        CheckConstraint("requester_user_id IN (user_a_id, user_b_id)", name="friend_requester_in_pair"),
        Index("ix_friendships_user_b", "user_b_id"),
    )

    user_a_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), primary_key=True)
    user_b_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), primary_key=True)
    requester_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    status: Mapped[str] = mapped_column(String(16), default="PENDING")
    requested_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class MatchRequest(Base):
    __tablename__ = "match_requests"
    __table_args__ = (
        CheckConstraint(
            "min_team_size >= 2 AND max_team_size <= 8 AND min_team_size <= max_team_size",
            name="match_team_size_range",
        ),
        CheckConstraint(
            "min_personal_score IS NULL OR (min_personal_score BETWEEN 0 AND 100)",
            name="match_min_personal_score_range",
        ),
        CheckConstraint(
            "max_personal_score IS NULL OR (max_personal_score BETWEEN 0 AND 100)",
            name="match_max_personal_score_range",
        ),
        CheckConstraint(
            "min_personal_score IS NULL OR max_personal_score IS NULL OR min_personal_score <= max_personal_score",
            name="match_personal_score_order",
        ),
        Index("ix_match_queue", "status", "next_attempt_at", "requested_at"),
        Index("ix_match_leases", "status", "lease_until"),
    )

    request_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    requester_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), index=True)
    region_filter: Mapped[str] = mapped_column(String(16))
    grade_filter: Mapped[list[int]] = mapped_column(JSONB)
    department_filter: Mapped[list[str] | None] = mapped_column(JSONB(none_as_null=True))
    role_filter: Mapped[list[str] | None] = mapped_column(JSONB(none_as_null=True))
    min_personal_score: Mapped[int | None]
    max_personal_score: Mapped[int | None]
    keywords: Mapped[list[str]] = mapped_column(JSONB)
    min_team_size: Mapped[int]
    max_team_size: Mapped[int]
    status: Mapped[str] = mapped_column(String(16), default="DRAFT")
    requested_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    lease_token: Mapped[UUID | None]
    lease_until: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    next_attempt_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    attempts: Mapped[int] = mapped_column(default=0)
    failure_reason: Mapped[str | None] = mapped_column(String(64))


class MatchMember(Base):
    __tablename__ = "match_request_members"

    request_id: Mapped[UUID] = mapped_column(ForeignKey("match_requests.request_id"), primary_key=True)
    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), primary_key=True, index=True)


class ActiveReservation(Base):
    __tablename__ = "active_match_reservations"
    __table_args__ = (
        ForeignKeyConstraint(
            ["request_id", "user_id"], ["match_request_members.request_id", "match_request_members.user_id"]
        ),
    )

    user_id: Mapped[UUID] = mapped_column(primary_key=True)
    request_id: Mapped[UUID] = mapped_column(index=True)


class MatchInvite(Base):
    __tablename__ = "match_request_invites"

    request_id: Mapped[UUID] = mapped_column(ForeignKey("match_requests.request_id"), primary_key=True)
    invitee_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), primary_key=True, index=True)
    status: Mapped[str] = mapped_column(String(16), default="PENDING")
    invited_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    responded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class MatchProposal(Base):
    __tablename__ = "match_proposals"
    __table_args__ = (Index("ix_proposal_expiry", "status", "expires_at"),)

    proposal_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    status: Mapped[str] = mapped_column(String(16), default="PENDING")
    proposed_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    reason: Mapped[str] = mapped_column(String(300))


class ProposalRequest(Base):
    __tablename__ = "match_proposal_requests"

    proposal_id: Mapped[UUID] = mapped_column(ForeignKey("match_proposals.proposal_id"), primary_key=True)
    request_id: Mapped[UUID] = mapped_column(ForeignKey("match_requests.request_id"), primary_key=True, unique=True)
    response_status: Mapped[str] = mapped_column(String(16), default="PENDING")
    responded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class Team(Base):
    __tablename__ = "teams"
    __table_args__ = (
        CheckConstraint("status IN ('ACTIVE', 'COMPLETED', 'DISBANDED')", name="team_status_valid"),
        CheckConstraint("rematch_status IN ('NONE', 'SEARCHING')", name="team_rematch_status_valid"),
        CheckConstraint("capacity >= 2 AND capacity <= 8", name="team_capacity_range"),
    )

    team_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    proposal_id: Mapped[UUID] = mapped_column(ForeignKey("match_proposals.proposal_id"), unique=True)
    keywords: Mapped[list[str]] = mapped_column(JSONB)
    confirmed_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    status: Mapped[str] = mapped_column(String(24), default="ACTIVE", server_default="ACTIVE")
    capacity: Mapped[int] = mapped_column(default=4, server_default=text("4"))
    vacant_roles: Mapped[list[str]] = mapped_column(JSONB, default=list, server_default=text("'[]'::jsonb"))
    rematch_status: Mapped[str] = mapped_column(String(24), default="NONE", server_default="NONE")
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    evaluation_deadline: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    evaluations_settled_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    disbanded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    disband_reason: Mapped[str | None] = mapped_column(String(500))


class TeamMember(Base):
    __tablename__ = "team_members"

    team_id: Mapped[UUID] = mapped_column(ForeignKey("teams.team_id"), primary_key=True)
    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), primary_key=True, index=True)
    joined_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))


class TeamActionVote(Base):
    __tablename__ = "team_action_votes"
    __table_args__ = (
        CheckConstraint("action IN ('COMPLETE', 'DISBAND')", name="team_action_vote_action_valid"),
    )

    team_id: Mapped[UUID] = mapped_column(ForeignKey("teams.team_id"), primary_key=True)
    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), primary_key=True)
    action: Mapped[str] = mapped_column(String(16), primary_key=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class TeamRating(Base):
    __tablename__ = "team_ratings"
    __table_args__ = (
        UniqueConstraint("team_id", "rater_user_id", "ratee_user_id", name="uq_team_rating_users"),
        CheckConstraint("score BETWEEN 1 AND 5", name="team_rating_score_range"),
        CheckConstraint("rater_user_id <> ratee_user_id", name="team_rating_distinct_users"),
    )

    rating_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    team_id: Mapped[UUID] = mapped_column(ForeignKey("teams.team_id"), index=True)
    rater_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    ratee_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), index=True)
    score: Mapped[int]
    comment: Mapped[str | None] = mapped_column(String(500))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class ProposalMessage(Base):
    __tablename__ = "proposal_messages"
    __table_args__ = (Index("ix_proposal_messages_created_at", "proposal_id", "created_at"),)

    message_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    proposal_id: Mapped[UUID] = mapped_column(ForeignKey("match_proposals.proposal_id"), index=True)
    sender_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    content: Mapped[str] = mapped_column(String(2000))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class TeamMessage(Base):
    __tablename__ = "team_messages"
    __table_args__ = (Index("ix_team_messages_created_at", "team_id", "created_at"),)

    message_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    team_id: Mapped[UUID] = mapped_column(ForeignKey("teams.team_id"), index=True)
    sender_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    content: Mapped[str] = mapped_column(String(2000))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class TeamReport(Base):
    __tablename__ = "team_reports"
    __table_args__ = (
        CheckConstraint("reporter_user_id <> reported_user_id", name="team_report_distinct_users"),
        CheckConstraint(
            "status IN ('RECEIVED', 'IN_REVIEW', 'RESOLVED', 'DISMISSED')",
            name="team_report_status_valid",
        ),
        Index("ix_team_reports_status_created_at", "status", "created_at"),
    )

    report_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    team_id: Mapped[UUID] = mapped_column(ForeignKey("teams.team_id"), index=True)
    reporter_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    reported_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), index=True)
    reason: Mapped[str] = mapped_column(String(120))
    keywords: Mapped[list[str]] = mapped_column(JSONB, default=list, server_default=text("'[]'::jsonb"))
    description: Mapped[str] = mapped_column(String(2000))
    status: Mapped[str] = mapped_column(String(24), default="RECEIVED", server_default="RECEIVED")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    reviewer_id: Mapped[UUID | None] = mapped_column(ForeignKey("users.user_id"))
    resolution_note: Mapped[str | None] = mapped_column(String(500))
    resolved_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class UserSanction(Base):
    __tablename__ = "user_sanctions"
    __table_args__ = (
        CheckConstraint("sanction_type IN ('WARNING','TEMPORARY','PERMANENT')", name="sanction_type_valid"),
        CheckConstraint("scope = 'ALL'", name="sanction_scope_valid"),
        CheckConstraint("(sanction_type = 'TEMPORARY') = (ends_at IS NOT NULL)", name="sanction_duration"),
        CheckConstraint("ends_at IS NULL OR ends_at > starts_at", name="sanction_period"),
        CheckConstraint("user_id <> admin_id", name="sanction_distinct_users"),
        Index("ix_sanctions_user_start", "user_id", "starts_at"),
    )

    sanction_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    admin_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    report_id: Mapped[UUID | None] = mapped_column(ForeignKey("team_reports.report_id"), unique=True)
    sanction_type: Mapped[str] = mapped_column(String(16))
    scope: Mapped[str] = mapped_column(String(16), default="ALL")
    reason: Mapped[str] = mapped_column(String(500))
    starts_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    ends_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    revoked_by: Mapped[UUID | None] = mapped_column(ForeignKey("users.user_id"))
    revoke_reason: Mapped[str | None] = mapped_column(String(500))
    acknowledged_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    @classmethod
    def active(cls, instant):
        return (
            (cls.sanction_type != "WARNING") & cls.revoked_at.is_(None)
            & (cls.starts_at <= instant) & (cls.ends_at.is_(None) | (cls.ends_at > instant))
        )


class Notification(Base):
    __tablename__ = "notifications"
    __table_args__ = (
        Index("ix_notification_inbox", "user_id", "created_at"),
        Index("uq_notification_event", "user_id", "proposal_id", "kind", unique=True),
    )

    notification_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    proposal_id: Mapped[UUID] = mapped_column(ForeignKey("match_proposals.proposal_id"))
    team_id: Mapped[UUID | None] = mapped_column(ForeignKey("teams.team_id"))
    kind: Mapped[str] = mapped_column(String(24))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class TeamDeliverable(Base):
    __tablename__ = "team_deliverables"
    __table_args__ = (Index("ix_team_deliverables_team", "team_id", "submitted_at"),)

    deliverable_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    team_id: Mapped[UUID] = mapped_column(ForeignKey("teams.team_id"), index=True)
    submitted_by: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    title: Mapped[str] = mapped_column(String(160))
    description: Mapped[str | None] = mapped_column(String(2000))
    file_name: Mapped[str | None] = mapped_column(String(255))
    file_mime: Mapped[str | None] = mapped_column(String(100))
    file_bytes: Mapped[bytes | None] = mapped_column(LargeBinary, deferred=True)
    file_size: Mapped[int] = mapped_column(default=0, server_default=text("0"))
    submitted_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class TeamJoinRequest(Base):
    __tablename__ = "team_join_requests"
    __table_args__ = (
        CheckConstraint("status IN ('PENDING', 'APPROVED', 'REJECTED')", name="team_join_request_status_valid"),
        Index("ix_team_join_requests_team", "team_id", "created_at"),
    )

    request_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    team_id: Mapped[UUID] = mapped_column(ForeignKey("teams.team_id"), index=True)
    applicant_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), index=True)
    status: Mapped[str] = mapped_column(String(16), default="PENDING", server_default="PENDING")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    decided_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class TeamJoinApproval(Base):
    __tablename__ = "team_join_approvals"
    __table_args__ = (
        CheckConstraint("status IN ('PENDING', 'ACCEPTED', 'REJECTED')", name="team_join_approval_status_valid"),
    )

    request_id: Mapped[UUID] = mapped_column(ForeignKey("team_join_requests.request_id"), primary_key=True)
    approver_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), primary_key=True)
    status: Mapped[str] = mapped_column(String(16), default="PENDING", server_default="PENDING")
    responded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class TeamInvite(Base):
    __tablename__ = "team_invites"
    __table_args__ = (
        CheckConstraint("status IN ('PENDING', 'ACCEPTED', 'REJECTED')", name="team_invite_status_valid"),
        Index("ix_team_invites_invitee", "invitee_user_id", "created_at"),
    )

    invite_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    team_id: Mapped[UUID] = mapped_column(ForeignKey("teams.team_id"), index=True)
    inviter_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    invitee_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"), index=True)
    status: Mapped[str] = mapped_column(String(16), default="PENDING", server_default="PENDING")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    responded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class TeamRecruitment(Base):
    __tablename__ = "team_recruitments"
    __table_args__ = (
        CheckConstraint("method IN ('REMATCH', 'POST', 'INVITE_CODE')", name="team_recruitment_method_valid"),
        Index("ix_team_recruitments_team", "team_id", "created_at"),
    )

    recruitment_id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    team_id: Mapped[UUID] = mapped_column(ForeignKey("teams.team_id"), index=True)
    requester_user_id: Mapped[UUID] = mapped_column(ForeignKey("users.user_id"))
    method: Mapped[str] = mapped_column(String(24))
    roles: Mapped[list[str]] = mapped_column(JSONB, default=list, server_default=text("'[]'::jsonb"))
    status: Mapped[str] = mapped_column(String(24), default="ACTIVE", server_default="ACTIVE")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

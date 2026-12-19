from datetime import date, datetime
import re
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, field_validator, model_validator

from app.local_model import sanitize, sanitize_keyword
from app.policy import MAX_TEAM_SIZE, SCHOOL_REGIONS, SIGNUP_ALLOWED_ROLES
from app.schools import is_valid_catalog_school_department

ShortText = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=80)]
SchoolText = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=160)]
Keyword = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=60)]
TagText = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=40)]
Grade = Annotated[int, Field(ge=1, le=6)]
AcademicStatus = Literal["ENROLLED", "LEAVE_OF_ABSENCE", "GRADUATED", "EXPECTED_GRADUATION"]
Bio = Annotated[str, Field(max_length=3000)]
PrimaryRole = Annotated[str, Field(max_length=40)]

EMAIL_PATTERN = re.compile(r"^[^\s@]+@[^\s@]+\.[^\s@]+$")
PASSWORD_LETTER = re.compile(r"[A-Za-z]")
PASSWORD_DIGIT = re.compile(r"[0-9]")
PASSWORD_SPECIAL = re.compile(r"[^A-Za-z0-9\s]")


class Input(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class Output(BaseModel):
    model_config = ConfigDict(from_attributes=True)


class Credentials(Input):
    email: Annotated[str, Field(min_length=3, max_length=320)]
    password: Annotated[str, StringConstraints(strip_whitespace=False, min_length=1, max_length=256)]


class AccessToken(Output):
    access_token: str
    token_type: str
    expires_in: int


class Consent(Input):
    policy_version: ShortText
    accepted: bool


def known_school(value: str | None):
    if value is not None and value not in SCHOOL_REGIONS:
        raise ValueError("unknown school")
    return value


class BioAnalysisInput(Input):
    strength_roles: Annotated[list[TagText], Field(max_length=12)] = Field(default_factory=list)
    interest_projects: Annotated[list[TagText], Field(max_length=12)] = Field(default_factory=list)
    collaboration_styles: Annotated[list[TagText], Field(max_length=12)] = Field(default_factory=list)
    keywords: Annotated[list[Keyword], Field(max_length=20)] | None = None


class BioAnalysis(Output):
    strength_roles: list[str] = Field(default_factory=list)
    interest_projects: list[str] = Field(default_factory=list)
    collaboration_styles: list[str] = Field(default_factory=list)
    keywords: list[str] = Field(default_factory=list)


class ProfilePatch(Input):
    name: ShortText | None = None
    school: SchoolText | None = None
    department: Annotated[str, Field(min_length=1, max_length=100)] | None = None
    grade: Grade | None = None
    consent: Consent | None = None
    bio: Bio | None = None
    bio_analysis: BioAnalysisInput | None = None
    academic_status: AcademicStatus | None = None
    primary_role: PrimaryRole | None = None

    _check_school = field_validator("school")(known_school)


class ScoreBreakdown(Output):
    score_version: int
    base_score: float
    inactivity_penalty: float
    onboarding_bio_bonus: float
    onboarding_bio_cap: float
    onboarding_project_bonus: float
    onboarding_project_cap: float
    project_bonus: float
    project_cap: float
    portfolio_update_bonus: float
    portfolio_update_cap: float
    certification_bonus: float
    certification_cap: float
    peer_delta: float
    peer_bonus_cap: float
    total_score: float


class Profile(Output):
    restriction: dict | None = None
    pending_warnings: list[dict] = []
    user_id: UUID
    name: str
    email: str
    school: str | None
    department: str | None
    grade: int | None
    friend_code: str
    is_reviewer: bool
    consents: dict[str, dict[str, bool | datetime]]
    school_verification_status: str | None
    keywords: list[str]
    personal_score: float
    peer_rating: float | None
    bio: Bio | None = None
    bio_analysis: BioAnalysis | None = None
    academic_status: AcademicStatus | None = None
    primary_role: PrimaryRole | None = None
    signup_source: Literal["LEGACY", "SIGNUP"] = "LEGACY"
    onboarding_status: Literal["PENDING", "COMPLETED"] = "COMPLETED"
    onboarding_bio_checked: bool = False
    portfolio_links: list[str] = Field(default_factory=list)
    score_breakdown: ScoreBreakdown | None = None


class PortfolioLinksInput(Input):
    links: Annotated[list[Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=500)]], Field(max_length=10)]

    @field_validator("links")
    @classmethod
    def valid_urls(cls, values: list[str]) -> list[str]:
        cleaned: list[str] = []
        seen: set[str] = set()
        for url in values:
            if not (url.startswith("http://") or url.startswith("https://")):
                raise ValueError("portfolio links must start with http:// or https://")
            if url not in seen:
                seen.add(url)
                cleaned.append(url)
        return cleaned


class PortfolioLinksView(Output):
    links: list[str] = Field(default_factory=list)


class SignupConsentItem(Input):
    policy_version: ShortText
    accepted: bool


class SignupConsents(Input):
    terms: SignupConsentItem
    privacy: SignupConsentItem
    matching_notifications: SignupConsentItem

    @model_validator(mode="after")
    def require_mandatory_consents(self):
        if not self.terms.accepted:
            raise ValueError("terms consent is required")
        if not self.privacy.accepted:
            raise ValueError("privacy consent is required")
        return self


class SignupRegistration(Input):
    email: Annotated[str, Field(min_length=3, max_length=320)]
    password: Annotated[str, StringConstraints(strip_whitespace=False, min_length=8, max_length=256)]
    school_id: SchoolText
    department: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]
    grade: Grade
    academic_status: AcademicStatus
    primary_role: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=40)]
    nickname: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=80)]
    consents: SignupConsents

    @field_validator("email")
    @classmethod
    def valid_email(cls, value: str) -> str:
        cleaned = value.strip()
        if not EMAIL_PATTERN.match(cleaned):
            raise ValueError("invalid email format")
        return cleaned

    @field_validator("password")
    @classmethod
    def valid_password(cls, value: str) -> str:
        if (
            len(value) < 8
            or not PASSWORD_LETTER.search(value)
            or not PASSWORD_DIGIT.search(value)
            or not PASSWORD_SPECIAL.search(value)
        ):
            raise ValueError("password must include letters, digits, and special characters and be at least 8 characters")
        return value

    @field_validator("primary_role")
    @classmethod
    def valid_role(cls, value: str) -> str:
        if value not in SIGNUP_ALLOWED_ROLES:
            raise ValueError("unsupported primary_role")
        return value

    @field_validator("nickname")
    @classmethod
    def valid_nickname(cls, value: str) -> str:
        collapsed = " ".join(value.split())
        if not 2 <= len(collapsed) <= 12:
            raise ValueError("nickname must be between 2 and 12 characters")
        return collapsed

    @model_validator(mode="after")
    def valid_school_department(self):
        if not is_valid_catalog_school_department(self.school_id, self.department):
            raise ValueError("school_id and department do not match catalog")
        return self


class SignupResponse(Output):
    status: Literal["EMAIL_CONFIRMATION_REQUIRED"] = "EMAIL_CONFIRMATION_REQUIRED"


class CertificationInput(Input):
    name: Annotated[str, Field(min_length=1, max_length=120)]
    category: Annotated[str, Field(min_length=1, max_length=60)] = "기타"
    difficulty_score: Annotated[float, Field(strict=True, ge=1, le=5)] | None = None
    acquired_at: Annotated[str, Field(pattern=r"^[0-9]{4}-[0-9]{2}-[0-9]{2}$")] | None = None

    @field_validator("acquired_at")
    @classmethod
    def valid_date(cls, value: str | None) -> str | None:
        if value is not None:
            date.fromisoformat(value)
        return value


class CertificationView(Output):
    certification_id: UUID
    user_id: UUID
    name: str
    category: str
    difficulty_score: float
    acquired_at: str | None
    created_at: datetime


class SchoolApplication(Input):
    school: SchoolText
    evidence_base64: Annotated[str, Field(min_length=4, max_length=2_796_204)]

    _check_school = field_validator("school")(known_school)


class SchoolDecision(Input):
    status: Literal["APPROVED", "REJECTED"]
    note: Annotated[str, Field(max_length=500)] | None = None


class SchoolReview(Output):
    verification_id: UUID
    user_id: UUID
    school: str
    status: str
    requested_at: datetime
    reviewed_at: datetime | None
    reviewer_id: UUID | None
    review_note: str | None


class PortfolioInput(Input):
    title: Annotated[str, Field(min_length=1, max_length=120)]
    raw_text: Annotated[str, Field(min_length=1, max_length=8000)]
    source_file_ref: Annotated[str, Field(min_length=1, max_length=500)] | None = None


class PortfolioPatch(PortfolioInput):
    title: Annotated[str, Field(min_length=1, max_length=120)] | None = None
    raw_text: Annotated[str, Field(min_length=1, max_length=8000)] | None = None

    @model_validator(mode="after")
    def present_values(self):
        if not self.model_fields_set or any(
            field in self.model_fields_set and getattr(self, field) is None
            for field in ("title", "raw_text")
        ):
            raise ValueError("provide fields to update and use text for title and raw_text")
        return self


class PortfolioItemView(Output):
    item_id: UUID
    title: str
    raw_text: str
    source_file_ref: str | None
    normalized_text: dict | None
    updated_at: datetime


class Target(Input):
    user_id: UUID


class Vote(Input):
    status: Literal["ACCEPTED", "REJECTED"]


class PublicProfile(Output):
    user_id: UUID
    name: str
    friend_code: str


class FriendshipView(Output):
    user_a_id: UUID
    user_b_id: UUID
    requester_user_id: UUID
    status: str
    requested_at: datetime
    updated_at: datetime


class InviteView(Output):
    request_id: UUID
    invitee_user_id: UUID
    status: str
    invited_at: datetime
    responded_at: datetime | None


class RequestInput(Input):
    region_filter: Literal["SAME_SCHOOL", "SAME_REGION"] = "SAME_REGION"
    grade_filter: Annotated[list[Grade], Field(min_length=1, max_length=6)]
    keywords: Annotated[list[Keyword], Field(min_length=1, max_length=10)]
    min_team_size: Annotated[int, Field(ge=2, le=MAX_TEAM_SIZE)] = 4
    max_team_size: Annotated[int, Field(ge=2, le=MAX_TEAM_SIZE)] = 4
    department_filter: Annotated[
        list[Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]],
        Field(max_length=20),
    ] | None = None
    role_filter: Annotated[
        list[Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=40)]],
        Field(max_length=20),
    ] | None = None
    min_personal_score: int | None = Field(default=None, ge=0, le=100)
    max_personal_score: int | None = Field(default=None, ge=0, le=100)

    @field_validator("department_filter", "role_filter")
    @staticmethod
    def clean_text_filter(values: list[str] | None) -> list[str] | None:
        unique = {}
        for value in values or ():
            unique.setdefault(value.casefold(), value)
        return list(unique.values()) or None

    @model_validator(mode="after")
    def validate_filters(self):
        if self.min_team_size > self.max_team_size:
            raise ValueError("min_team_size must be <= max_team_size")
        if (
            self.min_personal_score is not None and self.max_personal_score is not None
            and self.min_personal_score > self.max_personal_score
        ):
            raise ValueError("min_personal_score must be <= max_personal_score")
        cleaned_keywords = []
        for keyword in self.keywords:
            collapsed = " ".join(keyword.split())
            if not collapsed or sanitize_keyword(collapsed, 60) != collapsed:
                raise ValueError("keywords must be plain project terms")
            cleaned_keywords.append(collapsed.casefold())
        self.grade_filter = sorted(set(self.grade_filter))
        self.keywords = sorted(set(cleaned_keywords))
        return self


class RequestView(Output):
    request_id: UUID
    requester_user_id: UUID
    region_filter: str
    grade_filter: list[int]
    keywords: list[str]
    min_team_size: int
    max_team_size: int
    status: str
    requested_at: datetime | None
    failure_reason: str | None
    member_ids: list[UUID]
    proposal_id: UUID | None
    department_filter: Annotated[
        list[Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]],
        Field(max_length=20),
    ] | None = None
    role_filter: Annotated[
        list[Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=40)]],
        Field(max_length=20),
    ] | None = None
    min_personal_score: int | None = Field(default=None, ge=0, le=100)
    max_personal_score: int | None = Field(default=None, ge=0, le=100)

    _clean_text_filter = field_validator("department_filter", "role_filter")(RequestInput.clean_text_filter)


class ProposalParticipant(Output):
    name: str
    department: str | None
    projects: list[dict]


class ProposalParty(Output):
    response_status: str
    responded_at: datetime | None
    members: list[ProposalParticipant]


class ProposalView(Output):
    proposal_id: UUID
    status: str
    proposed_at: datetime
    expires_at: datetime
    reason: str
    team_id: UUID | None
    my_request_id: UUID
    can_respond: bool
    parties: list[ProposalParty]


class TeamParticipant(Output):
    user_id: UUID
    name: str
    joined_at: datetime


class TeamView(Output):
    team_id: UUID
    proposal_id: UUID
    keywords: list[str]
    confirmed_at: datetime
    status: str = "ACTIVE"
    capacity: int = 4
    vacant_roles: list[str] = Field(default_factory=list)
    rematch_status: str = "NONE"
    completed_at: datetime | None = None
    evaluation_deadline: datetime | None = None
    disbanded_at: datetime | None = None
    complete_vote_count: int = 0
    disband_vote_count: int = 0
    required_vote_count: int = 2
    my_votes: list[str] = Field(default_factory=list)
    members: list[TeamParticipant]


class DeliverableView(Output):
    deliverable_id: UUID
    team_id: UUID
    submitted_by: UUID
    submitted_by_name: str
    title: str
    description: str | None = None
    file_name: str | None = None
    file_mime: str | None = None
    file_size: int = 0
    submitted_at: datetime


class EvaluationMemberStatus(Output):
    user_id: UUID
    name: str
    submitted: bool


class EvaluationStatusView(Output):
    team_id: UUID
    status: str
    deadline: datetime | None = None
    days_remaining: int | None = None
    is_closed: bool = False
    members: list[EvaluationMemberStatus]


class JoinApplicantView(Output):
    user_id: UUID
    name: str
    primary_role: str | None = None
    school: str | None = None
    grade: int | None = None
    department: str | None = None
    peer_rating: float | None = None


class JoinApprovalView(Output):
    user_id: UUID
    name: str
    status: str
    responded_at: datetime | None = None


class TeamJoinRequestView(Output):
    request_id: UUID
    team_id: UUID
    applicant: JoinApplicantView
    approvals: list[JoinApprovalView]
    status: str
    created_at: datetime
    decided_at: datetime | None = None


class TeamInviteView(Output):
    invite_id: UUID
    team_id: UUID
    team_keywords: list[str]
    inviter_user_id: UUID
    inviter_name: str
    member_count: int
    capacity: int
    vacant_roles: list[str] = Field(default_factory=list)
    status: str
    created_at: datetime
    responded_at: datetime | None = None


class TeamInviteResponseView(Output):
    invite_id: UUID
    status: str
    join_request_id: UUID | None = None


class TeamRecruitmentInput(Input):
    method: Literal["REMATCH", "POST", "INVITE_CODE"]
    roles: Annotated[list[TagText], Field(max_length=10)] = Field(default_factory=list)


class TeamRecruitmentView(Output):
    recruitment_id: UUID
    team_id: UUID
    method: str
    roles: list[str] = Field(default_factory=list)
    status: str
    created_at: datetime


class TeamDisbandInput(Input):
    reason: Annotated[str, Field(max_length=500)] | None = None


class TeamLeaveView(Output):
    team_id: UUID
    left_at: datetime


class TeamRatingInput(Input):
    ratee_user_id: UUID
    score: Annotated[int, Field(strict=True, ge=1, le=5)]
    comment: Annotated[str, Field(max_length=500)] | None = None


class TeamRatingView(Output):
    rating_id: UUID
    team_id: UUID
    rater_user_id: UUID
    ratee_user_id: UUID
    score: int
    comment: str | None
    created_at: datetime


class NotificationView(Output):
    notification_id: UUID
    proposal_id: UUID
    team_id: UUID | None
    kind: str
    created_at: datetime

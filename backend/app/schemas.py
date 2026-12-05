from datetime import date, datetime
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, field_validator, model_validator

from app.local_model import sanitize
from app.policy import MAX_TEAM_SIZE, SCHOOL_REGIONS

ShortText = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=80)]
Keyword = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=60)]
Grade = Annotated[int, Field(ge=1, le=6)]
AcademicStatus = Literal["ENROLLED", "LEAVE_OF_ABSENCE", "GRADUATED"]
Bio = Annotated[str, Field(max_length=3000)]
PrimaryRole = Annotated[str, Field(max_length=40)]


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


class ProfilePatch(Input):
    name: ShortText | None = None
    school: ShortText | None = None
    department: Annotated[str, Field(min_length=1, max_length=100)] | None = None
    grade: Grade | None = None
    consent: Consent | None = None
    bio: Bio | None = None
    academic_status: AcademicStatus | None = None
    primary_role: PrimaryRole | None = None

    _check_school = field_validator("school")(known_school)


class Profile(Output):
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
    academic_status: AcademicStatus | None = None
    primary_role: PrimaryRole | None = None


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
    school: ShortText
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
        if any(sanitize(keyword, 60) != keyword for keyword in self.keywords):
            raise ValueError("keywords must be plain project terms")
        self.grade_filter = sorted(set(self.grade_filter))
        self.keywords = sorted({keyword.casefold() for keyword in self.keywords})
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
    members: list[TeamParticipant]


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

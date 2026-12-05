from dataclasses import dataclass
from uuid import UUID

from app.local_model import sanitize
from app.policy import SCHOOL_REGIONS

DEFAULT_PERSONAL_SCORE = 50.0


@dataclass(frozen=True)
class Member:
    user_id: UUID
    school: str | None
    grade: int | None
    department: str | None = None
    primary_role: str | None = None
    personal_score: float = DEFAULT_PERSONAL_SCORE


@dataclass(frozen=True)
class Party:
    request_id: UUID
    leader_id: UUID
    region_filter: str
    grades: frozenset[int]
    keywords: frozenset[str]
    min_size: int
    max_size: int
    members: tuple[Member, ...]
    department_filter: frozenset[str] | None = None
    role_filter: frozenset[str] | None = None
    min_personal_score: int | None = None
    max_personal_score: int | None = None

    @property
    def leader(self):
        return next(member for member in self.members if member.user_id == self.leader_id)


def allows(party: Party, other: Party) -> bool:
    school = party.leader.school
    region = SCHOOL_REGIONS.get(school)
    if region is None:
        return False
    departments = {value.strip().casefold() for value in party.department_filter or ()}
    roles = {value.strip().casefold() for value in party.role_filter or ()}
    for member in other.members:
        if member.grade not in party.grades:
            return False
        if party.region_filter == "SAME_SCHOOL":
            if member.school != school:
                return False
        elif SCHOOL_REGIONS.get(member.school) != region:
            return False
        if departments and ((member.department or "").strip().casefold() or None) not in departments:
            return False
        if roles and ((member.primary_role or "").strip().casefold() or None) not in roles:
            return False
        if party.min_personal_score is not None and member.personal_score < party.min_personal_score:
            return False
        if party.max_personal_score is not None and member.personal_score > party.max_personal_score:
            return False
    return True


def shared_keywords(parties):
    return frozenset.intersection(*(party.keywords for party in parties))


def eligible(parties: tuple[Party, ...]) -> bool:
    if len(parties) < 2 or not shared_keywords(parties):
        return False
    members = [member for party in parties for member in party.members]
    if len(members) != len({member.user_id for member in members}):
        return False
    return all(
        party.min_size <= len(members) <= party.max_size
        and all(allows(party, other) for other in parties if other is not party)
        for party in parties
    )


def valid_combinations(anchor: Party, candidates: list[Party], limit: int = 64):
    if not anchor.members:
        return []
    candidates = [
        party for party in candidates
        if party.members and party.keywords & anchor.keywords
        and allows(anchor, party) and allows(party, anchor)
        and len(party.members) + len(anchor.members) <= min(party.max_size, anchor.max_size)
    ]
    groups = []

    def extend(group, start, size, max_size, keywords):
        if len(group) > 1 and all(size >= party.min_size for party in group):
            if eligible(group):
                groups.append(tuple(party.request_id for party in group))
        for index in range(start, len(candidates)):
            if len(groups) >= limit:
                return
            candidate = candidates[index]
            new_size = size + len(candidate.members)
            new_max = min(max_size, candidate.max_size)
            new_keywords = keywords & candidate.keywords
            if new_size > new_max or not new_keywords:
                continue
            if any(party.min_size > new_max for party in group) or candidate.min_size > new_max:
                continue
            # The anchor's pairwise compatibility was checked before enumeration.
            if all(allows(p, candidate) and allows(candidate, p) for p in group[1:]):
                extend((*group, candidate), index + 1, new_size, new_max, new_keywords)

    extend((anchor,), 0, len(anchor.members), anchor.max_size, anchor.keywords)
    return groups


def validate_selection(output, combinations):
    if not isinstance(output, dict) or set(output) != {"party_ids", "reason"}:
        raise ValueError("invalid_model_response")
    ids, reason = output["party_ids"], output["reason"]
    if (
        not isinstance(ids, list) or any(not isinstance(value, str) for value in ids)
        or len(ids) != len(set(ids)) or frozenset(ids) not in combinations
        or not isinstance(reason, str) or not 1 <= len(reason) <= 300
        or sanitize(reason, 300) != reason
    ):
        raise ValueError("invalid_model_response")
    return ids, reason

import logging
from collections import defaultdict
from datetime import timedelta
from time import sleep
from uuid import uuid4

from sqlalchemy import select
from sqlalchemy.exc import SQLAlchemyError

from app import local_model, model_api
from app.accounts import cleanup_expired_pending_signups
from app.config import settings
from app.db import SessionLocal, now
from app.matching import DEFAULT_PERSONAL_SCORE, Member, Party, eligible, valid_combinations, validate_selection
from app.models import MatchProposal, MatchRequest, PortfolioSummary, ProposalRequest, User
from app.policy import ROLE_WEIGHTS
from app.proposals import expire_locked, notify, participants_by_request, projects_by_user, proposal_parties
from app.requests import release_reservations, reservations_for
from app.scoring import settle_expired_team_evaluations

LOGGER = logging.getLogger(__name__)
LEASE = timedelta(seconds=max(30, 2 * settings.matching_model.timeout + 10) if settings.matching_model else 30)
MAX_FAILURES = 3
CANDIDATE_LIMIT = 24


def due_requests(timestamp):
    return select(MatchRequest).where(
        MatchRequest.status == "QUEUED", MatchRequest.next_attempt_at <= timestamp
    ).order_by(MatchRequest.next_attempt_at, MatchRequest.requested_at, MatchRequest.request_id)


def claim_request(session_factory):
    with session_factory.begin() as db:
        request = db.scalar(due_requests(now()).limit(1).with_for_update(skip_locked=True))
        if request is None:
            return None
        request.status = "PROCESSING"
        request.lease_token = uuid4()
        request.lease_until = now() + LEASE
        return request.request_id, request.lease_token


def has_lease(request, token, timestamp):
    return (
        request is not None and request.status == "PROCESSING" and request.lease_token == token
        and request.lease_until is not None and request.lease_until > timestamp
    )


def requeue(db, request, timestamp, reason, retry_failure):
    request.failure_reason = reason
    request.lease_token = request.lease_until = None
    if retry_failure:
        request.attempts += 1
        if request.attempts >= MAX_FAILURES:
            request.status = "FAILED"
            request.next_attempt_at = None
            release_reservations(db, [request.request_id])
            return
    request.status = "QUEUED"
    delay = 2 ** request.attempts if retry_failure else 2
    request.next_attempt_at = timestamp + timedelta(seconds=delay)


def recover_leases(db):
    timestamp = now()
    requests = db.scalars(
        select(MatchRequest).where(MatchRequest.status == "PROCESSING", MatchRequest.lease_until <= timestamp)
        .order_by(MatchRequest.lease_until).limit(32).with_for_update(skip_locked=True)
    ).all()
    for request in requests:
        requeue(db, request, timestamp, "lease_expired", retry_failure=True)


def expire_proposals(db):
    proposals = db.scalars(
        select(MatchProposal).where(MatchProposal.status == "PENDING", MatchProposal.expires_at <= now())
        .order_by(MatchProposal.expires_at).limit(32).with_for_update(skip_locked=True)
    ).all()
    for proposal in proposals:
        expire_locked(db, proposal, proposal_parties(db, proposal.proposal_id), now())


def summaries_by_user(db, user_ids, *, lock=False):
    query = select(PortfolioSummary).where(PortfolioSummary.user_id.in_(user_ids))
    if lock:
        query = query.order_by(PortfolioSummary.user_id).with_for_update(read=True)
    return {summary.user_id: summary for summary in db.scalars(query)}


def party_from(request, people, summaries):
    members = []
    for user in people:
        summary = summaries.get(user.user_id)
        members.append(Member(
            user.user_id, user.school, user.grade,
            department=user.department,
            primary_role=user.primary_role,
            personal_score=summary.personal_score if summary is not None else DEFAULT_PERSONAL_SCORE,
        ))
    return Party(
        request.request_id, request.requester_user_id, request.region_filter, frozenset(request.grade_filter),
        frozenset(request.keywords), request.min_team_size, request.max_team_size,
        tuple(members),
        department_filter=frozenset(request.department_filter) if request.department_filter else None,
        role_filter=frozenset(request.role_filter) if request.role_filter else None,
        min_personal_score=request.min_personal_score,
        max_personal_score=request.max_personal_score,
    )


def model_payload(db, parties, summaries, combinations):
    party_ids = {party.request_id: f"p{index:02}" for index, party in enumerate(parties, start=1)}
    user_ids = {member.user_id for party in parties for member in party.members}
    projects = projects_by_user(db, user_ids)
    candidates = []
    for party in parties:
        for member in party.members:
            summary = summaries.get(member.user_id)
            relevant = sorted(
                projects[member.user_id], key=lambda project: not (party.keywords & set(project["keywords"]))
            )
            candidates.append({
                "candidate_id": f"c{len(candidates) + 1:02}",
                "party_id": party_ids[party.request_id],
                "department": local_model.sanitize(member.department or "", 100) or None,
                "projects": [local_model.public_project(project) for project in relevant[:5]],
                "keywords": local_model.safe_keywords(summary.keywords) if summary else [],
                "peer_rating": summary.peer_rating if summary else None,
            })
    payload = {
        "request_keywords": local_model.safe_keywords(list(parties[0].keywords)),
        "criteria": dict(ROLE_WEIGHTS),
        "candidates": candidates,
        "combinations": [[party_ids[request_id] for request_id in group] for group in combinations],
    }
    return payload, {alias: request_id for request_id, alias in party_ids.items()}


def load_job(session_factory, request_id, token):
    with session_factory() as db:
        anchor = db.get(MatchRequest, request_id)
        timestamp = now()
        if not has_lease(anchor, token, timestamp):
            return None
        queued = db.scalars(
            select(MatchRequest).where(
                MatchRequest.status == "QUEUED",
                # A no-candidate delay controls anchor polling. That party can still join a new anchor.
                (MatchRequest.next_attempt_at <= timestamp) | (MatchRequest.failure_reason == "no_candidates"),
            ).order_by(MatchRequest.requested_at, MatchRequest.request_id)
        ).all()
        groups = participants_by_request(db, [anchor.request_id, *(row.request_id for row in queued)])
        summaries = summaries_by_user(db, {member.user_id for group in groups.values() for member in group})
        anchor_party = party_from(anchor, groups[request_id], summaries)
        candidates = [party_from(row, groups[row.request_id], summaries) for row in queued]
        combinations = valid_combinations(anchor_party, candidates, limit=CANDIDATE_LIMIT)
        by_id = {party.request_id: party for party in [anchor_party, *candidates]}
        requested_at = {row.request_id: row.requested_at for row in [anchor, *queued]}
        fill_wait = timedelta(seconds=settings.match_fill_wait_seconds)

        def size(group):
            return sum(len(by_id[rid].members) for rid in group)

        # Until every party has waited out the fill window, only teams at the smallest max size qualify.
        combinations = sorted(
            (
                group for group in combinations
                if size(group) == min(by_id[rid].max_size for rid in group)
                or all(timestamp - requested_at[rid] >= fill_wait for rid in group)
            ),
            key=size, reverse=True,
        )
        if not combinations:
            return {}, {}
        included = {request_id for group in combinations for request_id in group}
        parties = [party for party in [anchor_party, *candidates] if party.request_id in included]
        return model_payload(db, parties, summaries, combinations)


def conclude_without_proposal(session_factory, request_id, token, reason, retry_failure):
    with session_factory.begin() as db:
        request = db.get(MatchRequest, request_id, with_for_update=True)
        timestamp = now()
        if has_lease(request, token, timestamp):
            requeue(db, request, timestamp, reason, retry_failure)


def save_proposal(session_factory, request_id, token, selected_ids, reason):
    with session_factory.begin() as db:
        ids = set(selected_ids)
        if len(ids) != len(selected_ids) or request_id not in ids:
            return None
        requests = db.scalars(
            select(MatchRequest).where(MatchRequest.request_id.in_(ids))
            .order_by(MatchRequest.request_id).with_for_update()
        ).all()
        by_id = {request.request_id: request for request in requests}
        anchor = by_id.get(request_id)
        if len(requests) != len(ids) or not has_lease(anchor, token, now()):
            return None
        others = [request for request in requests if request.request_id != request_id]
        if any(request.status != "QUEUED" for request in others):
            return None

        # Keep profile fields and stored scores stable through the final eligibility check.
        members_by_request = defaultdict(set)
        for rid, uid in reservations_for(db, ids):
            members_by_request[rid].add(uid)
        user_ids = set().union(*members_by_request.values())
        db.scalars(
            select(User).where(User.user_id.in_(user_ids)).order_by(User.user_id)
            .with_for_update(key_share=True)
        ).all()
        groups = participants_by_request(db, ids)
        summaries = summaries_by_user(db, user_ids, lock=True)
        timestamp = now()
        if not has_lease(anchor, token, timestamp):
            return None
        if any({member.user_id for member in groups[rid]} != members_by_request[rid] for rid in ids):
            return None
        parties = tuple(party_from(request, groups[request.request_id], summaries) for request in requests)
        if any(not party.members or party.leader_id not in members_by_request[party.request_id] for party in parties):
            return None
        if not eligible(parties):
            return None

        # Other requests enter PROCESSING under these locks. No external work runs in this transaction.
        for request in others:
            request.status = "PROCESSING"
        db.flush()
        proposal = MatchProposal(proposed_at=timestamp, expires_at=timestamp + timedelta(hours=24), reason=reason)
        db.add(proposal)
        db.flush()
        for request in requests:
            request.status = "PROPOSED"
            request.lease_token = request.lease_until = request.next_attempt_at = request.failure_reason = None
            db.add(ProposalRequest(proposal_id=proposal.proposal_id, request_id=request.request_id))
        notify(db, proposal.proposal_id, user_ids, "PROPOSAL_CREATED")
        return proposal.proposal_id


def run_once(session_factory=SessionLocal, model=None):
    with session_factory.begin() as db:
        expire_proposals(db)
        recover_leases(db)
        cleanup_expired_pending_signups(db)
        settle_expired_team_evaluations(db)
    claim = claim_request(session_factory)
    if claim is None:
        return None
    request_id, token = claim
    job = load_job(session_factory, request_id, token)
    if job is None:
        return None
    payload, party_ids = job
    if not payload:
        conclude_without_proposal(session_factory, request_id, token, "no_candidates", retry_failure=False)
        return None
    try:
        output = (model or model_api.choose_parties)(payload)
    except model_api.InvalidModelResponse:
        conclude_without_proposal(session_factory, request_id, token, "invalid_model_response", retry_failure=True)
        return None
    except Exception:
        LOGGER.warning("Model call failed for request %s", request_id)
        conclude_without_proposal(session_factory, request_id, token, "model_unavailable", retry_failure=True)
        return None
    try:
        selected, reason = validate_selection(output, {frozenset(group) for group in payload["combinations"]})
    except ValueError:
        conclude_without_proposal(session_factory, request_id, token, "invalid_model_response", retry_failure=True)
        return None

    proposal_id = save_proposal(session_factory, request_id, token, [party_ids[alias] for alias in selected], reason)
    if proposal_id is None:
        conclude_without_proposal(session_factory, request_id, token, "candidates_changed", retry_failure=False)
    return proposal_id


def main():
    logging.basicConfig(level=logging.INFO)
    LOGGER.info("Local matching worker started")
    while True:
        try:
            proposal_id = run_once()
            if proposal_id:
                LOGGER.info("Created proposal %s", proposal_id)
        except SQLAlchemyError:
            LOGGER.exception("Database operation failed. Leased work will be recovered.")
        sleep(settings.poll_seconds)


if __name__ == "__main__":
    main()

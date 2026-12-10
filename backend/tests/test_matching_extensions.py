import unittest
from dataclasses import replace
from unittest.mock import patch
from uuid import UUID

from pydantic import ValidationError

from app.matching import Member, Party, eligible, valid_combinations
from app.models import MatchRequest, PortfolioSummary, User
from app.schemas import RequestInput, RequestView
from app.worker import model_payload, party_from


class RequestFilterTests(unittest.TestCase):
    def request(self, **filters):
        return RequestInput(grade_filter=[2], keywords=["campus-map"], **filters)

    def test_cleans_text_filters(self):
        request = self.request(
            department_filter=["  Computer Science ", "computer science", " Design "],
            role_filter=[" Backend ", "backend"],
        )
        self.assertEqual(request.department_filter, ["Computer Science", "Design"])
        self.assertEqual(request.role_filter, ["Backend"])

    def test_omitted_and_empty_filters(self):
        for request in (self.request(), self.request(department_filter=[], role_filter=[])):
            self.assertIsNone(request.department_filter)
            self.assertIsNone(request.role_filter)
            self.assertIsNone(request.min_personal_score)
            self.assertIsNone(request.max_personal_score)

    def test_response_validates_stored_filters(self):
        stored = self.request().model_dump()
        stored.update(department_filter=[" Design ", "design"], min_personal_score=40)
        response = RequestView(
            request_id=UUID(int=1), requester_user_id=UUID(int=10), status="DRAFT",
            requested_at=None, failure_reason=None, member_ids=[UUID(int=10)], proposal_id=None,
            **stored,
        )
        self.assertEqual(response.department_filter, ["Design"])
        self.assertIsNone(response.role_filter)
        self.assertEqual(response.min_personal_score, 40)
        self.assertIsNone(response.max_personal_score)

    def test_rejects_invalid_filters(self):
        for filters in (
            {"department_filter": [" "]},
            {"department_filter": ["a" * 101]},
            {"department_filter": [str(index) for index in range(21)]},
            {"role_filter": [" "]},
            {"role_filter": ["a" * 41]},
            {"role_filter": [str(index) for index in range(21)]},
            {"min_personal_score": -1},
            {"max_personal_score": 101},
            {"min_personal_score": 51, "max_personal_score": 50},
        ):
            with self.subTest(filters=filters), self.assertRaises(ValidationError):
                self.request(**filters)

    def test_accepts_plain_slash_keywords_and_rejects_paths_or_pii(self):
        accepted = RequestInput(
            grade_filter=[2],
            keywords=["모바일  앱", "UX/UI", "UI/UX 디자인", "AI/데이터", "기획/아이디어"],
        )
        self.assertEqual(
            accepted.keywords,
            ["ai/데이터", "ui/ux 디자인", "ux/ui", "기획/아이디어", "모바일 앱"],
        )
        for bad_keyword in (
            "student@univ.ac.kr",
            "https://example.com/a",
            "010-1234-5678",
            "/etc/passwd",
            "docs/report.pdf",
            "a/b/c",
            "private-bucket/file-key",
            r"C:\Users\me\resume.pdf",
        ):
            with self.subTest(keyword=bad_keyword), self.assertRaises(ValidationError):
                RequestInput(grade_filter=[2], keywords=[bad_keyword])


class MatchingFilterTests(unittest.TestCase):
    def setUp(self):
        self.anchor = self.party(1, Member(UUID(int=10), "hanbit", 2, personal_score=0))
        self.friends = self.party(
            2,
            Member(UUID(int=11), "hanbit", 2, "Computer Science", "Backend", 50),
            Member(UUID(int=12), "hanbit", 2, " computer science ", " backend ", 80),
        )
        self.solo = self.party(3, Member(UUID(int=13), "hanbit", 2, "Computer Science", "Backend", 60))

    def party(self, number, *members):
        return Party(
            UUID(int=number), members[0].user_id, "SAME_SCHOOL", frozenset({2}),
            frozenset({"campus-map"}), 4, 4, members,
        )

    def assert_matching(self, expected, anchor, friends, solo):
        parties = (anchor, friends, solo)
        self.assertEqual(eligible(parties), expected)
        combinations = [tuple(party.request_id for party in parties)] if expected else []
        self.assertEqual(valid_combinations(anchor, [friends, solo]), combinations)

    def test_legacy_party_can_match_without_department_or_role(self):
        friends = replace(self.friends, members=tuple(
            Member(member.user_id, member.school, member.grade) for member in self.friends.members
        ))
        self.assert_matching(True, self.anchor, friends, self.solo)

    def test_text_filters_check_every_member_of_other_parties(self):
        for filter_field, member_field, accepted, mismatch in (
            ("department_filter", "department", " COMPUTER SCIENCE ", "Design"),
            ("role_filter", "primary_role", " BACKEND ", "Frontend"),
        ):
            anchor = replace(self.anchor, **{filter_field: frozenset({accepted})})
            self.assert_matching(True, anchor, self.friends, self.solo)
            for rejected in (mismatch, None, "  "):
                with self.subTest(filter_field=filter_field, rejected=rejected):
                    member = replace(self.friends.members[1], **{member_field: rejected})
                    friends = replace(self.friends, members=(self.friends.leader, member))
                    self.assert_matching(False, anchor, friends, self.solo)

    def test_score_filters_are_inclusive_and_independent(self):
        for field, passing_bound, failing_bound in (
            ("min_personal_score", 50, 51),
            ("max_personal_score", 80, 79),
            ("max_personal_score", 100, 0),
        ):
            with self.subTest(field=field, failing_bound=failing_bound):
                self.assert_matching(True, replace(self.anchor, **{field: passing_bound}), self.friends, self.solo)
                self.assert_matching(False, replace(self.anchor, **{field: failing_bound}), self.friends, self.solo)

    def test_non_anchor_parties_check_one_another(self):
        friends = replace(self.friends, role_filter=frozenset({"Backend"}))
        anchor = replace(self.anchor, members=(replace(self.anchor.leader, primary_role="Backend"),))
        self.assert_matching(True, anchor, friends, self.solo)
        solo = replace(self.solo, members=(replace(self.solo.leader, primary_role="Frontend"),))
        self.assert_matching(False, anchor, friends, solo)


class WorkerFilterTests(unittest.TestCase):
    def test_candidate_uses_profile_and_score_without_expanding_model_payload(self):
        users = [
            User(user_id=UUID(int=10), school="hanbit", grade=2, department="Design", primary_role="PII@private.example"),
            User(user_id=UUID(int=11), school="hanbit", grade=2, department=None, primary_role=None),
        ]
        original = RequestInput(
            grade_filter=[2], keywords=["campus-map"], department_filter=["Design"], role_filter=["Backend"],
            min_personal_score=40, max_personal_score=80,
        )
        request = MatchRequest(request_id=UUID(int=1), requester_user_id=users[0].user_id, **original.model_dump())
        summaries = {
            users[0].user_id: PortfolioSummary(user_id=users[0].user_id, personal_score=0, keywords=[], peer_rating=4),
        }

        party = party_from(request, users, summaries)
        self.assertEqual(party.department_filter, frozenset({"Design"}))
        self.assertEqual(party.role_filter, frozenset({"Backend"}))
        self.assertEqual((party.min_personal_score, party.max_personal_score), (40, 80))
        self.assertEqual(party.leader.primary_role, users[0].primary_role)
        self.assertEqual([member.personal_score for member in party.members], [0, 50.0])

        with patch("app.worker.projects_by_user", return_value={user.user_id: [] for user in users}):
            payload, _ = model_payload(None, [party], summaries, [])
        self.assertEqual(payload["candidates"], [
            {"candidate_id": "c01", "party_id": "p01", "department": "Design", "projects": [], "keywords": [], "peer_rating": 4},
            {"candidate_id": "c02", "party_id": "p01", "department": None, "projects": [], "keywords": [], "peer_rating": None},
        ])

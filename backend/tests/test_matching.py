import unittest
from dataclasses import replace
from uuid import UUID

from app.local_model import choose_parties, normalize, sanitize
from app.matching import Member, Party, eligible, valid_combinations, validate_selection


def party(number, people, *, team_range=(4, 4), region="SAME_REGION", grades=(2, 3), keywords=("campus-map",)):
    members = tuple(Member(UUID(int=uid), school, grade) for uid, school, grade in people)
    return Party(
        UUID(int=number), members[0].user_id, region, frozenset(grades), frozenset(keywords),
        *team_range, members,
    )


class MatchingTests(unittest.TestCase):
    def setUp(self):
        self.a = party(1, [(10, "hanbit", 2), (11, "hanbit", 3)])
        self.b = party(2, [(12, "saebom", 2)])
        self.c = party(3, [(13, "saebom", 3)])

    def test_friend_party_and_two_solo_requests(self):
        self.assertTrue(eligible((self.a, self.b, self.c)))
        self.assertEqual(valid_combinations(self.a, [self.b, self.c]), [
            (self.a.request_id, self.b.request_id, self.c.request_id)
        ])

    def test_checks_other_parties_region_and_grades(self):
        for other in (
            replace(self.c, region_filter="SAME_SCHOOL"),
            replace(self.c, grades=frozenset({2})),
            replace(self.c, members=(replace(self.c.leader, school="badagil"),)),
        ):
            with self.subTest(other=other):
                self.assertFalse(eligible((self.a, self.b, other)))
                self.assertEqual(valid_combinations(self.a, [self.b, other]), [])

    def test_checks_every_party_team_size(self):
        self.assertFalse(eligible((self.a, self.b)))
        self.assertFalse(eligible((self.a, self.b, replace(self.c, max_size=3))))
        self.assertFalse(eligible((self.a, self.b, replace(self.c, min_size=5, max_size=5))))

    def test_requires_a_common_keyword_across_all_parties(self):
        a = replace(self.a, keywords=frozenset({"a", "b"}))
        b = replace(self.b, keywords=frozenset({"a", "c"}))
        c = replace(self.c, keywords=frozenset({"b", "c"}))
        self.assertEqual(valid_combinations(a, [b, c]), [])

    def test_rejects_overlapping_members(self):
        duplicate = replace(self.c, leader_id=self.b.leader_id, members=self.b.members)
        self.assertFalse(eligible((self.a, self.b, duplicate)))

    def test_model_chooses_a_complete_combination(self):
        combinations = [["p01", "p02", "p03"], ["p01", "p04", "p05"]]
        output = choose_parties({"combinations": combinations})
        selected, reason = validate_selection(output, {frozenset(group) for group in combinations})
        self.assertEqual(selected, combinations[0])
        self.assertEqual(reason, "요청 조건 충족")

    def test_rejects_malformed_or_unlisted_model_selections(self):
        allowed = {frozenset({"p01", "p02", "p03"})}
        for value in (
            {"party_ids": ["p01", "p02"], "reason": "partial"},
            {"party_ids": ["p01", "p02", "p02"], "reason": "duplicate"},
            {"party_ids": ["p01", "p02", "p04"], "reason": "unknown"},
            {"party_ids": ["p01", "p02", "p03"], "reason": "a@private.example"},
            {"party_ids": ["p01", {}, "p03"], "reason": "wrong type"},
            {"party_ids": ["p01", "p02", "p03"], "reason": 45},
            {"party_ids": ["p01", "p02", "p03"], "reason": "ok", "extra": "field"},
        ):
            with self.subTest(value=value), self.assertRaises(ValueError):
                validate_selection(value, allowed)

    def test_normalization_strips_contact_urls_paths_and_keeps_seed_evidence(self):
        raw = [
            "role: backend",
            r"contribution: mapping API me@example.org 010-1234-5678 C:\Users\demo\student.pdf",
            "result: released https://private.example/page /home/demo/proof.pdf @contact",
            "keywords: Campus-Map, search",
        ]
        result = normalize("\n".join(sanitize(line) for line in raw))
        self.assertEqual(result, {
            "role": "backend", "contribution": "mapping API", "result": "released",
            "keywords": ["campus-map", "search"],
        })


if __name__ == "__main__":
    unittest.main()

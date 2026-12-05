import unittest
from unittest.mock import patch
from uuid import uuid4

from app.scoring import calculate_scores


class ScoringTests(unittest.TestCase):
    def test_base_score_without_activity_or_ratings(self):
        self.assertEqual(calculate_scores(None, 0, [], []), (50.0, None))

    def test_bio_bonus_requires_at_least_500_trimmed_characters(self):
        for length, expected in ((499, 50.0), (500, 55.0), (501, 55.0)):
            with self.subTest(length=length):
                bio = f" {'a' * length} \n"
                self.assertEqual(calculate_scores(bio, 0, [], []), (expected, None))

    def test_portfolio_bonus_is_two_per_item_up_to_twenty(self):
        self.assertEqual(calculate_scores(None, 3, [], []), (56.0, None))
        self.assertEqual(calculate_scores(None, 12, [], []), (70.0, None))

    def test_certification_bonus_sums_difficulty_up_to_ten(self):
        self.assertEqual(calculate_scores(None, 0, [2.5, 3.125], []), (55.62, None))
        self.assertEqual(calculate_scores(None, 0, [5, 4, 3], []), (60.0, None))

    def test_team_rating_mapping(self):
        for score, expected in ((1, 46.0), (2, 48.0), (3, 50.0), (4, 52.0), (5, 53.0)):
            with self.subTest(score=score):
                self.assertEqual(calculate_scores(None, 0, [], [(uuid4(), score)]), (expected, score))

    def test_peer_rating_averages_individual_votes_and_team_delta_rounds_half_up(self):
        team = uuid4()
        ratings = [(team, 4), (team, 5), (uuid4(), 1)]
        self.assertEqual(calculate_scores(None, 0, [], ratings), (49.0, 3.33))
        self.assertEqual(calculate_scores(None, 0, [], [(team, 2), (team, 3)]), (50.0, 2.5))

    def test_peer_delta_caps_the_net_positive_total_only(self):
        high_ratings = [(uuid4(), 5) for _ in range(4)]
        self.assertEqual(calculate_scores(None, 0, [], high_ratings), (60.0, 5.0))
        self.assertEqual(calculate_scores(None, 0, [], [*high_ratings, (uuid4(), 1)]), (58.0, 4.2))
        self.assertEqual(calculate_scores(None, 0, [], [(uuid4(), 1) for _ in range(3)]), (38.0, 1.0))

    def test_total_clamps_to_zero_and_one_hundred(self):
        self.assertEqual(calculate_scores(None, 0, [], [(uuid4(), 1) for _ in range(13)]), (0.0, 1.0))
        high_ratings = [(uuid4(), 5) for _ in range(4)]
        self.assertEqual(calculate_scores("a" * 500, 10, [5, 5], high_ratings), (95.0, 5.0))
        # The current weights max out at 95, so a higher base exercises the upper clamp.
        with patch("app.scoring.BASE_SCORE", 60.0):
            self.assertEqual(calculate_scores("a" * 500, 10, [5, 5], high_ratings), (100.0, 5.0))

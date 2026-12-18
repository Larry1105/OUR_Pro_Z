from datetime import datetime, timezone
import unittest
from unittest.mock import patch
from uuid import uuid4

from app.scoring import add_months, calculate_scores, calculate_v2_scores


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

    def test_team_rating_mapping_for_single_rater_applies_conservative_penalty(self):
        for score, expected in ((1, 49.0), (2, 49.5), (3, 50.0), (4, 52.0), (5, 53.0)):
            with self.subTest(score=score):
                self.assertEqual(calculate_scores(None, 0, [], [(uuid4(), score)]), (expected, score))

    def test_two_raters_halve_negative_deltas_and_preserve_positive_deltas(self):
        cases = (
            ((4, 5), 53.0, 4.5),
            ((4, 1), 50.0, 2.5),
            ((2, 3), 50.0, 2.5),
            ((3, 1), 49.0, 2.0),
            ((2, 1), 49.0, 1.5),
            ((1, 1), 48.0, 1.0),
        )
        for scores, expected_score, expected_peer in cases:
            with self.subTest(scores=scores):
                team = uuid4()
                ratings = [(team, s) for s in scores]
                self.assertEqual(calculate_scores(None, 0, [], ratings), (expected_score, expected_peer))

    def test_three_or_more_raters_use_median_with_full_deltas(self):
        cases = (
            ((5, 4, 1), 52.0, 3.33),
            ((4, 1, 1), 46.0, 2.0),
            ((3, 3, 1), 50.0, 2.33),
            ((5, 3, 2, 1), 50.0, 2.75),
            ((4, 2, 1, 1), 48.0, 2.0),
            ((4, 1, 1, 1), 46.0, 1.75),
        )
        for scores, expected_score, expected_peer in cases:
            with self.subTest(scores=scores):
                team = uuid4()
                ratings = [(team, s) for s in scores]
                self.assertEqual(calculate_scores(None, 0, [], ratings), (expected_score, expected_peer))

    def test_peer_rating_averages_individual_votes_across_teams(self):
        team = uuid4()
        ratings = [(team, 4), (team, 5), (uuid4(), 1)]
        self.assertEqual(calculate_scores(None, 0, [], ratings), (52.0, 3.33))

    def test_peer_delta_caps_the_net_positive_total_only(self):
        high_ratings = [(uuid4(), 5) for _ in range(4)]
        self.assertEqual(calculate_scores(None, 0, [], high_ratings), (60.0, 5.0))
        low_team = uuid4()
        consensus_low = [(low_team, 1), (low_team, 1), (low_team, 1)]
        self.assertEqual(calculate_scores(None, 0, [], [*high_ratings, *consensus_low]), (58.0, 3.29))
        three_low_teams = [
            (team_id, 1)
            for team_id in (uuid4(), uuid4(), uuid4())
            for _ in range(3)
        ]
        self.assertEqual(calculate_scores(None, 0, [], three_low_teams), (38.0, 1.0))

    def test_total_clamps_to_zero_and_one_hundred(self):
        many_low_teams = [
            (team_id, 1)
            for team_id in (uuid4() for _ in range(13))
            for _ in range(3)
        ]
        self.assertEqual(calculate_scores(None, 0, [], many_low_teams), (0.0, 1.0))
        high_ratings = [(uuid4(), 5) for _ in range(4)]
        self.assertEqual(calculate_scores("a" * 500, 10, [5, 5], high_ratings), (95.0, 5.0))
        # The current weights max out at 95, so a higher base exercises the upper clamp.
        with patch("app.scoring.BASE_SCORE", 60.0):
            self.assertEqual(calculate_scores("a" * 500, 10, [5, 5], high_ratings), (100.0, 5.0))


class ScoringV2Tests(unittest.TestCase):
    def test_v2_base_and_onboarding_bio_carryover_cap(self):
        no_bio = calculate_v2_scores(
            onboarding_bio_bonus=0.0,
            onboarding_project_count=0,
            post_project_count=0,
            portfolio_update_count=0,
            certification_scores=[],
            ratings=[],
        )
        self.assertEqual(no_bio.total_score, 45.0)
        self.assertEqual(no_bio.portfolio_update_cap, 15.0)
        self.assertEqual(no_bio.project_cap, 20.0)

        with_bio = calculate_v2_scores(
            onboarding_bio_bonus=5.0,
            onboarding_project_count=0,
            post_project_count=0,
            portfolio_update_count=20,
            certification_scores=[],
            ratings=[],
        )
        self.assertEqual(with_bio.onboarding_bio_bonus, 5.0)
        self.assertEqual(with_bio.portfolio_update_cap, 10.0)
        self.assertEqual(with_bio.portfolio_update_bonus, 10.0)
        self.assertEqual(with_bio.total_score, 60.0)

        made_up = calculate_v2_scores(
            onboarding_bio_bonus=0.0,
            onboarding_project_count=0,
            post_project_count=0,
            portfolio_update_count=20,
            certification_scores=[],
            ratings=[],
        )
        self.assertEqual(made_up.portfolio_update_cap, 15.0)
        self.assertEqual(made_up.portfolio_update_bonus, 15.0)
        self.assertEqual(made_up.total_score, 60.0)

    def test_v2_onboarding_projects_carryover_caps(self):
        for onb_count, expected_onb, expected_post_cap in (
            (0, 0.0, 20.0),
            (2, 4.0, 16.0),
            (5, 10.0, 10.0),
            (7, 10.0, 10.0),
        ):
            with self.subTest(onb_count=onb_count):
                result = calculate_v2_scores(
                    onboarding_bio_bonus=0.0,
                    onboarding_project_count=onb_count,
                    post_project_count=12,
                    portfolio_update_count=0,
                    certification_scores=[],
                    ratings=[],
                )
                self.assertEqual(result.onboarding_project_bonus, expected_onb)
                self.assertEqual(result.project_cap, expected_post_cap)
                self.assertEqual(result.project_bonus, expected_post_cap)
                self.assertEqual(result.total_score, 65.0)

    def test_v2_inactivity_penalty_triggers_at_six_months_and_caps_at_six(self):
        last_active = datetime(2026, 1, 15, 12, 0, tzinfo=timezone.utc)
        before_six = datetime(2026, 7, 15, 11, 59, 59, tzinfo=timezone.utc)
        at_six = add_months(last_active, 6)
        way_later = datetime(2028, 1, 15, 12, 0, tzinfo=timezone.utc)

        not_penalized = calculate_v2_scores(
            onboarding_bio_bonus=0.0,
            onboarding_project_count=0,
            post_project_count=0,
            portfolio_update_count=0,
            certification_scores=[],
            ratings=[],
            inactivity_penalty_applied=False,
            last_active_at=last_active,
            reference_time=before_six,
        )
        self.assertEqual(not_penalized.inactivity_penalty, 0.0)
        self.assertEqual(not_penalized.total_score, 45.0)

        penalized = calculate_v2_scores(
            onboarding_bio_bonus=0.0,
            onboarding_project_count=0,
            post_project_count=0,
            portfolio_update_count=0,
            certification_scores=[],
            ratings=[],
            inactivity_penalty_applied=False,
            last_active_at=last_active,
            reference_time=at_six,
        )
        self.assertEqual(penalized.inactivity_penalty, 6.0)
        self.assertEqual(penalized.total_score, 39.0)

        never_double = calculate_v2_scores(
            onboarding_bio_bonus=0.0,
            onboarding_project_count=0,
            post_project_count=0,
            portfolio_update_count=0,
            certification_scores=[],
            ratings=[],
            inactivity_penalty_applied=True,
            last_active_at=last_active,
            reference_time=way_later,
        )
        self.assertEqual(never_double.inactivity_penalty, 6.0)
        self.assertEqual(never_double.total_score, 39.0)

    def test_v2_max_score_reaches_100_and_clamps_bounds(self):
        high_ratings = [(uuid4(), 5) for _ in range(5)]
        perfect = calculate_v2_scores(
            onboarding_bio_bonus=5.0,
            onboarding_project_count=5,
            post_project_count=5,
            portfolio_update_count=10,
            certification_scores=[5.0, 5.0, 5.0],
            ratings=high_ratings,
        )
        self.assertEqual(perfect.total_score, 100.0)

        floored = calculate_v2_scores(
            onboarding_bio_bonus=0.0,
            onboarding_project_count=0,
            post_project_count=0,
            portfolio_update_count=0,
            certification_scores=[],
            ratings=[(team_id, 1) for team_id in (uuid4() for _ in range(15)) for _ in range(3)],
            inactivity_penalty_applied=True,
        )
        self.assertEqual(floored.total_score, 0.0)

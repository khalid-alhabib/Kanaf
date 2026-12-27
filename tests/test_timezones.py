"""Each person's day ends at their own midnight: the «ضد» race and the shared streak across timezones.

Run:  python -m unittest discover tests
Times are saved on Saudi time (the reference clock), as the server saves them.
"""
import os
import sys
import unittest
from datetime import date
from unittest import mock
from zoneinfo import ZoneInfo

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for k in ("DATABASE_URL", "POSTGRES_URL"):
    os.environ.pop(k, None)

import clock  # noqa: E402
import stats  # noqa: E402

KHALID, BADER = "khalid", "bader"          # Khalid in New York, Bader in Riyadh
ZONES = {KHALID: ZoneInfo("America/New_York"), BADER: ZoneInfo("Asia/Riyadh")}

_next_id = iter(range(1, 10_000))


def log(player, saved_riyadh_time, habit="Run"):
    return {"id": next(_next_id), "player": player, "habit": habit, "created_at": saved_riyadh_time}


class Timezones(unittest.TestCase):
    def setUp(self):
        clock._zones.clear()
        clock._zones.update(ZONES)          # as if both phones had reported their timezone

    def tearDown(self):
        clock._zones.clear()

    # --- each person's own midnight ---

    def test_day_ends_at_each_persons_own_midnight(self):
        # 23:30 in New York on 5 Dec is 07:30 on 6 Dec in Riyadh: still Khalid's 5 Dec.
        self.assertEqual(stats.log_date(log(KHALID, "2026-12-06T07:30:00")), date(2026, 12, 5))
        # 00:30 in Riyadh on 6 Dec: Bader's 6 Dec (his day ended at his own midnight).
        self.assertEqual(stats.log_date(log(BADER, "2026-12-06T00:30:00")), date(2026, 12, 6))

    def test_unknown_timezone_falls_back_to_saudi_time(self):
        clock._zones.clear()
        with mock.patch("database.get_meta", return_value=None):
            self.assertEqual(clock.zone_of("someone"), ZoneInfo("Asia/Riyadh"))

    # --- the race: whoever logs first on their own clock gets the point ---

    def test_first_on_own_clock_wins_even_if_later_in_real_time(self):
        logs = [log(BADER, "2026-12-05T08:00:00"),    # 8:00 Riyadh
                log(KHALID, "2026-12-05T15:00:00")]   # 7:00 New York (later in real time)
        wins, _ = stats.first_wins(logs, [KHALID, BADER])
        self.assertEqual(wins, {KHALID: 1, BADER: 0})

    def test_a_day_only_one_person_logged_still_gives_a_point(self):
        logs = [log(BADER, "2026-12-05T21:00:00")]    # only Bader logged on 5 Dec
        wins, _ = stats.first_wins(logs, [KHALID, BADER])
        self.assertEqual(wins, {KHALID: 0, BADER: 1})

    def test_scorecard_shows_who_is_ahead(self):
        logs = [log(KHALID, "2026-12-05T14:00:00"), log(BADER, "2026-12-05T09:00:00"),   # 6:00 NY vs 9:00 Riyadh: Khalid
                log(KHALID, "2026-12-06T18:00:00"), log(BADER, "2026-12-06T07:00:00"),   # 10:00 NY vs 7:00 Riyadh: Bader
                log(KHALID, "2026-12-07T13:00:00")]                                      # only Khalid: Khalid
        wins, _ = stats.first_wins(logs, [KHALID, BADER])
        self.assertEqual(wins, {KHALID: 2, BADER: 1})
        self.assertGreater(wins[KHALID], wins[BADER])

    def test_a_late_night_log_counts_for_that_persons_day(self):
        # Khalid at 23:30 New York on 5 Dec (07:30 Riyadh on 6 Dec) wins *his* 5 Dec, not Bader's 6 Dec.
        logs = [log(KHALID, "2026-12-06T07:30:00"), log(BADER, "2026-12-06T09:00:00")]
        wins, _ = stats.first_wins(logs, [KHALID, BADER])
        self.assertEqual(wins, {KHALID: 1, BADER: 1})   # one day each: 5 Dec for Khalid, 6 Dec for Bader

    # --- the streak: grows only on days you both logged ---

    def streak(self, logs, khalid_today, bader_today, viewer=KHALID):
        today = {KHALID: khalid_today, BADER: bader_today}
        partner = BADER if viewer == KHALID else KHALID
        with mock.patch.object(stats.clock, "today", side_effect=lambda p=None: today.get(p, bader_today)):
            return stats.current_streak(viewer, logs, partner=partner)

    def test_streak_grows_only_when_both_logged(self):
        logs = [log(KHALID, "2026-12-05T15:00:00"), log(BADER, "2026-12-05T10:00:00"),   # both on 5 Dec
                log(KHALID, "2026-12-06T15:00:00"), log(BADER, "2026-12-06T10:00:00"),   # both on 6 Dec
                log(KHALID, "2026-12-07T15:00:00")]                                      # only Khalid on 7 Dec
        self.assertEqual(self.streak(logs, date(2026, 12, 7), date(2026, 12, 7)), 2)

    def test_one_person_logging_does_not_grow_the_streak(self):
        logs = [log(KHALID, "2026-12-05T15:00:00")]
        self.assertEqual(self.streak(logs, date(2026, 12, 5), date(2026, 12, 5)), 0)

    def test_streak_is_the_same_on_both_phones_between_the_two_midnights(self):
        # 20:00 in New York on 6 Dec = 04:00 on 7 Dec in Riyadh: Bader's 6 Dec is over, Khalid's isn't.
        logs = [log(KHALID, "2026-12-05T15:00:00"), log(BADER, "2026-12-05T10:00:00"),
                log(BADER, "2026-12-06T10:00:00")]                                       # Khalid hasn't logged 6 Dec yet
        mine = self.streak(logs, date(2026, 12, 6), date(2026, 12, 7), viewer=KHALID)
        his = self.streak(logs, date(2026, 12, 6), date(2026, 12, 7), viewer=BADER)
        self.assertEqual(mine, his)
        self.assertEqual(mine, 1)        # 6 Dec isn't over for Khalid yet, so it isn't missed


if __name__ == "__main__":
    unittest.main()

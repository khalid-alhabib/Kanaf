"""Resetting the «ضد» counter: back to 0 – 0 for both, the streak untouched. Uses a throwaway SQLite database.

Run:  python tests/test_race_reset.py
"""
import os
import secrets
import sys
import tempfile
import unittest
from datetime import timedelta
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for k in ("DATABASE_URL", "POSTGRES_URL", "SETUP_CODE", "APP_PASSCODE", "NTFY_TOPIC"):
    os.environ.pop(k, None)

import config  # noqa: E402
config.SQLITE_PATH = os.path.join(tempfile.mkdtemp(), "reset.db")   # never the real habits.db
import database  # noqa: E402
assert not database.USE_POSTGRES
import app as kanaf  # noqa: E402
import clock  # noqa: E402

database.init_db()


class RaceReset(unittest.TestCase):
    def setUp(self):
        self.a, self.b = database.new_user("A"), database.new_user("B")
        database.pair(self.a, self.b)
        self.tokens = {}
        for u in (self.a, self.b):
            t = secrets.token_urlsafe(16)
            database.add_app_token(kanaf.hash_secret(t), u)
            self.tokens[u] = t
        self.client = kanaf.app.test_client()

    def add(self, player, when):
        partner = self.b if player == self.a else self.a
        with database.connect() as c:
            database.run(c, "INSERT INTO logs (player, habit, note, has_photo, created_at, with_player) "
                            "VALUES (?, 'Run', '', 0, ?, ?)", (player, when.isoformat(timespec="seconds"), partner))

    def state(self, user):
        r = self.client.get("/api/app/state", headers={"Authorization": f"Bearer {self.tokens[user]}",
                                                       "X-Kanaf-TZ": "Asia/Riyadh"})
        self.assertEqual(r.status_code, 200)
        return {p["name"]: p for p in r.get_json()["players"]}

    def test_reset_starts_the_race_again_and_keeps_the_streak(self):
        now = clock.now()
        for days in (2, 1):                       # both log two days running: A first each time
            self.add(self.a, now - timedelta(days=days, hours=-1))
            self.add(self.b, now - timedelta(days=days, hours=-2))
        before = self.state(self.a)
        self.assertEqual(before[self.a]["wins"], 2)
        streak = before[self.a]["streak"]
        self.assertGreater(streak, 0)

        with mock.patch("notify.send") as sent:
            r = self.client.post("/api/app/race/reset", headers={"Authorization": f"Bearer {self.tokens[self.b]}"})
        self.assertEqual(r.status_code, 200)
        sent.assert_called_once()                 # A is told B reset it

        for viewer in (self.a, self.b):           # 0 – 0 on both phones, streak unchanged
            after = self.state(viewer)
            self.assertEqual((after[self.a]["wins"], after[self.b]["wins"]), (0, 0))
            self.assertEqual(after[self.a]["streak"], streak)

        self.add(self.b, now + timedelta(seconds=5))   # B logs after the reset: B leads 1 – 0
        after = self.state(self.a)
        self.assertEqual((after[self.a]["wins"], after[self.b]["wins"]), (0, 1))

    def test_reset_needs_a_partner(self):
        loner = database.new_user("Alone")
        t = secrets.token_urlsafe(16)
        database.add_app_token(kanaf.hash_secret(t), loner)
        r = self.client.post("/api/app/race/reset", headers={"Authorization": f"Bearer {t}"})
        self.assertEqual(r.status_code, 400)


if __name__ == "__main__":
    unittest.main()

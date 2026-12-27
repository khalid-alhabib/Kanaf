"""The simple Numbers page, and bad habits shown only as «صمدت». Uses a throwaway SQLite database.

Run:  python tests/test_numbers.py
"""
import json
import os
import secrets
import sys
import tempfile
import unittest
from datetime import timedelta

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for k in ("DATABASE_URL", "POSTGRES_URL", "SETUP_CODE", "APP_PASSCODE", "NTFY_TOPIC"):
    os.environ.pop(k, None)

import config  # noqa: E402
config.SQLITE_PATH = os.path.join(tempfile.mkdtemp(), "numbers.db")   # never the real habits.db
import database  # noqa: E402
assert not database.USE_POSTGRES
import app as kanaf  # noqa: E402
import clock  # noqa: E402

database.init_db()
SECRET_HABIT = "SecretVice123"


class Numbers(unittest.TestCase):
    def setUp(self):
        self.a, self.b = database.new_user("A"), database.new_user("B")
        database.pair(self.a, self.b)
        database.add_habit(self.a, SECRET_HABIT, "🌿", True)       # A is leaving a habit
        self.tokens = {}
        for u in (self.a, self.b):
            t = secrets.token_urlsafe(16)
            database.add_app_token(kanaf.hash_secret(t), u)
            self.tokens[u] = t
        now = clock.now()
        for player, habit, days in ((self.a, SECRET_HABIT, 1), (self.a, SECRET_HABIT, 0), (self.a, "Run", 0),
                                    (self.b, "Run", 1), (self.b, "Reading", 0)):
            with database.connect() as c:
                database.run(c, "INSERT INTO logs (player, habit, note, has_photo, created_at, with_player) "
                                "VALUES (?, ?, '', 0, ?, ?)",
                             (player, habit, (now - timedelta(days=days, minutes=5)).isoformat(timespec="seconds"),
                              self.b if player == self.a else self.a))
        self.client = kanaf.app.test_client()

    def get(self, user, path):
        r = self.client.get(path, headers={"Authorization": f"Bearer {self.tokens[user]}", "X-Kanaf-TZ": "Asia/Riyadh"})
        self.assertEqual(r.status_code, 200)
        return r.get_json()

    def test_simple_numbers_shape(self):
        simple = self.get(self.b, "/api/stats")["simple"]
        self.assertEqual(set(simple["wins"]), {self.a, self.b})
        self.assertEqual(len(simple["days"]), 7)
        self.assertEqual(simple["week"][self.a][-2:], [True, True])        # A logged yesterday and today
        rows = {r["name"]: r for r in simple["habits"]}
        self.assertEqual(rows["صمدت"]["counts"], {self.a: 2, self.b: 0})
        self.assertTrue(rows["صمدت"]["steadfast"])
        self.assertEqual(rows["صمدت"]["emoji"], "🌱")
        self.assertEqual(rows["Run"]["counts"], {self.a: 1, self.b: 1})

    def test_bad_habit_name_never_reaches_the_partner(self):
        for path in ("/api/stats", "/api/stats?all=1", "/api/app/state"):
            text = json.dumps(self.get(self.b, path), ensure_ascii=False)
            self.assertNotIn(SECRET_HABIT, text, f"{path} leaked the habit name to the جار")

    def test_your_own_bad_habit_also_shows_as_steadfast_in_numbers(self):
        rows = {r["name"] for r in self.get(self.a, "/api/stats")["simple"]["habits"]}
        self.assertIn("صمدت", rows)
        self.assertNotIn(SECRET_HABIT, rows)


if __name__ == "__main__":
    unittest.main()

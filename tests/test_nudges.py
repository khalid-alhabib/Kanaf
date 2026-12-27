"""Nudges: no wait between them, at most five a day to each جار. Throwaway SQLite database.

Run:  python tests/test_nudges.py
"""
import os
import secrets
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for k in ("DATABASE_URL", "POSTGRES_URL", "SETUP_CODE", "APP_PASSCODE", "NTFY_TOPIC"):
    os.environ.pop(k, None)

import config  # noqa: E402
config.SQLITE_PATH = os.path.join(tempfile.mkdtemp(), "nudges.db")   # never the real habits.db
import database  # noqa: E402
assert not database.USE_POSTGRES
import app as kanaf  # noqa: E402

database.init_db()


class Nudges(unittest.TestCase):
    def setUp(self):
        self.a, self.b, self.c = database.new_user("Aaa"), database.new_user("Bbb"), database.new_user("Ccc")
        database.pair(self.a, self.b)
        database.pair(self.a, self.c)
        self.token = secrets.token_urlsafe(16)
        database.add_app_token(kanaf.hash_secret(self.token), self.a)
        self.client = kanaf.app.test_client()
        p = mock.patch("notify.send", return_value=True)
        p.start()
        self.addCleanup(p.stop)

    def nudge(self, to):
        return self.client.post("/api/app/nudge", json={"kind": "poetry"},
                                headers={"Authorization": f"Bearer {self.token}", "X-Kanaf-With": to, "X-Kanaf-TZ": "Asia/Riyadh"})

    def test_five_in_a_row_then_no(self):
        for i in range(5):
            self.assertEqual(self.nudge(self.b).status_code, 200, f"nudge {i + 1} should go straight away")
        r = self.nudge(self.b)
        self.assertNotEqual(r.status_code, 200)
        self.assertEqual(r.get_json().get("error"), "wait")

    def test_each_jar_has_their_own_five(self):
        for _ in range(5):
            self.nudge(self.b)
        self.assertEqual(self.nudge(self.c).status_code, 200)


if __name__ == "__main__":
    unittest.main()

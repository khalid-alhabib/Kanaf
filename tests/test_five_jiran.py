"""Up to five جيران each: a fifth is welcome, a sixth is refused. Throwaway SQLite database.

Run:  python tests/test_five_jiran.py
"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for k in ("DATABASE_URL", "POSTGRES_URL", "SETUP_CODE", "APP_PASSCODE", "NTFY_TOPIC"):
    os.environ.pop(k, None)

import config  # noqa: E402
config.SQLITE_PATH = os.path.join(tempfile.mkdtemp(), "five.db")   # never the real habits.db
import database  # noqa: E402
assert not database.USE_POSTGRES

database.init_db()


class FiveJiran(unittest.TestCase):
    def test_five_yes_six_no(self):
        me = database.new_user("Me")
        friends = [database.new_user(f"Friend{i}") for i in range(6)]
        for f in friends[:5]:
            self.assertEqual(database.pair(me, f), "ok")
        self.assertEqual(database.pair(me, friends[5]), "full")
        self.assertEqual(database.MAX_PAIRS, 5)


if __name__ == "__main__":
    unittest.main()

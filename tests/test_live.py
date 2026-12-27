"""The Dynamic Island: Live Activity push tokens, and the pushes a log, nudge or reset sends.
Apple is never contacted: apns.send is replaced by a recorder. Uses a throwaway SQLite database.

Run:  python tests/test_live.py
"""
import base64
import json
import os
import secrets
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for k in ("DATABASE_URL", "POSTGRES_URL", "SETUP_CODE", "APP_PASSCODE", "NTFY_TOPIC", "APNS_KEY", "APNS_KEY_ID"):
    os.environ.pop(k, None)

import config  # noqa: E402
config.SQLITE_PATH = os.path.join(tempfile.mkdtemp(), "live.db")   # never the real habits.db
import database  # noqa: E402
assert not database.USE_POSTGRES
import apns  # noqa: E402
import app as kanaf  # noqa: E402

database.init_db()
SECRET_HABIT = "SecretVice456"


class Live(unittest.TestCase):
    def setUp(self):
        self.a, self.b = database.new_user("Aaa"), database.new_user("Bbb")
        database.pair(self.a, self.b)
        database.add_habit(self.a, SECRET_HABIT, "🌿", True)
        self.tokens = {}
        for u in (self.a, self.b):
            t = secrets.token_urlsafe(16)
            database.add_app_token(kanaf.hash_secret(t), u)
            self.tokens[u] = t
        self.client = kanaf.app.test_client()
        self.sent = []
        self.reply = "ok"
        patches = [mock.patch.object(apns, "configured", return_value=True),
                   mock.patch.object(apns, "send", side_effect=self.record),
                   mock.patch("notify.send", return_value=True)]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)

    def record(self, token, payload, sandbox):
        self.sent.append((token, payload, sandbox))
        return self.reply

    def as_(self, user, method, path, **kw):
        headers = {"Authorization": f"Bearer {self.tokens[user]}", "X-Kanaf-TZ": "Asia/Riyadh",
                   "X-Kanaf-With": self.b if user == self.a else self.a}
        return getattr(self.client, method)(path, headers=headers, **kw)

    def register(self, user, kind, token, group=""):
        r = self.as_(user, "post", "/api/app/live/token",
                     json={"kind": kind, "token": token, "group": group, "device_id": f"dev{user}0000000000", "sandbox": True})
        self.assertEqual(r.status_code, 200, r.get_json())

    def test_log_makes_the_partners_island_shine_without_the_habit_name(self):
        self.register(self.b, "update", "ab" * 32, group=self.a)
        r = self.as_(self.a, "post", "/api/app/log", data={"habit": SECRET_HABIT})
        self.assertEqual(r.status_code, 200, r.get_json())
        self.assertEqual(len(self.sent), 1)
        token, payload, sandbox = self.sent[0]
        self.assertEqual(token, "ab" * 32)
        self.assertTrue(sandbox)
        aps = payload["aps"]
        self.assertEqual(aps["event"], "update")
        self.assertIn("Aaa", aps["alert"]["title"])
        self.assertNotIn(SECRET_HABIT, json.dumps(payload, ensure_ascii=False))   # never the habit's name
        state = aps["content-state"]
        self.assertEqual(set(state), {"myScore", "theirScore", "streak", "myDone", "theirDone", "flash", "flashID", "flashAt"})
        self.assertEqual((state["myScore"], state["theirScore"], state["theirDone"]), (0, 1, True))   # B's view

    def test_no_live_activity_starts_one_by_push(self):
        self.register(self.b, "start", "cd" * 32)
        self.as_(self.a, "post", "/api/app/log", data={"habit": "Run"})
        aps = self.sent[0][1]["aps"]
        self.assertEqual(aps["event"], "start")
        self.assertEqual(aps["attributes-type"], "RaceAttributes")
        self.assertEqual(aps["attributes"]["groupID"], self.a)
        self.assertEqual(set(aps["attributes"]), {"groupID", "myName", "theirName", "arabic"})

    def test_dead_token_is_forgotten(self):
        self.register(self.b, "update", "ef" * 32, group=self.a)
        self.reply = "gone"
        self.as_(self.a, "post", "/api/app/log", data={"habit": "Run"})
        self.assertEqual(database.live_tokens(self.b), [])

    def test_nudge_and_reset_shine_too(self):
        self.register(self.b, "update", "12" * 32, group=self.a)
        self.as_(self.a, "post", "/api/app/nudge", json={"message": "يلا!", "kind": "poetry"})
        self.as_(self.a, "post", "/api/app/race/reset")
        titles = [p["aps"]["alert"]["title"] for _, p, _ in self.sent]
        self.assertEqual(len(titles), 2)
        self.assertEqual(self.sent[0][1]["aps"]["alert"]["body"], "يلا!")

    def test_token_for_someone_elses_group_is_refused(self):
        stranger = database.new_user("Zed")
        r = self.as_(self.a, "post", "/api/app/live/token",
                     json={"kind": "update", "token": "aa" * 32, "group": stranger, "device_id": "devA000000000000"})
        self.assertEqual(r.status_code, 400)

    def test_signed_token_is_valid_es256(self):
        from cryptography.hazmat.primitives import hashes, serialization
        from cryptography.hazmat.primitives.asymmetric import ec
        from cryptography.hazmat.primitives.asymmetric.utils import encode_dss_signature
        key = ec.generate_private_key(ec.SECP256R1())
        pem = key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                serialization.NoEncryption()).decode()
        with mock.patch.multiple(config, APNS_KEY=pem, APNS_KEY_ID="KEY123", APNS_TEAM_ID="TEAM456"):
            apns._jwt.update(token=None, made=0)
            header, claims, sig = apns._token().split(".")
        pad = lambda s: base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))
        self.assertEqual(json.loads(pad(header)), {"alg": "ES256", "kid": "KEY123"})
        self.assertEqual(json.loads(pad(claims))["iss"], "TEAM456")
        raw = pad(sig)
        der = encode_dss_signature(int.from_bytes(raw[:32], "big"), int.from_bytes(raw[32:], "big"))
        key.public_key().verify(der, f"{header}.{claims}".encode(), ec.ECDSA(hashes.SHA256()))   # raises if wrong


if __name__ == "__main__":
    unittest.main()

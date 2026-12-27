"""
Everything that touches the database lives here.

- Online (Vercel): Postgres, because Vercel can't keep files between requests.
- On your laptop: a SQLite file (habits.db), so you can code without any setup.

The rest of the app doesn't know or care which one is in use.
"""
import base64
import os
import secrets
import sqlite3
import threading
import time
from contextlib import contextmanager

import clock
import config

USE_POSTGRES = bool(config.DATABASE_URL)

# Vercel sets VERCEL=1. Its disk is read-only and wiped constantly, so SQLite can't work there.
if os.environ.get("VERCEL") and not USE_POSTGRES:
    raise RuntimeError(
        "No database connected. In Vercel: Storage tab -> Create Database -> Neon, "
        "connect it to this project, then redeploy."
    )


_local = threading.local()
IDLE_CHECK = 120   # seconds; after this long unused, check the kept connection still works before using it


def _postgres():
    """One Postgres connection per worker thread, kept between requests.
    Opening a connection to Neon costs a secure handshake over the internet; the home screen used to open
    eight or more of them, one after another. Now they reuse one."""
    import psycopg
    from psycopg.rows import dict_row
    conn = getattr(_local, "conn", None)
    if conn is not None and not conn.closed:
        if time.monotonic() - getattr(_local, "used", 0) < IDLE_CHECK:
            return conn
        try:
            conn.execute("SELECT 1")
            conn.commit()
            return conn
        except Exception:
            try:
                conn.close()
            except Exception:
                pass
    conn = psycopg.connect(config.DATABASE_URL, row_factory=dict_row)
    _local.conn = conn
    return conn


@contextmanager
def connect():
    """Hand the caller the database, then save. Postgres keeps its connection open for the next call.

    Usage:
        with connect() as conn:
            run(conn, "SELECT ...")
    """
    if USE_POSTGRES:
        conn = _postgres()
        try:
            yield conn
            conn.commit()
        except Exception:
            try:
                conn.rollback()
            except Exception:
                _local.conn = None          # broken: the next call opens a fresh one
            raise
        finally:
            _local.used = time.monotonic()
        return
    else:
        conn = sqlite3.connect(config.SQLITE_PATH)
        conn.row_factory = sqlite3.Row  # rows behave like dicts: row["player"]
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


def run(conn, sql, params=()):
    """Run SQL written with ? placeholders on either database.
    (SQLite uses ?, Postgres uses %s — this hides the difference.)"""
    if USE_POSTGRES:
        sql = sql.replace("?", "%s")
    return conn.execute(sql, params)


def init_db():
    """Create the tables if they don't exist yet. Safe to call every time."""
    id_column = "SERIAL PRIMARY KEY" if USE_POSTGRES else "INTEGER PRIMARY KEY AUTOINCREMENT"
    blob = "BYTEA" if USE_POSTGRES else "BLOB"
    with connect() as conn:
        run(conn, f"""
            CREATE TABLE IF NOT EXISTS logs (
                id          {id_column},
                player      TEXT NOT NULL,
                habit       TEXT NOT NULL,
                note        TEXT NOT NULL,
                has_photo   INTEGER NOT NULL DEFAULT 0,
                created_at  TEXT NOT NULL     -- e.g. 2026-12-03T14:05:00, in your timezone
            )
        """)
        # Photos live in their own table so loading the page doesn't drag every image along.
        run(conn, f"""
            CREATE TABLE IF NOT EXISTS photos (
                log_id  INTEGER PRIMARY KEY,
                mime    TEXT NOT NULL,
                data    {blob} NOT NULL
            )
        """)
        # A tiny key/value table, used to remember when the last reminder went out.
        run(conn, "CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT)")
        # Habit categories both players share. Removing one hides it but keeps its old logs.
        run(conn, """
            CREATE TABLE IF NOT EXISTS habits (
                name     TEXT PRIMARY KEY,
                emoji    TEXT NOT NULL,
                private  INTEGER NOT NULL DEFAULT 0,
                active   INTEGER NOT NULL DEFAULT 1,
                position INTEGER NOT NULL DEFAULT 0
            )
        """)
        if not run(conn, "SELECT 1 FROM habits LIMIT 1").fetchone():
            for i, h in enumerate(config.HABITS):
                run(conn, "INSERT INTO habits (name, emoji, private, position) VALUES (?, ?, ?, ?)",
                    (h["name"], h["emoji"], int(bool(h.get("private"))), i))
        # One row per passkey: which player it belongs to and the public half of the key.
        run(conn, f"""
            CREATE TABLE IF NOT EXISTS passkeys (
                credential_id  TEXT PRIMARY KEY,   -- base64url, as the browser sends it
                player         TEXT NOT NULL,
                public_key     {blob} NOT NULL,
                sign_count     INTEGER NOT NULL DEFAULT 0,
                created_at     TEXT NOT NULL
            )
        """)
        # The iPhone app signs in with a token instead of a cookie. Only a hash of each
        # token is stored, so even someone reading the database can't use it.
        run(conn, """
            CREATE TABLE IF NOT EXISTS app_tokens (
                token_hash  TEXT PRIMARY KEY,
                player      TEXT NOT NULL,
                created_at  TEXT NOT NULL
            )
        """)
        # Short-lived one-time codes, handed from the sign-in page to the app.
        run(conn, """
            CREATE TABLE IF NOT EXISTS app_codes (
                code_hash   TEXT PRIMARY KEY,
                player      TEXT NOT NULL,
                challenge   TEXT NOT NULL,
                expires_at  TEXT NOT NULL
            )
        """)
        # Nudges: a friendly poke from one player to the other, with a verse.
        run(conn, f"""
            CREATE TABLE IF NOT EXISTS nudges (
                id          {id_column},
                from_player TEXT NOT NULL,
                to_player   TEXT NOT NULL,
                verse       INTEGER NOT NULL,
                created_at  TEXT NOT NULL,
                seen        INTEGER NOT NULL DEFAULT 0
            )
        """)
        # One passkey per player, ever. The database itself refuses a second one,
        # so even two sign-ups at the same moment can't sneak past the check in app.py.
        run(conn, "CREATE UNIQUE INDEX IF NOT EXISTS passkeys_one_per_player ON passkeys (player)")
    # A nudge can carry your own words instead of a verse. Added later, so older databases get the column here.
    with connect() as conn:
        columns = ({r["column_name"] for r in run(conn, "SELECT column_name FROM information_schema.columns "
                                                         "WHERE table_name = 'nudges'").fetchall()}
                   if USE_POSTGRES else {r["name"] for r in run(conn, "PRAGMA table_info(nudges)").fetchall()})
        if "message" not in columns:
            run(conn, "ALTER TABLE nudges ADD COLUMN message TEXT")
    # Each log belongs to one group: the جار it was written for. Older logs (no جار) show in every group.
    with connect() as conn:
        columns = ({r["column_name"] for r in run(conn, "SELECT column_name FROM information_schema.columns "
                                                         "WHERE table_name = 'logs'").fetchall()}
                   if USE_POSTGRES else {r["name"] for r in run(conn, "PRAGMA table_info(logs)").fetchall()})
        if "with_player" not in columns:
            run(conn, "ALTER TABLE logs ADD COLUMN with_player TEXT")
    # Kanaf for everyone: each person is a user, in up to 3 groups of two (pairs of جيران).
    # The old two-player data keeps working: Khalid and Bader become the first two users, paired.
    with connect() as conn:
        run(conn, """
            CREATE TABLE IF NOT EXISTS users (
                id          TEXT PRIMARY KEY,   -- "Khalid" and "Bader" for the first two; random for everyone else
                name        TEXT NOT NULL,      -- the name they chose
                created_at  TEXT NOT NULL
            )
        """)
        # One row per pair. a < b, so a pair is stored once.
        run(conn, """
            CREATE TABLE IF NOT EXISTS pairs (
                a         TEXT NOT NULL,
                b         TEXT NOT NULL,
                paired_at TEXT NOT NULL,        -- when you became each other's جار
                PRIMARY KEY (a, b)
            )
        """)
        # The name you call your جار, seen only by you.
        run(conn, """
            CREATE TABLE IF NOT EXISTS nicknames (
                owner  TEXT NOT NULL,
                target TEXT NOT NULL,
                name   TEXT NOT NULL,
                PRIMARY KEY (owner, target)
            )
        """)
        # Each person's own categories. (The old shared "habits" table is kept, untouched, as it was.)
        run(conn, """
            CREATE TABLE IF NOT EXISTS user_habits (
                owner    TEXT NOT NULL,
                name     TEXT NOT NULL,
                emoji    TEXT NOT NULL,
                private  INTEGER NOT NULL DEFAULT 0,
                active   INTEGER NOT NULL DEFAULT 1,
                position INTEGER NOT NULL DEFAULT 0,
                PRIMARY KEY (owner, name)
            )
        """)
        first_time = not run(conn, "SELECT 1 FROM users LIMIT 1").fetchone()
    if first_time:
        try:
            with connect() as conn:     # one transaction: all of it, or none of it
                _move_first_pair(conn)
        except Exception:
            # Another copy of the server, starting at the same moment, already did it.
            with connect() as conn:
                if not run(conn, "SELECT 1 FROM users LIMIT 1").fetchone():
                    raise
    # End-to-end encrypted photos. The server keeps only public keys and sealed bytes it can't open.
    blob = "BYTEA" if USE_POSTGRES else "BLOB"
    with connect() as conn:
        # One row per phone: its long-term public keys, and its current signed prekey (renewed every week).
        run(conn, """
            CREATE TABLE IF NOT EXISTS devices (
                id         TEXT PRIMARY KEY,
                owner      TEXT NOT NULL,
                identity   TEXT NOT NULL,     -- P-256 key agreement public key, base64 (made in the Secure Enclave)
                signing    TEXT NOT NULL,     -- P-256 signing public key, base64
                spk_id     INTEGER NOT NULL,
                spk        TEXT NOT NULL,     -- signed prekey (P-256), base64
                spk_sig    TEXT NOT NULL,     -- its signature by the signing key
                created_at TEXT NOT NULL
            )
        """)
        # One-time prekeys: each is handed out once, then gone here; the phone deletes its private half after use.
        run(conn, """
            CREATE TABLE IF NOT EXISTS prekeys (
                device_id TEXT NOT NULL,
                key_id    INTEGER NOT NULL,
                pub       TEXT NOT NULL,
                PRIMARY KEY (device_id, key_id)
            )
        """)
        run(conn, f"CREATE TABLE IF NOT EXISTS sealed_photos (log_id INTEGER PRIMARY KEY, data {blob} NOT NULL)")
        run(conn, f"CREATE TABLE IF NOT EXISTS sealed_notes (log_id INTEGER PRIMARY KEY, data {blob} NOT NULL)")
        # The log's key (for its note and photo), wrapped for one phone. Opaque to the server.
        run(conn, """
            CREATE TABLE IF NOT EXISTS photo_keys (
                log_id    INTEGER NOT NULL,
                device_id TEXT NOT NULL,
                body      TEXT NOT NULL,
                PRIMARY KEY (log_id, device_id)
            )
        """)

    # Live Activity push tokens (the «ضد» race in the Dynamic Island). "start": a phone's push-to-start
    # token; "update": one running activity's, for one group (partner). Opaque tokens, nothing personal.
    with connect() as conn:
        run(conn, """
            CREATE TABLE IF NOT EXISTS live_tokens (
                token      TEXT PRIMARY KEY,
                kind       TEXT NOT NULL,
                owner      TEXT NOT NULL,
                device_id  TEXT NOT NULL,
                partner    TEXT NOT NULL,
                sandbox    INTEGER NOT NULL,
                created_at TEXT NOT NULL
            )
        """)

    # Nothing readable stays: notes and photos from before end-to-end encryption are deleted, for good.
    # (Logs stay, so streaks and history are kept.) Safe to run every start: new ones are only ever sealed.
    with connect() as conn:
        run(conn, "UPDATE logs SET note = '' WHERE note <> ''")
        run(conn, "DELETE FROM photos")
        run(conn, "UPDATE logs SET has_photo = 0 WHERE has_photo = 1 AND id NOT IN (SELECT log_id FROM sealed_photos)")

    # Last, once the pairs table surely exists (an older database gets it above).
    with connect() as conn:
        # Logs from before logs had a group: give each to the جار you had when you wrote it (your latest
        # pair by then, or your first pair), so a new جار starts with a completely new wall.
        old = run(conn, "SELECT id, player, created_at FROM logs WHERE with_player IS NULL OR with_player = ''").fetchall()
        pairs = {}
        for log in old:
            if log["player"] not in pairs:
                pairs[log["player"]] = run(conn, "SELECT a, b, paired_at FROM pairs WHERE a = ? OR b = ? ORDER BY paired_at",
                                           (log["player"], log["player"])).fetchall()
            mine = pairs[log["player"]]
            if not mine:
                continue        # no جار yet: it waits until there is one
            by_then = [p for p in mine if p["paired_at"] <= log["created_at"]]
            pick = (by_then or mine)[-1 if by_then else 0]
            partner = pick["b"] if pick["a"] == log["player"] else pick["a"]
            run(conn, "UPDATE logs SET with_player = ? WHERE id = ?", (partner, log["id"]))

    _move_clock_to_saudi()


OLD_TIMEZONE = "America/New_York"


def _move_clock_to_saudi():
    """Once: times were saved on New York's clock; Kanaf now runs on Saudi time (config.TIMEZONE).
    Move every saved log and nudge time to the Saudi clock, so each one stays on the right day.
    The meta row is written first, in the same transaction: a second server starting at the same
    moment fails on it and changes nothing, so no time is ever moved twice."""
    if get_meta("clock_zone") == config.TIMEZONE:
        return
    from datetime import datetime
    from zoneinfo import ZoneInfo
    old, new = ZoneInfo(OLD_TIMEZONE), ZoneInfo(config.TIMEZONE)

    def moved(text):
        return datetime.fromisoformat(text).replace(tzinfo=old).astimezone(new).replace(tzinfo=None) \
            .isoformat(timespec="seconds")
    try:
        with connect() as conn:
            run(conn, "INSERT INTO meta (key, value) VALUES (?, ?)", ("clock_zone", config.TIMEZONE))
            for table in ("logs", "nudges"):
                for row in run(conn, f"SELECT id, created_at FROM {table}").fetchall():
                    run(conn, f"UPDATE {table} SET created_at = ? WHERE id = ?", (moved(row["created_at"]), row["id"]))
    except Exception:
        if get_meta("clock_zone") != config.TIMEZONE:
            raise


def _move_first_pair(conn):
    """Once: make the two original players users, paired since the start, each with the shared categories."""
    now = clock.now().isoformat(timespec="seconds")
    guest = run(conn, "SELECT value FROM meta WHERE key = 'guest_name'").fetchone()
    first, second = config.PLAYERS
    for me, name in ((first, first), (second, guest["value"] if guest and guest["value"] else second)):
        run(conn, "INSERT INTO users (id, name, created_at) VALUES (?, ?, ?)", (me, name, now))
        for h in run(conn, "SELECT name, emoji, private, active, position FROM habits").fetchall():
            run(conn, "INSERT INTO user_habits (owner, name, emoji, private, active, position) VALUES (?, ?, ?, ?, ?, ?)",
                (me, h["name"], h["emoji"], h["private"], h["active"], h["position"]))
    a, b = sorted((first, second))
    run(conn, "INSERT INTO pairs (a, b, paired_at) VALUES (?, ?, ?)", (a, b, "2026-12-03"))


# ---------- People ----------

MAX_PAIRS = 3       # each person is in at most 3 groups of two, for now


def new_user(name):
    """A new person, with no جار yet. Returns their id."""
    user_id = "u" + secrets.token_hex(8)
    with connect() as conn:
        run(conn, "INSERT INTO users (id, name, created_at) VALUES (?, ?, ?)",
            (user_id, name, clock.now().isoformat(timespec="seconds")))
        for i, h in enumerate(config.HABITS):
            if not h.get("private"):       # start with the everyday ones; private ones are a choice
                run(conn, "INSERT INTO user_habits (owner, name, emoji, private, position) VALUES (?, ?, ?, ?, ?)",
                    (user_id, h["name"], h["emoji"], 0, i))
    return user_id


def get_user(user_id):
    if not user_id:
        return None
    with connect() as conn:
        row = run(conn, "SELECT id, name FROM users WHERE id = ?", (user_id,)).fetchone()
    return dict(row) if row else None


def partners(user_id):
    """Your جيران, oldest pair first: [{"id", "paired_at"}]."""
    with connect() as conn:
        rows = run(conn, "SELECT a, b, paired_at FROM pairs WHERE a = ? OR b = ? ORDER BY paired_at, a, b",
                   (user_id, user_id)).fetchall()
    return [{"id": r["b"] if r["a"] == user_id else r["a"], "paired_at": r["paired_at"]} for r in rows]


def save_live_token(token, kind, owner, device_id, partner, sandbox):
    """Keep a Live Activity push token. A phone has one "start" token, and one "update" token per group."""
    with connect() as conn:
        if kind == "start":
            run(conn, "DELETE FROM live_tokens WHERE kind = 'start' AND device_id = ?", (device_id,))
        else:
            run(conn, "DELETE FROM live_tokens WHERE kind = 'update' AND device_id = ? AND partner = ?", (device_id, partner))
        run(conn, "DELETE FROM live_tokens WHERE token = ?", (token,))
        run(conn, "INSERT INTO live_tokens (token, kind, owner, device_id, partner, sandbox, created_at) "
                  "VALUES (?, ?, ?, ?, ?, ?, ?)",
            (token, kind, owner, device_id, partner, 1 if sandbox else 0, clock.now().isoformat(timespec="seconds")))


def live_tokens(owner):
    """Every Live Activity token of this person's phones."""
    with connect() as conn:
        return [dict(r) for r in run(conn, "SELECT * FROM live_tokens WHERE owner = ?", (owner,)).fetchall()]


def forget_live_token(token):
    with connect() as conn:
        run(conn, "DELETE FROM live_tokens WHERE token = ?", (token,))


def _race_key(x, y):
    a, b = sorted((x, y))
    return f"race_from:{a}|{b}"


def race_from(x, y):
    """When this pair last reset the «ضد» counter (a saved time, reference clock), or None."""
    return get_meta(_race_key(x, y))


def reset_race(x, y):
    """Start this pair's «ضد» counter again from 0. Only logs after now count. The streak is untouched."""
    set_meta(_race_key(x, y), clock.now().isoformat(timespec="seconds"))


def nickname(owner, target):
    with connect() as conn:
        row = run(conn, "SELECT name FROM nicknames WHERE owner = ? AND target = ?", (owner, target)).fetchone()
    return row["name"] if row else None


def set_nickname(owner, target, name):
    with connect() as conn:
        run(conn, """
            INSERT INTO nicknames (owner, target, name) VALUES (?, ?, ?)
            ON CONFLICT (owner, target) DO UPDATE SET name = excluded.name
        """, (owner, target, name))


def pair(x, y):
    """Make x and y each other's جار. Returns "ok", "same", "already" or "full"."""
    if x == y:
        return "same"
    a, b = sorted((x, y))
    with connect() as conn:
        if run(conn, "SELECT 1 FROM pairs WHERE a = ? AND b = ?", (a, b)).fetchone():
            return "already"
        for person in (a, b):
            count = run(conn, "SELECT COUNT(*) AS n FROM pairs WHERE a = ? OR b = ?", (person, person)).fetchone()["n"]
            if count >= MAX_PAIRS:
                return "full"
        run(conn, "INSERT INTO pairs (a, b, paired_at) VALUES (?, ?, ?)", (a, b, clock.today().isoformat()))
    return "ok"


def unpair(x, y):
    """You and one جار part ways. Your logs stay yours; you just stop seeing each other's."""
    a, b = sorted((x, y))
    with connect() as conn:
        run(conn, "DELETE FROM pairs WHERE a = ? AND b = ?", (a, b))
        run(conn, "DELETE FROM nicknames WHERE (owner = ? AND target = ?) OR (owner = ? AND target = ?)", (a, b, b, a))


def delete_user(user_id):
    """Delete an account and everything in it: logs, photos, categories, nudges, passkey, sign-ins, pairs."""
    with connect() as conn:
        run(conn, "DELETE FROM photos WHERE log_id IN (SELECT id FROM logs WHERE player = ?)", (user_id,))
        run(conn, "DELETE FROM sealed_photos WHERE log_id IN (SELECT id FROM logs WHERE player = ?)", (user_id,))
        run(conn, "DELETE FROM sealed_notes WHERE log_id IN (SELECT id FROM logs WHERE player = ?)", (user_id,))
        run(conn, "DELETE FROM live_tokens WHERE owner = ? OR partner = ?", (user_id, user_id))
        run(conn, "DELETE FROM photo_keys WHERE log_id IN (SELECT id FROM logs WHERE player = ?)", (user_id,))
        run(conn, "DELETE FROM prekeys WHERE device_id IN (SELECT id FROM devices WHERE owner = ?)", (user_id,))
        run(conn, "DELETE FROM photo_keys WHERE device_id IN (SELECT id FROM devices WHERE owner = ?)", (user_id,))
        for table, column in (("logs", "player"), ("user_habits", "owner"), ("passkeys", "player"),
                              ("app_tokens", "player"), ("app_codes", "player"),
                              ("nudges", "from_player"), ("nudges", "to_player"),
                              ("pairs", "a"), ("pairs", "b"), ("devices", "owner"), ("nicknames", "owner"), ("nicknames", "target")):
            run(conn, f"DELETE FROM {table} WHERE {column} = ?", (user_id,))
        run(conn, "DELETE FROM meta WHERE key = ?", (f"lang:{user_id}",))
        run(conn, "DELETE FROM users WHERE id = ?", (user_id,))


# ---------- Habit categories ----------

def get_habits(owner, include_removed=False):
    """One person's categories."""
    sql = "SELECT name, emoji, private, active FROM user_habits WHERE owner = ?"
    if not include_removed:
        sql += " AND active = 1"
    with connect() as conn:
        rows = run(conn, sql + " ORDER BY position, name", (owner,)).fetchall()
    return [{"name": r["name"], "emoji": r["emoji"], "private": bool(r["private"]), "active": bool(r["active"])}
            for r in rows]


def add_habit(owner, name, emoji, private):
    """Adds a category, or brings back a removed one with the same name."""
    with connect() as conn:
        position = run(conn, "SELECT COALESCE(MAX(position), 0) + 1 AS p FROM user_habits WHERE owner = ?",
                       (owner,)).fetchone()["p"]
        if run(conn, "SELECT 1 FROM user_habits WHERE owner = ? AND name = ?", (owner, name)).fetchone():
            run(conn, "UPDATE user_habits SET active = 1, emoji = ?, position = ? WHERE owner = ? AND name = ?",
                (emoji, position, owner, name))
        else:
            run(conn, "INSERT INTO user_habits (owner, name, emoji, private, position) VALUES (?, ?, ?, ?, ?)",
                (owner, name, emoji, int(private), position))


def merge_habit_spellings():
    """Habits saved under another spelling of a shared name (قران، تلاوة ...) are merged into it,
    logs included. Safe to run every start: once merged, there is nothing left to do."""
    import habit_names
    with connect() as conn:
        rows = run(conn, "SELECT owner, name, active FROM user_habits").fetchall()
        names = {(r["owner"], r["name"]) for r in rows}
        for r in rows:
            owner, shared = r["owner"], habit_names.canonical(r["name"])
            if shared == r["name"]:
                continue
            run(conn, "UPDATE logs SET habit = ? WHERE habit = ? AND player = ?", (shared, r["name"], owner))
            if (owner, shared) in names:
                if r["active"]:
                    run(conn, "UPDATE user_habits SET active = 1 WHERE owner = ? AND name = ?", (owner, shared))
                run(conn, "DELETE FROM user_habits WHERE owner = ? AND name = ?", (owner, r["name"]))
            else:
                run(conn, "UPDATE user_habits SET name = ? WHERE owner = ? AND name = ?", (shared, owner, r["name"]))
                names.add((owner, shared))


def remove_habit(owner, name):
    with connect() as conn:
        run(conn, "UPDATE user_habits SET active = 0 WHERE owner = ? AND name = ?", (owner, name))


# ---------- Nudges ----------

def add_nudge(from_player, to_player, verse, message=None):
    created_at = clock.now().isoformat(timespec="seconds")
    with connect() as conn:
        run(conn, "INSERT INTO nudges (from_player, to_player, verse, created_at, message) VALUES (?, ?, ?, ?, ?)",
            (from_player, to_player, verse, created_at, message))


def last_nudge_time(from_player):
    with connect() as conn:
        row = run(conn, "SELECT created_at FROM nudges WHERE from_player = ? ORDER BY created_at DESC LIMIT 1",
                  (from_player,)).fetchone()
    return row["created_at"] if row else None


def unseen_nudges(to_player):
    with connect() as conn:
        rows = run(conn, "SELECT id, from_player, verse, created_at, message FROM nudges WHERE to_player = ? AND seen = 0 "
                         "ORDER BY created_at DESC", (to_player,)).fetchall()
    return [dict(row) for row in rows]


def mark_nudges_seen(to_player):
    with connect() as conn:
        run(conn, "UPDATE nudges SET seen = 1 WHERE to_player = ?", (to_player,))


# ---------- iPhone app sign-in ----------

def save_app_code(code_hash, player, challenge, expires_at):
    with connect() as conn:
        run(conn, "INSERT INTO app_codes (code_hash, player, challenge, expires_at) VALUES (?, ?, ?, ?)",
            (code_hash, player, challenge, expires_at))


def take_app_code(code_hash):
    """Use up a one-time code: returns its row (player, challenge, expires_at) and deletes it."""
    with connect() as conn:
        row = run(conn, "SELECT player, challenge, expires_at FROM app_codes WHERE code_hash = ?",
                  (code_hash,)).fetchone()
        run(conn, "DELETE FROM app_codes WHERE code_hash = ?", (code_hash,))
    return dict(row) if row else None


def add_app_token(token_hash, player):
    created_at = clock.now().isoformat(timespec="seconds")
    with connect() as conn:
        run(conn, "INSERT INTO app_tokens (token_hash, player, created_at) VALUES (?, ?, ?)",
            (token_hash, player, created_at))


def player_for_token(token_hash):
    with connect() as conn:
        row = run(conn, "SELECT player FROM app_tokens WHERE token_hash = ?", (token_hash,)).fetchone()
    return row["player"] if row else None


def delete_app_token(token_hash):
    with connect() as conn:
        run(conn, "DELETE FROM app_tokens WHERE token_hash = ?", (token_hash,))


# ---------- Passkeys ----------

def add_passkey(credential_id, player, public_key, sign_count):
    """Save a player's passkey. Returns False if that player already has one."""
    created_at = clock.now().isoformat(timespec="seconds")
    try:
        with connect() as conn:
            run(conn, """
                INSERT INTO passkeys (credential_id, player, public_key, sign_count, created_at)
                VALUES (?, ?, ?, ?, ?)
            """, (credential_id, player, public_key, sign_count, created_at))
    except Exception as error:
        if "unique" in str(error).lower():  # the one-per-player rule kicked in
            return False
        raise
    return True


def players_with_passkeys():
    """The players who have already set up their passkey."""
    with connect() as conn:
        rows = run(conn, "SELECT player FROM passkeys").fetchall()
    return {row["player"] for row in rows}


def get_passkey(credential_id):
    """Returns a dict with player, public_key (bytes) and sign_count, or None."""
    with connect() as conn:
        row = run(conn, "SELECT player, public_key, sign_count FROM passkeys WHERE credential_id = ?",
                  (credential_id,)).fetchone()
    if not row:
        return None
    return {"player": row["player"], "public_key": bytes(row["public_key"]), "sign_count": row["sign_count"]}


def update_sign_count(credential_id, sign_count):
    with connect() as conn:
        run(conn, "UPDATE passkeys SET sign_count = ? WHERE credential_id = ?", (sign_count, credential_id))


def add_log(player, habit, note, photo=None, mime=None, with_player=None):
    """Save one log (and its photo, if any). with_player: the جار this log is for; only that group sees it."""
    created_at = clock.now().isoformat(timespec="seconds")
    with connect() as conn:
        sql = "INSERT INTO logs (player, habit, note, has_photo, created_at, with_player) VALUES (?, ?, ?, ?, ?, ?)"
        params = (player, habit, note, 1 if photo else 0, created_at, with_player)
        if USE_POSTGRES:
            log_id = run(conn, sql + " RETURNING id", params).fetchone()["id"]
        else:
            log_id = run(conn, sql, params).lastrowid
        if photo:
            run(conn, "INSERT INTO photos (log_id, mime, data) VALUES (?, ?, ?)", (log_id, mime, photo))
    return log_id


def get_logs(players):
    """These people's logs (you and your جار), newest first, as plain dicts.
    For a pair, only that group's logs: each one's logs written for the other. Nothing from any other group."""
    players = [p for p in players if p]
    if not players:
        return []
    marks = ", ".join("?" for _ in players)
    where, params = "1 = 1", ()
    if len(players) == 2:
        a, b = players
        where = "((player = ? AND with_player = ?) OR (player = ? AND with_player = ?))"
        params = (a, b, b, a)
    with connect() as conn:
        rows = run(conn, f"SELECT * FROM logs WHERE player IN ({marks}) AND {where} ORDER BY created_at DESC, id DESC",
                   tuple(players) + params).fetchall()
    return [dict(row) for row in rows]


def delete_log(log_id, player=None):
    """Delete one log and its photo. With a player, only that player's own log is deleted.
    Returns True if something was deleted."""
    with connect() as conn:
        row = run(conn, "SELECT player FROM logs WHERE id = ?", (log_id,)).fetchone()
        if not row or (player and row["player"] != player):
            return False
        run(conn, "DELETE FROM photos WHERE log_id = ?", (log_id,))
        run(conn, "DELETE FROM sealed_photos WHERE log_id = ?", (log_id,))
        run(conn, "DELETE FROM sealed_notes WHERE log_id = ?", (log_id,))
        run(conn, "DELETE FROM photo_keys WHERE log_id = ?", (log_id,))
        run(conn, "DELETE FROM logs WHERE id = ?", (log_id,))
    return True


def mark_has_photo(log_id):
    with connect() as conn:
        run(conn, "UPDATE logs SET has_photo = 1 WHERE id = ?", (log_id,))


def get_meta(key):
    with connect() as conn:
        row = run(conn, "SELECT value FROM meta WHERE key = ?", (key,)).fetchone()
    return row["value"] if row else None


def set_meta(key, value):
    with connect() as conn:
        run(conn, """
            INSERT INTO meta (key, value) VALUES (?, ?)
            ON CONFLICT (key) DO UPDATE SET value = excluded.value
        """, (key, value))


# ---------- End-to-end encrypted photos ----------

MAX_PREKEYS = 200


def save_device(device_id, owner, keys):
    """Add a phone, or renew its signed prekey. A device id belongs to one person, for good."""
    now = clock.now().isoformat(timespec="seconds")
    with connect() as conn:
        row = run(conn, "SELECT owner, identity FROM devices WHERE id = ?", (device_id,)).fetchone()
        if row and (row["owner"] != owner or row["identity"] != keys["identity"]):
            return False          # someone else's phone, or its long-term key changed: refuse
        if row:
            run(conn, "UPDATE devices SET spk_id = ?, spk = ?, spk_sig = ? WHERE id = ?",
                (keys["spk_id"], keys["spk"], keys["spk_sig"], device_id))
        else:
            run(conn, "INSERT INTO devices (id, owner, identity, signing, spk_id, spk, spk_sig, created_at) "
                      "VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                (device_id, owner, keys["identity"], keys["signing"], keys["spk_id"], keys["spk"], keys["spk_sig"], now))
    return True


def add_prekeys(device_id, prekeys):
    """Returns how many one-time prekeys the server holds for this phone."""
    with connect() as conn:
        have = run(conn, "SELECT COUNT(*) AS n FROM prekeys WHERE device_id = ?", (device_id,)).fetchone()["n"]
        for key in prekeys[:max(0, MAX_PREKEYS - have)]:
            run(conn, "INSERT INTO prekeys (device_id, key_id, pub) VALUES (?, ?, ?) ON CONFLICT DO NOTHING",
                (device_id, key["id"], key["pub"]))
        return run(conn, "SELECT COUNT(*) AS n FROM prekeys WHERE device_id = ?", (device_id,)).fetchone()["n"]


def device_owner(device_id):
    with connect() as conn:
        row = run(conn, "SELECT owner FROM devices WHERE id = ?", (device_id,)).fetchone()
    return row["owner"] if row else None


def device_keys(device_id):
    with connect() as conn:
        row = run(conn, "SELECT owner, signing FROM devices WHERE id = ?", (device_id,)).fetchone()
    return dict(row) if row else None


def remove_device(device_id, owner):
    with connect() as conn:
        if run(conn, "SELECT 1 FROM devices WHERE id = ? AND owner = ?", (device_id, owner)).fetchone():
            run(conn, "DELETE FROM prekeys WHERE device_id = ?", (device_id,))
            run(conn, "DELETE FROM devices WHERE id = ?", (device_id,))


def device_list(people):
    marks = ", ".join("?" for _ in people)
    with connect() as conn:
        rows = run(conn, f"SELECT id, owner, identity, signing, spk_id, spk, spk_sig FROM devices WHERE owner IN ({marks})",
                   tuple(people)).fetchall()
    return [dict(r) for r in rows]


def key_bundles(people):
    """Every phone of these people, each with one one-time prekey taken (used once, then deleted here)."""
    marks = ", ".join("?" for _ in people)
    found = []
    with connect() as conn:
        rows = run(conn, f"SELECT id, owner, identity, signing, spk_id, spk, spk_sig FROM devices WHERE owner IN ({marks})",
                   tuple(people)).fetchall()
        for r in rows:
            bundle = dict(r)
            pre = run(conn, "SELECT key_id, pub FROM prekeys WHERE device_id = ? ORDER BY key_id LIMIT 1",
                      (r["id"],)).fetchone()
            if pre:
                run(conn, "DELETE FROM prekeys WHERE device_id = ? AND key_id = ?", (r["id"], pre["key_id"]))
                bundle["opk_id"], bundle["opk"] = pre["key_id"], pre["pub"]
            found.append(bundle)
    return found


def save_seal(log_id, note, photo, envelopes):
    """A log's sealed note and photo, and its key wrapped for each phone."""
    with connect() as conn:
        if note:
            run(conn, "INSERT INTO sealed_notes (log_id, data) VALUES (?, ?)", (log_id, note))
        if photo:
            run(conn, "INSERT INTO sealed_photos (log_id, data) VALUES (?, ?)", (log_id, photo))
            run(conn, "UPDATE logs SET has_photo = 1 WHERE id = ?", (log_id,))
        for device_id, body in envelopes.items():
            run(conn, "INSERT INTO photo_keys (log_id, device_id, body) VALUES (?, ?, ?)", (log_id, device_id, body))


def get_sealed_photo(log_id, device_id, players):
    """(sealed bytes, this phone's wrapped key) for a log by one of `players`, or None."""
    marks = ", ".join("?" for _ in players)
    with connect() as conn:
        row = run(conn, f"SELECT s.data, k.body FROM sealed_photos s JOIN logs l ON l.id = s.log_id "
                        f"JOIN photo_keys k ON k.log_id = s.log_id AND k.device_id = ? "
                        f"WHERE s.log_id = ? AND l.player IN ({marks})", (device_id, log_id, *players)).fetchone()
    return (bytes(row["data"]), row["body"]) if row else None


def sealed_log_ids(log_ids):
    """Logs whose note or photo is sealed."""
    if not log_ids:
        return set()
    marks = ", ".join("?" for _ in log_ids)
    with connect() as conn:
        rows = run(conn, f"SELECT DISTINCT log_id FROM photo_keys WHERE log_id IN ({marks})", tuple(log_ids)).fetchall()
    return {r["log_id"] for r in rows}


def devices_of(owner):
    with connect() as conn:
        return [r["id"] for r in run(conn, "SELECT id FROM devices WHERE owner = ?", (owner,)).fetchall()]


def sealed_notes(log_ids):
    """{log_id: sealed note, base64}"""
    if not log_ids:
        return {}
    marks = ", ".join("?" for _ in log_ids)
    with connect() as conn:
        rows = run(conn, f"SELECT log_id, data FROM sealed_notes WHERE log_id IN ({marks})", tuple(log_ids)).fetchall()
    return {r["log_id"]: base64.b64encode(bytes(r["data"])).decode() for r in rows}


def envelopes_for(log_ids, device_id):
    """{log_id: envelope json} for one phone."""
    if not log_ids or not device_id:
        return {}
    marks = ", ".join("?" for _ in log_ids)
    with connect() as conn:
        rows = run(conn, f"SELECT log_id, body FROM photo_keys WHERE device_id = ? AND log_id IN ({marks})",
                   (device_id, *log_ids)).fetchall()
    return {r["log_id"]: r["body"] for r in rows}


def signing_keys(device_ids):
    ids = [d for d in device_ids if d]
    if not ids:
        return {}
    marks = ", ".join("?" for _ in ids)
    with connect() as conn:
        rows = run(conn, f"SELECT id, signing FROM devices WHERE id IN ({marks})", tuple(ids)).fetchall()
    return {r["id"]: r["signing"] for r in rows}

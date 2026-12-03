"""
Everything that touches the database lives here.

- Online (Vercel): Postgres, because Vercel can't keep files between requests.
- On your laptop: a SQLite file (habits.db), so you can code without any setup.

The rest of the app doesn't know or care which one is in use.
"""
import os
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


# ---------- Habit categories ----------

def get_habits(include_removed=False):
    sql = "SELECT name, emoji, private, active FROM habits"
    if not include_removed:
        sql += " WHERE active = 1"
    with connect() as conn:
        rows = run(conn, sql + " ORDER BY position, name").fetchall()
    return [{"name": r["name"], "emoji": r["emoji"], "private": bool(r["private"]), "active": bool(r["active"])}
            for r in rows]


def add_habit(name, emoji, private):
    """Adds a category, or brings back a removed one with the same name."""
    with connect() as conn:
        position = run(conn, "SELECT COALESCE(MAX(position), 0) + 1 AS p FROM habits").fetchone()["p"]
        if run(conn, "SELECT 1 FROM habits WHERE name = ?", (name,)).fetchone():
            run(conn, "UPDATE habits SET active = 1, emoji = ?, position = ? WHERE name = ?", (emoji, position, name))
        else:
            run(conn, "INSERT INTO habits (name, emoji, private, position) VALUES (?, ?, ?, ?)",
                (name, emoji, int(private), position))


def merge_habit_spellings():
    """Habits saved under another spelling of a shared name (قران، تلاوة ...) are merged into it,
    logs included. Safe to run every start: once merged, there is nothing left to do."""
    import habit_names
    with connect() as conn:
        rows = run(conn, "SELECT name, active FROM habits").fetchall()
        names = {r["name"] for r in rows}
        for r in rows:
            shared = habit_names.canonical(r["name"])
            if shared == r["name"]:
                continue
            run(conn, "UPDATE logs SET habit = ? WHERE habit = ?", (shared, r["name"]))
            if shared in names:
                if r["active"]:
                    run(conn, "UPDATE habits SET active = 1 WHERE name = ?", (shared,))
                run(conn, "DELETE FROM habits WHERE name = ?", (r["name"],))
            else:
                run(conn, "UPDATE habits SET name = ? WHERE name = ?", (shared, r["name"]))
                names.add(shared)


def remove_habit(name):
    with connect() as conn:
        run(conn, "UPDATE habits SET active = 0 WHERE name = ?", (name,))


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


def add_log(player, habit, note, photo=None, mime=None):
    """Save one log (and its photo, if any)."""
    created_at = clock.now().isoformat(timespec="seconds")
    with connect() as conn:
        sql = "INSERT INTO logs (player, habit, note, has_photo, created_at) VALUES (?, ?, ?, ?, ?)"
        params = (player, habit, note, 1 if photo else 0, created_at)
        if USE_POSTGRES:
            log_id = run(conn, sql + " RETURNING id", params).fetchone()["id"]
        else:
            log_id = run(conn, sql, params).lastrowid
        if photo:
            run(conn, "INSERT INTO photos (log_id, mime, data) VALUES (?, ?, ?)", (log_id, mime, photo))
    return log_id


def get_logs():
    """All logs, newest first, as a list of plain dicts."""
    with connect() as conn:
        rows = run(conn, "SELECT * FROM logs ORDER BY created_at DESC, id DESC").fetchall()
    return [dict(row) for row in rows]


def delete_log(log_id, player=None):
    """Delete one log and its photo. With a player, only that player's own log is deleted.
    Returns True if something was deleted."""
    with connect() as conn:
        row = run(conn, "SELECT player FROM logs WHERE id = ?", (log_id,)).fetchone()
        if not row or (player and row["player"] != player):
            return False
        run(conn, "DELETE FROM photos WHERE log_id = ?", (log_id,))
        run(conn, "DELETE FROM logs WHERE id = ?", (log_id,))
    return True


def get_photo(log_id):
    """Returns (bytes, mime type) or None."""
    with connect() as conn:
        row = run(conn, "SELECT mime, data FROM photos WHERE log_id = ?", (log_id,)).fetchone()
    return (bytes(row["data"]), row["mime"]) if row else None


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

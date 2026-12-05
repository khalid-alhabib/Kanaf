"""
Time, in the right place.

Every log is saved as a moment in Kanaf's reference timezone (config.TIMEZONE), as it always was.
Each person's *day* follows their own timezone: "today", streak days and the race use where they live,
so a جار in another country isn't cut off at someone else's midnight.

  now() / today()            the reference clock (saving times, nudge gaps, the daily reminder)
  today(player)              today where that person lives
  local(created_at, player)  a saved time, moved to that person's clock
Always use these instead of datetime.now() / date.today().
"""
from contextlib import contextmanager
from contextvars import ContextVar
from datetime import datetime
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

import config

TZ = ZoneInfo(config.TIMEZONE)          # the reference: how times are saved
_zones = {}                             # player -> their ZoneInfo, as last read or set
_reference_only = ContextVar("reference_only", default=False)


def zone_named(name):
    """A ZoneInfo for an IANA name like 'Asia/Riyadh', or None if it isn't one."""
    if not name or len(name) > 64:
        return None
    try:
        return ZoneInfo(name)
    except (ZoneInfoNotFoundError, ValueError):
        return None


def zone_of(player):
    """Where this person lives (the reference timezone until their phone or browser has told us)."""
    if not player or _reference_only.get():
        return TZ
    if player not in _zones:
        import database
        _zones[player] = zone_named(database.get_meta(f"tz:{player}")) or TZ
    return _zones[player]


def remember(player, name):
    """Save a person's timezone. Writes only on a change."""
    zone = zone_named(name)
    if not player or not zone:
        return
    import database
    if database.get_meta(f"tz:{player}") != name:
        database.set_meta(f"tz:{player}", name)
    _zones[player] = zone


@contextmanager
def reference_only():
    """Inside this, everyone's day is the reference timezone's (the daily reminder works this way)."""
    token = _reference_only.set(True)
    try:
        yield
    finally:
        _reference_only.reset(token)


def now():
    return datetime.now(TZ).replace(tzinfo=None)


def today(player=None):
    if player is None:
        return now().date()
    return datetime.now(zone_of(player)).date()


def local(created_at, player):
    """A saved time ('2026-12-03T14:05:00', reference timezone) on this person's own clock."""
    return datetime.fromisoformat(created_at).replace(tzinfo=TZ).astimezone(zone_of(player)).replace(tzinfo=None)


def forget():
    """Read everyone's timezone afresh (called at the start of each request)."""
    _zones.clear()

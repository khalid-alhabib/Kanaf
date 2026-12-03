"""
"Now" and "today" in YOUR timezone, not the server's.
Always use clock.now() / clock.today() instead of datetime.now() / date.today().
"""
from datetime import datetime
from zoneinfo import ZoneInfo

import config

TZ = ZoneInfo(config.TIMEZONE)


def now():
    return datetime.now(TZ).replace(tzinfo=None)


def today():
    return now().date()

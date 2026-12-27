"""
Streaks, scores and chart data. Pure Python: takes a list of logs, returns numbers.
"""
from collections import Counter
from datetime import datetime, timedelta

import clock
import config
import database

ONE_DAY = timedelta(days=1)


def log_date(log):
    """The day a log belongs to, on its writer's own clock (where they live)."""
    return clock.local(log["created_at"], log["player"]).date()


def active_days(player, logs):
    """The set of dates on which this player logged at least once."""
    return {log_date(log) for log in logs if log["player"] == player}


FREEZE_EVERY = 7    # every 7 days logged in a row earns a streak freeze
FREEZE_MAX = 2      # and you can hold at most 2


def streak_walk(player, logs, today=None, partner=None):
    """Walk through every day from your first day together, applying streak freezes.

    One streak for the pair, like Snapchat: a day adds to it only once you *and* your جار
    have both logged, and it's the same number on both sides. A day either of you missed uses
    a freeze, if the pair has one, and the streak survives (the frozen day doesn't add to it);
    with no freeze left, it's back to zero for you both. Freezes come from the logs alone.
    Each of you logs on your own date (your own midnight). A day is over for the pair only once it's
    over for *both* of you, so the streak is the same number on both phones even across timezones.
    Today doesn't count as missed until it's over.
    Returns (streak, best, freezes left, days that were frozen).
    """
    if today is None:
        today = min(clock.today(player), clock.today(partner)) if partner else clock.today(player)
    days = active_days(player, logs)
    if partner:
        days &= active_days(partner, logs)      # only the days you both logged
    if not days:
        return 0, 0, 0, []
    end = today if today in days else today - ONE_DAY
    day, streak, best, freezes, toward, frozen = min(days), 0, 0, 0, 0, []
    while day <= end:
        if day in days:
            streak += 1
            toward += 1
            if toward == FREEZE_EVERY:
                toward, freezes = 0, min(FREEZE_MAX, freezes + 1)
        elif streak and freezes:
            freezes -= 1
            frozen.append(day)
        else:
            streak = toward = 0
        best = max(best, streak)
        day += ONE_DAY
    return streak, best, freezes, frozen


def current_streak(player, logs, today=None, partner=None):
    """Days in a row you both logged (the pair's one streak), with freezes covering missed days.
    If today isn't done yet, the streak still stands until the day is over."""
    return streak_walk(player, logs, today, partner)[0]


def best_streak(player, logs, partner=None):
    return streak_walk(player, logs, partner=partner)[1]


def player_summary(player, logs, partner=None):
    """Everything the player's side of the page needs. `partner`: the جار of this group."""
    streak, best, freezes, frozen = streak_walk(player, logs, partner=partner)
    today = clock.today(player)          # their own today, where they live
    return {
        "name": player,
        "streak": streak,
        "best": best,
        "freezes": freezes,
        # missed exactly one day (yesterday) and not written yet today: don't let it become two
        "missed_one": (today not in active_days(player, logs)
                       and today - ONE_DAY not in active_days(player, logs)
                       and today - 2 * ONE_DAY in active_days(player, logs)),
        # a freeze saved your streak yesterday or the day before: say so
        "just_frozen": bool(frozen) and frozen[-1] >= today - 2 * ONE_DAY,
        "done_today": today in active_days(player, logs),
        # you've logged today, your جار hasn't yet: the day will count once they do
        "waiting": bool(partner) and today in active_days(player, logs)
                   and today not in active_days(partner, logs),
        "total": sum(1 for log in logs if log["player"] == player),
    }


def first_wins(logs, players, today=None):
    """The race to log first: for each day, whoever of the pair logged earliest *on their own clock* wins it
    (7:10 in Riyadh beats 8:00 in New York), so living further east is no head start. A tie on the clock
    goes to whoever logged first in real time. Each person's day is their own date, where they live.
    Returns ({player: days won}, today's winner or None). The logs are one group's, so each pair has its own race."""
    earliest = {}    # (day, player) -> (local time of day, real moment) of their first log that day
    for log in logs:
        if log["player"] in players:
            moment = clock.local(log["created_at"], log["player"])
            key, value = (moment.date(), log["player"]), (moment.time(), log["created_at"], log["id"])
            earliest[key] = min(earliest.get(key, value), value)
    first = {}
    for (day, player), value in earliest.items():
        if day not in first or value < first[day][1]:
            first[day] = (player, value)
    wins = {p: 0 for p in players}
    for winner, _ in first.values():
        wins[winner] += 1
    today = today or clock.today(players[0] if players else None)
    return wins, first[today][0] if today in first else None


def week_score(logs, players):
    """Days active since Monday, per player, each on their own calendar."""
    def days(p):
        today = clock.today(p)
        monday = today - timedelta(days=today.weekday())
        return sum(1 for d in active_days(p, logs) if monday <= d <= today)
    return [days(p) for p in players]


def chart_data(logs, players, habit_names, days=30, weeks=12):
    """All the numbers the charts need, sent to the browser as JSON.
    The days are the viewer's (the first player); each log falls on its writer's own date."""
    today = clock.today(players[0] if players else None)

    # 1. Race chart: running total of logs per player over the last `days` days.
    window = [today - timedelta(days=i) for i in range(days - 1, -1, -1)]
    per_day = {p: Counter(log_date(l) for l in logs if l["player"] == p) for p in players}
    race = {}
    for p in players:
        total, line = 0, []
        for d in window:
            total += per_day[p][d]
            line.append(total)
        race[p] = line

    # 2. Heatmap: one cell per day for the last `weeks` weeks, starting on a Monday.
    start = today - timedelta(days=today.weekday()) - timedelta(weeks=weeks - 1)
    heat_days = [start + timedelta(days=i) for i in range((today - start).days + 1)]
    heatmap = {
        p: [{"date": d.isoformat(), "count": per_day[p][d]} for d in heat_days]
        for p in players
    }

    # 3. Habit split: how many times each player logged each habit (all time).
    # Only habits that exist now, in the order they were added: a deleted habit leaves the chart.
    habit_names = list(habit_names)
    habit_counts = {
        p: [sum(1 for l in logs if l["player"] == p and l["habit"] == h) for h in habit_names]
        for p in players
    }

    return {
        "players": list(players),
        "labels": [d.isoformat() for d in window],  # the browser formats these in its language
        "race": race,
        "heatmap": heatmap,
        "habits": {"names": habit_names, "counts": habit_counts},
    }


# ---------- Two-week review ----------

REVIEW_START = datetime(2026, 12, 3).date()   # the first two weeks end on 17 December 2026
REVIEW_DAYS = 14


def two_week_review(logs, players, paired_at=None, today=None):
    """The last finished two weeks since you became each other's جوار, for both of you.
    Shown for the first 2 days after each period ends."""
    if len(players) < 2:
        return None
    today = today or clock.today(players[0])      # the viewer's today
    review_start = datetime.fromisoformat(paired_at).date() if paired_at else REVIEW_START
    passed = (today - review_start).days
    if passed < REVIEW_DAYS:
        return None
    end = review_start + timedelta(days=(passed // REVIEW_DAYS) * REVIEW_DAYS - 1)   # last day of the period
    start = end - timedelta(days=REVIEW_DAYS - 1)
    in_period = [l for l in logs if start <= log_date(l) <= end]
    players = []
    for player in players:
        mine = [l for l in in_period if l["player"] == player]
        days = sorted({log_date(l) for l in mine})
        longest = run = 0
        for i, day in enumerate(days):
            run = run + 1 if i and (day - days[i - 1]).days == 1 else 1
            longest = max(longest, run)
        top = Counter(l["habit"] for l in mine).most_common(1)
        players.append({"name": player, "days": len(days), "logs": len(mine), "longest": longest,
                        "top_habit": top[0][0] if top else None})
    return {"start": start.isoformat(), "end": end.isoformat(),
            "weeks": ((end - review_start).days + 1) // 7,      # how long you've been each other's جوار
            "show": (today - end).days <= 2, "players": players}


def my_two_weeks(logs, player, today=None):
    """Your own last finished two weeks, every group together, with no one to compare against.
    Each habit you logged and how many times. None until the first two weeks are over.
    `logs` are yours from all your groups; one log written «for all your جيران» is counted once."""
    today = today or clock.today(player)
    passed = (today - REVIEW_START).days
    if passed < REVIEW_DAYS:
        return None
    end = REVIEW_START + timedelta(days=(passed // REVIEW_DAYS) * REVIEW_DAYS - 1)
    start = end - timedelta(days=REVIEW_DAYS - 1)
    seen, mine = set(), []
    for l in sorted(logs, key=lambda l: (l["created_at"], l["id"])):
        key = (l["created_at"], l["habit"])
        if l["player"] == player and start <= log_date(l) <= end and key not in seen:
            seen.add(key)
            mine.append(l)
    days = sorted({log_date(l) for l in mine})
    longest = run = 0
    for i, day in enumerate(days):
        run = run + 1 if i and (day - days[i - 1]).days == 1 else 1
        longest = max(longest, run)
    habits = Counter(l["habit"] for l in mine).most_common()
    return {"start": start.isoformat(), "end": end.isoformat(), "days": len(days), "logs": len(mine),
            "longest": longest, "habits": [{"name": h, "count": n} for h, n in habits]}

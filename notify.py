"""
Phone notifications through ntfy (https://ntfy.sh) and the slacking check.
"""
import threading
import time

import requests

import clock
import config
import database
import i18n
import poetry
import stats


def send(title, message, tags=None):
    """Push a notification to everyone subscribed to NTFY_TOPIC. Returns True if sent."""
    if not config.NTFY_TOPIC:
        return False  # notifications are switched off

    payload = {
        "topic": config.NTFY_TOPIC,
        "title": title,
        "message": message,
        "tags": tags or [],  # ntfy turns tag names like "eyes" into emojis
    }
    try:
        # Sent right away (not in the background): on Vercel, work left running
        # after the response may never finish.
        requests.post(config.NTFY_SERVER, json=payload, timeout=5)
        return True
    except requests.RequestException as error:
        print(f"[notify] couldn't send notification: {error}")
        return False


def check_for_slackers(ignore_hour=False):
    """Call out anyone who hasn't logged today. At most once per day.
    Judged on the reference timezone's day for everyone (the reminder runs once a day).

    Returns the list of players who got called out.
    """
    with clock.reference_only():
        return _check_for_slackers(ignore_hour)


def _check_for_slackers(ignore_hour):
    today = clock.today().isoformat()
    if not ignore_hour and clock.now().hour < config.REMINDER_HOUR:
        return []
    if database.get_meta("last_reminder") == today:
        return []  # already done today

    # The shared ntfy channel belongs to the first pair; everyone else gets the app's own reminders.
    logs = database.get_logs(config.PLAYERS)
    called_out = []
    for player in config.PLAYERS:
        if not database.get_user(player):
            continue
        partner = next((q for q in config.PLAYERS if q != player), None)   # the first pair: each other
        summary = stats.player_summary(player, logs, partner)
        if summary["done_today"]:
            continue
        code = i18n.player_lang(player)          # written in the language this person uses
        name = i18n.display_name(player, code)
        message = i18n.t_in(code, "slack_body", name=name)
        if summary["streak"] and not summary["freezes"]:   # a freeze would save it, so don't warn
            message += i18n.t_in(code, "slack_streak", n=summary["streak"])
        if summary["missed_one"]:                   # yesterday was missed: don't let it become two
            message += "\n" + i18n.t_in(code, "missed_one")
        message += "\n\n" + poetry.as_text(poetry.pick("effort"))
        send(i18n.t_in(code, "slack_title", name=name), message, ["eyes"])
        called_out.append(player)

    database.set_meta("last_reminder", today)
    return called_out


def start_reminder_loop():
    """LOCAL ONLY: check once a minute in the background.
    (On Vercel, a scheduled job in vercel.json does this instead.)"""
    def loop():
        while True:
            try:
                check_for_slackers()
            except Exception as error:  # never let the loop die
                print(f"[reminder] {error}")
            time.sleep(60)

    threading.Thread(target=loop, daemon=True).start()

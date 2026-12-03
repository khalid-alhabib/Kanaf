"""
Kanaf — a two-player habit tracker.

Locally:   python app.py   then open http://127.0.0.1:5001
Online:    deployed on Vercel (see README.md)
"""
import hmac
import os
from datetime import timedelta

from flask import (Flask, Response, abort, flash, jsonify, redirect, render_template,
                   request, session, url_for)

import clock
import config
import database
import notify
import stats

# Static files live in public/static so Vercel can serve them from its CDN.
app = Flask(__name__, static_folder="public/static", static_url_path="/static")
app.secret_key = config.SECRET_KEY
app.permanent_session_lifetime = timedelta(days=365)  # stay logged in for a year
app.config["MAX_CONTENT_LENGTH"] = 4 * 1024 * 1024    # Vercel's request limit is ~4.5 MB

HABIT_EMOJI = {h["name"]: h["emoji"] for h in config.HABITS}
PHOTO_TYPES = {"image/jpeg", "image/png", "image/webp", "image/gif"}

database.init_db()


# ---------- Passcode gate ----------

@app.before_request
def require_passcode():
    """Runs before every request. If a passcode is set, you must log in first."""
    if not config.APP_PASSCODE:
        return  # no passcode configured (local development)
    if request.endpoint in ("login", "static", "cron_remind") or session.get("ok"):
        return
    return redirect(url_for("login"))


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        typed = request.form.get("passcode", "")
        if hmac.compare_digest(typed, config.APP_PASSCODE):  # safe string compare
            session["ok"] = True
            session.permanent = True
            return redirect(url_for("home"))
        flash("That passcode isn't right. Try again.", "error")
    return render_template("login.html")


# ---------- Pages ----------

@app.route("/")
def home():
    logs = database.get_logs()
    return render_template(
        "index.html",
        players=[stats.player_summary(p, logs) for p in config.PLAYERS],
        habits=config.HABITS,
        habit_emoji=HABIT_EMOJI,
        score=stats.week_score(logs),
        feed=logs[:12],
        today=clock.today(),
    )


@app.route("/log", methods=["POST"])
def log():
    player = request.form.get("player", "")
    habit = request.form.get("habit", "")
    note = request.form.get("note", "").strip()

    # Never trust form data: check it's one of our players and habits.
    if player not in config.PLAYERS or habit not in config.HABIT_NAMES:
        abort(400)
    if not note:
        flash("Write a short note as proof, then log it again.", "error")
        return redirect(url_for("home"))

    photo, mime = read_photo(request.files.get("photo"))
    database.add_log(player, habit, note, photo, mime)

    streak = stats.current_streak(player, database.get_logs())
    notify.send(
        f"{player} did {habit} {HABIT_EMOJI[habit]}",
        f"“{note}”\nStreak: {streak} day{'s' if streak != 1 else ''}",
        ["white_check_mark"],
    )
    flash(f"Logged {habit}. {player} is on a {streak}-day streak.", "ok")
    return redirect(url_for("home"))  # redirect so refreshing doesn't log twice


@app.route("/photo/<int:log_id>")
def photo(log_id):
    found = database.get_photo(log_id)
    if not found:
        abort(404)
    data, mime = found
    # Photos never change, so the browser can cache them for a long time.
    return Response(data, mimetype=mime, headers={"Cache-Control": "private, max-age=31536000"})


# ---------- Data for the charts (the browser fetches this with JavaScript) ----------

@app.route("/api/stats")
def api_stats():
    return jsonify(stats.chart_data(database.get_logs()))


# ---------- The daily slacking check (Vercel calls this on a schedule) ----------

@app.route("/api/cron/remind")
def cron_remind():
    # Vercel sends "Authorization: Bearer <CRON_SECRET>". Anyone else gets turned away.
    expected = f"Bearer {config.CRON_SECRET}"
    if not config.CRON_SECRET or not hmac.compare_digest(request.headers.get("Authorization", ""), expected):
        abort(401)
    return jsonify(called_out=notify.check_for_slackers(ignore_hour=True))


# ---------- Helpers ----------

def read_photo(file):
    """Read an uploaded photo into memory. Returns (bytes, mime) or (None, None)."""
    if not file or not file.filename or file.mimetype not in PHOTO_TYPES:
        return None, None
    return file.read(), file.mimetype


@app.errorhandler(413)
def too_big(error):
    flash("That photo is too big. Try a smaller one or a screenshot of it.", "error")
    return redirect(url_for("home"))


@app.template_filter("when")
def when(iso_text):
    """Turn '2026-12-03T14:05:00' into 'Today, 14:05' for the proof wall."""
    from datetime import datetime
    moment = datetime.fromisoformat(iso_text)
    day, today = moment.date(), clock.today()
    if day == today:
        label = "Today"
    elif day == today - timedelta(days=1):
        label = "Yesterday"
    else:
        label = f"{moment:%a %b} {moment.day}"
    return f"{label}, {moment:%H:%M}"


if __name__ == "__main__":
    # Local only. With debug on, Flask runs the app twice (one copy watches your files),
    # so only start the reminder loop in the real one.
    if os.environ.get("WERKZEUG_RUN_MAIN") == "true":
        notify.start_reminder_loop()
    app.run(debug=True, host="0.0.0.0", port=config.PORT)

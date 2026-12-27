"""
Kanaf — a habit tracker for groups of two: you and your جار. Up to 3 جيران each, for now.

Locally:   python app.py   then open http://127.0.0.1:5001
Online:    deployed on Vercel (see README.md)
"""
import base64
import hashlib
import hmac
import json
import habit_names
import os
import re
import secrets
import time
from datetime import datetime, timezone
from datetime import timedelta
from urllib.parse import urlsplit

import webauthn
from flask import (Flask, Response, abort, flash, g, jsonify, redirect, render_template,
                   request, session, url_for)
from webauthn.helpers import base64url_to_bytes, bytes_to_base64url
from webauthn.helpers.structs import (AuthenticatorSelectionCriteria,
                                      ResidentKeyRequirement, UserVerificationRequirement)

import apns
import clock
import config
import database
import i18n
import notify
import poetry
import stats

# Static files live in public/static so Vercel can serve them from its CDN.
app = Flask(__name__, static_folder="public/static", static_url_path="/static")
app.secret_key = config.SECRET_KEY
app.permanent_session_lifetime = timedelta(days=365)  # stay logged in for a year
app.config["MAX_CONTENT_LENGTH"] = 4 * 1024 * 1024    # Vercel's request limit is ~4.5 MB

# ---------- Security ----------
#
# The sign-in cookie is the only one that matters, and it's locked down:
#   HttpOnly  - page scripts can't read it
#   Secure    - only ever sent over HTTPS
#   SameSite  - not sent along when another website posts to Kanaf
#   __Host-   - browsers refuse it unless it's Secure and tied to exactly this site
# There are no tracking, analytics or advertising cookies, and no third-party scripts.
ONLINE = bool(os.environ.get("VERCEL"))
app.config.update(
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SAMESITE="Lax",
    SESSION_COOKIE_SECURE=ONLINE,  # local testing runs on plain http
    SESSION_COOKIE_NAME="__Host-kanaf" if ONLINE else "kanaf",
    # Stay signed in for good on your own device: 10 years, renewed each visit. Only "Sign out" ends it.
    PERMANENT_SESSION_LIFETIME=timedelta(days=3650),
    SESSION_REFRESH_EACH_REQUEST=True,
)

SECURITY_HEADERS = {
    # Always use HTTPS for this site, for the next two years.
    "Strict-Transport-Security": "max-age=63072000; includeSubDomains; preload",
    # Only run scripts, styles, fonts and images from Kanaf itself. Nothing from elsewhere.
    "Content-Security-Policy": (
        "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' blob: data:; "
        "font-src 'self'; connect-src 'self'; object-src 'none'; base-uri 'none'; "
        "form-action 'self'; frame-ancestors 'none'; upgrade-insecure-requests"
    ),
    "X-Frame-Options": "DENY",                    # can't be shown inside another site
    "X-Content-Type-Options": "nosniff",          # files are only treated as what they say they are
    "Referrer-Policy": "same-origin",             # other sites never learn where you came from
    "Cross-Origin-Opener-Policy": "same-origin",
    "Cross-Origin-Resource-Policy": "same-origin",  # other sites can't embed your photos
    # Switch off browser features the app doesn't use. Passkeys only for this site.
    "Permissions-Policy": (
        "camera=(), microphone=(), geolocation=(), payment=(), usb=(), interest-cohort=(), "
        "browsing-topics=(), publickey-credentials-get=(self), publickey-credentials-create=(self)"
    ),
}


@app.before_request
def block_cross_site_posts():
    """Every change (log, delete, sign-in) is a POST. Refuse any POST that a browser says
    came from another website, so a bad link can't act as you (cross-site request forgery)."""
    if request.method != "POST":
        return
    origin = request.headers.get("Origin")
    site = request.headers.get("Sec-Fetch-Site")
    if origin and origin != request.host_url.rstrip("/") and origin.split("://", 1)[-1] != request.host:
        abort(403)
    if site and site not in ("same-origin", "none"):
        abort(403)


@app.after_request
def security_headers(response):
    for name, value in SECURITY_HEADERS.items():
        response.headers.setdefault(name, value)
    return response

def my_partners():
    """Your جيران (up to 3), looked up once per request."""
    if "partners" not in g:
        g.partners = database.partners(current_player()) if current_player() else []
    return g.partners


def group():
    """The group of two you're looking at: {"id", "paired_at"} of that جار, or None.
    Chosen with ?with=<id> on the website, or the X-Kanaf-With header in the app; else your first."""
    wanted = request.values.get("with") or request.headers.get("X-Kanaf-With")
    found = my_partners()
    return next((p for p in found if p["id"] == wanted), found[0] if found else None)


def circle():
    """You, then the جار of the group you're looking at."""
    if not current_player():
        return []
    partner = group()
    return [current_player()] + ([partner["id"]] if partner else [])


def race_logs(people, logs):
    """The logs the «ضد» race counts: those after the pair last reset the counter (all of them if never)."""
    since = database.race_from(*people) if len(people) == 2 else None
    return [log for log in logs if log["created_at"] > since] if since else logs


def summaries(people, logs):
    """Each person's side of the page. The streak is one per group, shared: it counts days you both logged.
    wins: days this person logged first in this group (since the last reset), the score on the «ضد» bar."""
    wins, _ = stats.first_wins(race_logs(people, logs), people)
    return [dict(stats.player_summary(p, logs, next((q for q in people if q != p), None)), wins=wins[p]) for p in people]


def habit_emoji(people=None):
    """Emoji for each category of these people (yours win if you share a name)."""
    found = {}
    for person in reversed(people or circle()):
        found.update({h["name"]: h["emoji"] for h in database.get_habits(person, include_removed=True)})
    return found


def private_habits(person):
    """One person's private categories, removed ones too, so their old logs stay private."""
    return {h["name"] for h in database.get_habits(person, include_removed=True) if h["private"]}


def private_pairs(people=None):
    """"person|habit" for every private category in the circle, to mark private logs."""
    return {f"{p}|{name}" for p in (people or circle()) for name in private_habits(p)}


def public_habits(person=None):
    person = person or current_player()
    return [{"name": h["name"], "emoji": h["emoji"], "private": h["private"]} for h in database.get_habits(person)]

database.init_db()
database.merge_habit_spellings()


# ---------- Sign-in with passkeys ----------
#
# A passkey is a key pair your phone makes and keeps behind Face ID / a fingerprint.
# The server only stores the public half, so there's no password to leak or guess.
# Anyone can make an account: a name and a passkey. After that, signing in is one tap.

SIGN_IN_ENABLED = True
OPEN_ENDPOINTS = {"login", "logout", "static", "cron_remind",
                  "passkey_register_options", "passkey_register_verify",
                  "passkey_login_options", "passkey_login_verify", "set_language",
                  "app_token", "link_redeem", "app_link_redeem", "sources_page", "privacy_page", "terms_page", "set_theme"}


def hash_secret(text):
    return hashlib.sha256(text.encode()).hexdigest()


@app.before_request
def require_sign_in():
    """Runs before every request. If sign-in is on, you must be signed in first.
    The website uses the sign-in cookie; the iPhone app sends "Authorization: Bearer <token>"."""
    header = request.headers.get("Authorization", "")
    if header.startswith("Bearer ") and request.endpoint != "cron_remind":
        player = database.player_for_token(hash_secret(header[7:].strip()))
        if not database.get_user(player):
            return jsonify(error="signed_out"), 401
        g.api_player = g.viewer = player
        return
    if not SIGN_IN_ENABLED or request.endpoint in OPEN_ENDPOINTS:
        return
    g.viewer = session.get("player")
    if not database.get_user(session.get("player")):
        if request.path.startswith("/api/"):
            return jsonify(error="signed_out"), 401
        return redirect(url_for("login", next=safe_next(request.full_path)))


@app.before_request
def remember_timezone():
    """Keep where each person lives, so their day ends at their own midnight.
    The app sends its phone's timezone in X-Kanaf-TZ; the website's page puts the browser's in a cookie."""
    clock.forget()                   # read timezones afresh: another server may have saved a change
    player = getattr(g, "api_player", None) or session.get("player")
    if player and database.get_user(player):
        clock.remember(player, request.headers.get("X-Kanaf-TZ") or request.cookies.get("tz"))


@app.before_request
def remember_language():
    """Keep each person's language, so the notifications they get are in it. Writes only on a change."""
    player = getattr(g, "api_player", None) or session.get("player")
    code = i18n.chosen_lang()
    if player and code and database.get_meta(f"lang:{player}") != code and database.get_user(player):
        database.set_meta(f"lang:{player}", code)


@app.after_request
def no_caching_pages(response):
    """Don't let the browser keep copies of pages or data. Otherwise, after signing out,
    the Back button would show the old signed-in page straight from the browser's memory."""
    if response.mimetype in ("text/html", "application/json"):
        response.headers["Cache-Control"] = "no-store"
    return response


def current_player():
    """Who is signed in on this device (or in the app), or None when sign-in is off."""
    if g.get("api_player"):
        return g.api_player
    return session.get("player") if SIGN_IN_ENABLED else None


def safe_next(path):
    """Only allow going on to a page of this site after signing in, never another website."""
    if path and path.startswith("/") and not path.startswith("//") and "\\" not in path:
        return path.rstrip("?")
    return None


def relying_party():
    """Passkeys are tied to the site's domain. Returns (domain, origin) for this request."""
    host = request.host.split(":")[0]
    scheme = "http" if host in ("localhost", "127.0.0.1") else "https"
    return host, f"{scheme}://{request.host}"


def sign_in_as(player):
    session.clear()
    session["player"] = player
    session.permanent = True


@app.route("/login")
def login():
    if not SIGN_IN_ENABLED:
        return redirect(url_for("home"))
    return render_template("login.html", next_page=safe_next(request.args.get("next")) or "/")


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))


@app.route("/passkey/register/options", methods=["POST"])
def passkey_register_options():
    """Step 1 of making an account: your name, then a challenge for your phone to make a passkey."""
    data = request.get_json(silent=True) or {}
    name = clean_guest_name(data.get("name"))
    if not name:
        return jsonify(error=i18n.t("bad_guest_name")), 400
    if too_many_signups():
        return jsonify(error=i18n.t("signup_wait")), 429
    handle = secrets.token_bytes(16)          # the passkey's user handle: random, never your name

    rp_id, _ = relying_party()
    options = webauthn.generate_registration_options(
        rp_id=rp_id,
        rp_name="Kanaf",
        user_id=handle,
        user_name=name,
        user_display_name=name,
        authenticator_selection=AuthenticatorSelectionCriteria(
            resident_key=ResidentKeyRequirement.REQUIRED,  # lets you sign in without typing a name
            user_verification=UserVerificationRequirement.PREFERRED,
        ),
    )
    session["register"] = {"name": name, "challenge": bytes_to_base64url(options.challenge)}
    return Response(webauthn.options_to_json(options), mimetype="application/json")


@app.route("/passkey/register/verify", methods=["POST"])
def passkey_register_verify():
    """Step 2: the phone made a key pair. Check its answer and save the public key."""
    pending = session.pop("register", None)
    if not pending:
        return jsonify(error=i18n.t("start_again")), 400
    rp_id, origin = relying_party()
    try:
        verified = webauthn.verify_registration_response(
            credential=request.get_data(as_text=True),
            expected_challenge=base64url_to_bytes(pending["challenge"]),
            expected_rp_id=rp_id,
            expected_origin=origin,
        )
    except Exception as error:
        app.logger.warning("Passkey registration failed: %s", error)
        return jsonify(error=i18n.t("couldnt_save")), 400

    user_id = database.new_user(pending["name"])
    if not database.add_passkey(bytes_to_base64url(verified.credential_id), user_id,
                                verified.credential_public_key, verified.sign_count):
        database.delete_user(user_id)
        return jsonify(error=i18n.t("couldnt_save")), 400
    count_signup()
    sign_in_as(user_id)
    return jsonify(ok=True)


SIGNUPS_PER_HOUR = 30      # new accounts, from everyone together: slows down anyone making accounts in bulk


def too_many_signups():
    recent = [t for t in json.loads(database.get_meta("signups") or "[]") if t > now_text(-timedelta(hours=1))]
    return len(recent) >= SIGNUPS_PER_HOUR


def count_signup():
    recent = [t for t in json.loads(database.get_meta("signups") or "[]") if t > now_text(-timedelta(hours=1))]
    database.set_meta("signups", json.dumps(recent + [now_text()]))


@app.route("/passkey/login/options", methods=["POST"])
def passkey_login_options():
    """Step 1 of signing in: send a challenge for the phone to sign."""
    rp_id, _ = relying_party()
    options = webauthn.generate_authentication_options(
        rp_id=rp_id, user_verification=UserVerificationRequirement.PREFERRED)
    session["login_challenge"] = bytes_to_base64url(options.challenge)
    return Response(webauthn.options_to_json(options), mimetype="application/json")


@app.route("/passkey/login/verify", methods=["POST"])
def passkey_login_verify():
    """Step 2: check the signature with the public key we saved, then sign that player in."""
    challenge = session.pop("login_challenge", None)
    credential = request.get_json(silent=True) or {}
    saved = database.get_passkey(credential.get("id", ""))
    if not challenge or not saved or not database.get_user(saved["player"]):
        return jsonify(error=i18n.t("unknown_passkey")), 400
    rp_id, origin = relying_party()
    try:
        verified = webauthn.verify_authentication_response(
            credential=credential,
            expected_challenge=base64url_to_bytes(challenge),
            expected_rp_id=rp_id,
            expected_origin=origin,
            credential_public_key=saved["public_key"],
            credential_current_sign_count=saved["sign_count"],
        )
    except Exception as error:
        app.logger.warning("Passkey sign-in failed: %s", error)
        return jsonify(error=i18n.t("signin_failed")), 400

    database.update_sign_count(credential["id"], verified.new_sign_count)
    sign_in_as(saved["player"])
    return jsonify(ok=True)


# ---------- Pages ----------

@app.route("/")
def home():
    people = circle()
    logs = database.get_logs(people)
    sealed_ids = database.sealed_log_ids([item["id"] for item in logs[:12]])
    nudges = nudges_for(current_player()) if current_player() else []
    if nudges:
        database.mark_nudges_seen(current_player())  # shown once, then gone
    return render_template(
        "index.html",
        players=summaries(people, logs),
        habits=public_habits(),
        habit_emoji=habit_emoji(people),
        score=stats.week_score(logs, people),
        feed=[dict(item, sealed=item["id"] in sealed_ids) for item in logs[:12]],
        private_habits=private_pairs(people),
        groups=[{"id": p["id"], "name": i18n.display_name(p["id"])} for p in my_partners()],
        group_id=people[1] if len(people) > 1 else None,
        today=clock.today(current_player()),   # the date heading: their own today
        me=current_player(),
        nudges=nudges,
    )


def save_log(player, habit, sealed=None):
    """Check and save one log, then notify. Shared by the website and the iPhone app.
    Notes and photos come only sealed, from the app: the server never sees either. The website logs without them.
    Returns (http_status, message_key, streak)."""
    # Never trust incoming data: you log only for yourself, and only your own categories.
    if not player or player != current_player():
        return 403, None, 0
    if habit not in {h["name"] for h in database.get_habits(player)}:
        return 400, None, 0
    private = habit in private_habits(player)
    emoji = habit_emoji([player]).get(habit, "")
    if sealed:
        mine = set(database.devices_of(player))
        # A private log's note is sealed only for your own phones, and never carries a photo.
        if private and (sealed["photo"] or not set(sealed["envelopes"]) <= mine):
            return 400, "sealed_bad", 0
    partner = group()["id"] if group() else None
    log_id = database.add_log(player, habit, "", with_player=partner)   # this log belongs to this group only
    if sealed:
        database.save_seal(log_id, sealed["note"], sealed["photo"], sealed["envelopes"])

    pair_logs = database.get_logs([player] + ([partner] if partner else []))
    streak = stats.current_streak(player, pair_logs, partner=partner)
    if partner:     # your جار's Dynamic Island shines. Never the habit's name: only that you scored.
        code = i18n.player_lang(partner)
        first = stats.first_wins(race_logs([partner, player], pair_logs), [partner, player])[1] == player
        name = i18n.display_name(player, code)
        if push_race(partner, player, i18n.t_in(code, "live_first" if first else "live_scored", name=name)):
            return 200, "logged", streak
    days = f"Streak: {streak} day{'s' if streak != 1 else ''}"
    if player not in config.PLAYERS:
        return 200, "logged", streak    # the shared ntfy channel is only for the first pair; push comes later
    if private:
        # The notification goes to both phones, so it never includes the note.
        notify.send(f"{i18n.display_name(player)} stayed clean today {emoji}",
                    f"{days}\n\n{poetry.as_text(poetry.pick('clean'))}", ["shield"])
    else:   # the note is sealed: the server can't read it, so it never goes in a notification
        notify.send(f"{i18n.display_name(player)} did {habit} {emoji}",
                    f"{days}\n\n{poetry.as_text(poetry.pick('pride'))}", ["white_check_mark"])
    return 200, "logged", streak


@app.route("/log", methods=["POST"])
def log():
    form = request.form
    # The website takes no notes or photos: they're sealed on the iPhone, so the server never sees them.
    status, key, streak = save_log(form.get("player", ""), form.get("habit", ""))
    if status in (400, 403) and key is None:
        abort(status)
    if key == "note_required":
        flash(i18n.t("note_required"), "error")
    else:
        flash(i18n.t("logged", habit=i18n.habit_label(form["habit"]),
                     player=i18n.player_label(form["player"]), n=streak), "ok")
    back = {"with": form.get("with")} if form.get("with") else {}
    return redirect(url_for("home", **back))  # redirect so refreshing doesn't log twice


@app.route("/delete/<int:log_id>", methods=["POST"])
def delete(log_id):
    """Delete a log made by mistake. You can only delete your own."""
    if database.delete_log(log_id, current_player()):
        flash(i18n.t("deleted"), "ok")
    else:
        flash(i18n.t("only_own_delete"), "error")
    return redirect(url_for("home"))


# ---------- The iPhone app ----------
#
# Signing in, with PKCE (the same protection banking apps use):
#  1. The app makes a random secret ("verifier") and sends only its SHA-256 hash ("challenge")
#     to /app/authorize, inside Apple's secure sign-in sheet.
#  2. You sign in there with your passkey. The server makes a one-time code, valid for
#     2 minutes, and hands it back to the app through the kanaf:// link.
#  3. The app trades code + verifier for a token at /api/app/token. Another app that grabbed
#     the code still couldn't use it, because it never had the verifier.
# The token lives in the iPhone's Keychain. Only its hash is stored here.

CODE_LIFETIME = timedelta(minutes=2)


@app.route("/app/authorize")
def app_authorize():
    challenge = request.args.get("challenge", "")
    state = request.args.get("state", "")
    if not (40 <= len(challenge) <= 128 and challenge.replace("-", "").replace("_", "").isalnum()):
        abort(400)
    if not state.replace("-", "").replace("_", "").isalnum() or len(state) > 128:
        abort(400)
    player = current_player()
    if not player:
        abort(403)
    code = secrets.token_urlsafe(32)
    expires = (datetime.now(timezone.utc).replace(tzinfo=None) + CODE_LIFETIME).isoformat(timespec="seconds")
    database.save_app_code(hash_secret(code), player, challenge, expires)
    return redirect(f"kanaf://signed-in?code={code}&state={state}")


@app.route("/api/app/token", methods=["POST"])
def app_token():
    data = request.get_json(silent=True) or {}
    code, verifier = str(data.get("code", "")), str(data.get("verifier", ""))
    saved = database.take_app_code(hash_secret(code)) if code else None  # one use only
    if not saved or saved["expires_at"] < datetime.now(timezone.utc).replace(tzinfo=None).isoformat(timespec="seconds"):
        return jsonify(error="expired"), 400
    expected = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).decode().rstrip("=")
    if not hmac.compare_digest(expected, saved["challenge"]):
        return jsonify(error="wrong_verifier"), 400
    token = secrets.token_urlsafe(32)
    database.add_app_token(hash_secret(token), saved["player"])
    return jsonify(token=token, player=saved["player"])


# ---------- Link a device: sign in on a new device with a one-time code, no new passkey, no web window ----------

LINK_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"   # no 0/O or 1/I to misread
LINK_LIFETIME = timedelta(minutes=5)
LINK_MAX_FAILURES = 20                              # wrong codes, all devices, per 15 minutes


def now_text(delta=timedelta()):
    return (datetime.now(timezone.utc).replace(tzinfo=None) + delta).isoformat(timespec="seconds")


def new_link_code(player):
    """10 characters (50 bits), shown as ABCDE-FGHJK. Stored only as a hash; works once, for 5 minutes."""
    code = "".join(secrets.choice(LINK_ALPHABET) for _ in range(10))
    database.save_app_code(hash_secret(code), player, "link", now_text(LINK_LIFETIME))
    return f"{code[:5]}-{code[5:]}"


def redeem_link_code(typed, kind="link"):
    """Returns the person the code belongs to, or None. Too many wrong codes locks redeeming for a while.
    kind: "link" (sign in on another device) or "invite" (become their جار)."""
    failures = [t for t in json.loads(database.get_meta("link_failures") or "[]") if t > now_text(-timedelta(minutes=15))]
    if len(failures) >= LINK_MAX_FAILURES:
        return None
    code = "".join(ch for ch in (typed or "").upper() if ch in LINK_ALPHABET)
    saved = database.take_app_code(hash_secret(code)) if len(code) == 10 else None
    if saved and saved["challenge"] == kind and saved["expires_at"] >= now_text() and database.get_user(saved["player"]):
        return saved["player"]
    database.set_meta("link_failures", json.dumps(failures + [now_text()]))
    return None


@app.route("/link/new", methods=["POST"])
def link_new():
    return render_template("link.html", code=new_link_code(current_player()))


@app.route("/link/redeem", methods=["POST"])
def link_redeem():
    player = redeem_link_code(request.form.get("code"))
    if not player:
        flash(i18n.t("link_bad"), "error")
        return redirect(url_for("login"))
    sign_in_as(player)
    return redirect(url_for("home"))


@app.route("/api/app/link/new", methods=["POST"])
def app_link_new():
    return jsonify(code=new_link_code(current_player()), minutes=5)


@app.route("/api/app/link/redeem", methods=["POST"])
def app_link_redeem():
    player = redeem_link_code((request.get_json(silent=True) or {}).get("code"))
    if not player:
        return jsonify(error="link_bad"), 400
    token = secrets.token_urlsafe(32)
    database.add_app_token(hash_secret(token), player)
    return jsonify(token=token, player=player)


@app.route("/api/app/signout", methods=["POST"])
def app_signout():
    header = request.headers.get("Authorization", "")
    if header.startswith("Bearer "):
        database.delete_app_token(hash_secret(header[7:].strip()))
    return jsonify(ok=True)


@app.route("/api/app/state")
def app_state():
    """Everything the app's home screen needs, in one go."""
    me_id = current_player()
    people = circle()
    logs = database.get_logs(people)
    feed = []
    hidden = private_pairs(people)
    shown = [item["id"] for item in logs[:30]]
    sealed_ids = database.sealed_log_ids(shown)
    notes = database.sealed_notes(shown)
    device = request.headers.get("X-Kanaf-Device", "")
    keys = database.envelopes_for(shown, device) if database.device_owner(device) == me_id else {}
    signers = database.signing_keys({json.loads(body).get("from", "") for body in keys.values()})
    for item in logs[:30]:
        private = f"{item['player']}|{item['habit']}" in hidden
        mine = item["player"] == me_id
        feed.append({
            # A habit your جار is leaving is never named to you: only that they held firm (صمدت).
            "id": item["id"], "player": item["player"], "habit": item["habit"] if (mine or not private) else STEADFAST,
            "created_at": item["created_at"], "private": private, "mine": mine,
            # A private note is only ever sent to its owner.
            "note": item["note"] if (mine or not private) else None,
            "has_photo": bool(item["has_photo"]) and not private,
            "sealed": item["id"] in sealed_ids,
            # The note, sealed, with the key wrapped for this phone. Only this phone can open it.
            "sealed_note": notes.get(item["id"]) if (mine or not private) else None,
            "envelope": json.loads(keys[item["id"]]) if item["id"] in keys else None,
            "sender_signing": signers.get(json.loads(keys[item["id"]]).get("from", "")) if item["id"] in keys else None,
        })
    return jsonify(
        me=me_id,
        players=summaries(people, logs),
        score=stats.week_score(logs, people),
        habits=public_habits(),
        feed=feed,
        nudges=nudges_for(me_id),
        review=stats.two_week_review([dict(l, habit=STEADFAST) if l["player"] != me_id and f"{l['player']}|{l['habit']}" in hidden
                                      else l for l in logs], people, group()["paired_at"] if group() else None),
        names={p: i18n.display_name(p) for p in people},
        groups=[{"id": p["id"], "name": i18n.display_name(p["id"])} for p in my_partners()],
        group=people[1] if len(people) > 1 else None,
        max_groups=database.MAX_PAIRS,
        first_today=stats.first_wins(race_logs(people, logs), people)[1],     # who logged first today in this group
    )


# ---------- The Dynamic Island: the «ضد» race as a Live Activity, updated by Apple push ----------

LIVE_HOURS = 8          # a Live Activity stays live this long; after that the server starts a fresh one


def live_state(viewer, partner):
    """The race as `viewer` sees it, in the shape of RaceAttributes.ContentState (RaceActivity.swift)."""
    pair = [viewer, partner]
    logs = database.get_logs(pair)
    wins, _ = stats.first_wins(race_logs(pair, logs), pair)
    me, them = stats.player_summary(viewer, logs, partner), stats.player_summary(partner, logs, viewer)
    return {"myScore": wins.get(viewer, 0), "theirScore": wins.get(partner, 0), "streak": me["streak"],
            "myDone": me["done_today"], "theirDone": them["done_today"]}


def push_race(recipient, partner, flash, body=""):
    """Make `recipient`'s Dynamic Island shine with `flash` (their race with `partner`): update the running
    Live Activity, or start one if none is live. Returns True if Apple took it (else the caller uses ntfy)."""
    if not apns.configured():
        return False
    now = time.time()
    state = dict(live_state(recipient, partner), flash=flash, flashID=int(now), flashAt=now)
    alert = {"title": flash, "body": body, "sound": "default"}
    tokens = database.live_tokens(recipient)
    fresh = (clock.now() - timedelta(hours=LIVE_HOURS)).isoformat(timespec="seconds")

    def deliver(t, aps):
        result = apns.send(t["token"], {"aps": dict(aps, timestamp=int(now), alert=alert)}, t["sandbox"])
        if result == "gone":
            database.forget_live_token(t["token"])
        return result == "ok"

    sent = False
    for t in tokens:
        if t["kind"] == "update" and t["partner"] == partner and t["created_at"] > fresh:
            sent |= deliver(t, {"event": "update", "content-state": state, "stale-date": int(now) + LIVE_HOURS * 3600})
    if not sent:
        code = i18n.player_lang(recipient)
        attributes = {"groupID": partner, "myName": i18n.display_name(recipient, code),
                      "theirName": i18n.display_name(partner, code), "arabic": code == "ar"}
        for t in tokens:
            if t["kind"] == "start":
                sent |= deliver(t, {"event": "start", "content-state": state, "attributes-type": "RaceAttributes",
                                    "attributes": attributes, "stale-date": int(now) + LIVE_HOURS * 3600})
    return sent


@app.route("/api/app/live/token", methods=["POST"])
def app_live_token():
    """A Live Activity push token from the app: "start" (this phone's push-to-start) or "update" (one group's)."""
    data = request.get_json(silent=True) or {}
    kind, token, device_id = data.get("kind"), str(data.get("token", "")), data.get("device_id")
    partner = str(data.get("group") or "")
    if kind not in ("start", "update") or not re.fullmatch(r"[0-9a-f]{32,400}", token) or not valid_device_id(device_id):
        return jsonify(error="token_bad"), 400
    if kind == "update" and partner not in {p["id"] for p in my_partners()}:
        return jsonify(error="not_your_group"), 400
    database.save_live_token(token, kind, current_player(), device_id, partner if kind == "update" else "",
                             bool(data.get("sandbox")))
    return jsonify(ok=True)


@app.route("/api/app/race/reset", methods=["POST"])
def app_race_reset():
    """Either of you can start the «ضد» counter again from 0 for this group. Your جار is told."""
    me, partner = current_player(), group()
    if not me or not partner:
        return jsonify(error="no_partner"), 400
    database.reset_race(me, partner["id"])
    code = i18n.player_lang(partner["id"])
    if push_race(partner["id"], me, i18n.t_in(code, "race_reset_push", name=i18n.display_name(me, code))):
        return jsonify(ok=True)
    notify.send(i18n.t_in(code, "race_reset_push", name=i18n.display_name(me, code)), "", ["arrows_counterclockwise"])
    return jsonify(ok=True)


@app.route("/api/app/log", methods=["POST"])
def app_log():
    # Notes and photos come only sealed (end to end). Plain "note" and "photo" fields are ignored.
    # A note that can't be checked (say, sealed for a phone that isn't registered any more) is dropped,
    # but the session is still saved: a log must never be lost because of its note.
    sealed = read_sealed(request.form.get("sealed_note"), request.files.get("sealed"), request.form.get("envelopes"))
    dropped = sealed == "bad"
    status, key, streak = save_log(current_player(), request.form.get("habit", ""), None if dropped else sealed)
    if key == "sealed_bad":
        dropped = True
        status, key, streak = save_log(current_player(), request.form.get("habit", ""), None)
    if status != 200:
        return jsonify(error=key or "not_allowed"), status
    return jsonify(ok=True, streak=streak, note_saved=not dropped)


@app.route("/api/app/delete/<int:log_id>", methods=["POST"])
def app_delete(log_id):
    if not database.delete_log(log_id, current_player()):
        return jsonify(error="not_yours"), 403
    return jsonify(ok=True)


# ---------- Nudges: poke your friend, with a verse ----------

NUDGE_GAP = timedelta(minutes=30)


def other_player(player=None):
    """The جار of the group you're looking at, or None."""
    partner = group()
    return partner["id"] if partner else None


def send_nudge(sender, message=None, kind="poetry"):
    """Returns "sent", "wait" (nudged less than 30 minutes ago) or "no".
    message: your own words; without them, a random line of poetry goes, or a hadith if kind is "hadith"."""
    message = " ".join((message or "").split())[:200] or None
    target = other_player()
    if not sender or not target:
        return "no"
    last = database.last_nudge_time(sender)
    if last and datetime.fromisoformat(last) > clock.now() - NUDGE_GAP:
        return "wait"
    index = poetry.VERSES.index(poetry.pick("effort", "hadith" if kind == "hadith" else "poetry"))
    database.add_nudge(sender, target, index, message)
    code = i18n.player_lang(target)
    if push_race(target, sender, i18n.t_in(code, "live_nudged", name=i18n.display_name(sender, code)),
                 message or poetry.as_text(poetry.VERSES[index])):
        return "sent"
    if target not in config.PLAYERS:
        return "sent"          # shown in their app; phone push comes with Apple push notifications
    code = i18n.player_lang(target)              # the nudge reaches the target, in their language
    notify.send(i18n.t_in(code, "nudged_push", sender=i18n.display_name(sender, code), target=i18n.display_name(target, code)),
                message or poetry.as_text(poetry.VERSES[index]), ["wave"])
    return "sent"


def nudges_for(player):
    """Unseen nudges for this player, each with its verse."""
    found = []
    for n in database.unseen_nudges(player):
        verse = poetry.VERSES[n["verse"] % len(poetry.VERSES)]
        found.append({"from": n["from_player"], "created_at": n["created_at"], "message": n.get("message"),
                      "verse": {k: verse[k] for k in ("first", "second", "poet")}, "hadith": poetry.is_hadith(verse)})
    return found


@app.route("/sources")
def sources_page():
    """Where everything comes from: public-domain texts, credited ideas, licensed fonts and code."""
    import sources
    return render_template("sources.html", sources=sources.SOURCES)


@app.route("/nudge", methods=["POST"])
def nudge():
    me_id = current_player()
    result = send_nudge(me_id, request.form.get("message"), request.form.get("kind", "poetry"))
    if result == "sent":
        flash(i18n.t("nudged", name=i18n.player_label(other_player(me_id))), "ok")
    elif result == "wait":
        flash(i18n.t("nudge_wait"), "error")
    return redirect(url_for("home", **{"with": request.form.get("with")} if request.form.get("with") else {}))


def clean_guest_name(raw):
    """A friend's name: letters, spaces and . ' - only, up to 24. None if it isn't one."""
    name = " ".join((raw or "").split())
    return name if re.fullmatch(r"[^\W\d_][\w .'-]{0,23}", name, re.UNICODE) else None


def rename_guest(raw, target=None):
    """What you call one of your جيران. Only you see it. Returns (ok, message)."""
    target = target or other_player()
    if target not in {p["id"] for p in my_partners()}:
        return False, i18n.t("rename_wait")
    name = clean_guest_name(raw)
    if not name:
        return False, i18n.t("bad_guest_name")
    database.set_nickname(current_player(), target, name)
    return True, i18n.t("renamed", name=name)


@app.route("/api/app/guest-name", methods=["POST"])
def app_guest_name():
    data = request.get_json(silent=True) or {}
    ok, message = rename_guest(data.get("name"), data.get("with"))
    return (jsonify(ok=True, message=message), 200) if ok else (jsonify(error=message), 400)


@app.route("/settings")
def settings_page():
    """Kept off the home page: your جيران, invites, and deleting your account."""
    return render_template("settings.html",
                           friends=[{"id": p["id"], "name": i18n.display_name(p["id"])} for p in my_partners()],
                           room=len(my_partners()) < database.MAX_PAIRS, invite=request.args.get("invite"))


@app.route("/guest-name", methods=["POST"])
def guest_name():
    ok, message = rename_guest(request.form.get("name"), request.form.get("with"))
    flash(message, "ok" if ok else "error")
    return redirect(url_for("settings_page"))


# ---------- End-to-end encrypted photos ----------
#
# Each phone makes its own keys inside its Secure Enclave (Apple's key chip); they never leave it.
# The server gets only public keys, P-256 (65 bytes, X9.63):
#   identity  - long-term key agreement              signing - long-term ECDSA signing
#   spk       - a signed prekey, renewed every week   prekeys - one-time X25519 keys, each used once
# To send a photo, the phone seals it with a fresh random key (AES-GCM), then wraps that key for every
# phone in the group of two (both of yours and your جار's): ECDH with a fresh ephemeral key against
# the phone's identity, signed prekey and a one-time prekey, through HKDF. The envelope is signed.
# Forward secrecy: the one-time prekey is handed out once and its private half is deleted on the phone
# after use, and old signed prekeys are deleted too. So someone who later steals a phone's keys, and has
# every sealed photo the server ever kept, still can't open photos that phone no longer holds.

def b64_key(value, size=65):
    """A base64 public key of the right length, or None."""
    try:
        raw = base64.b64decode(value or "", validate=True)
    except Exception:
        return None
    return value if len(raw) == size else None


def valid_device_id(value):
    return isinstance(value, str) and re.fullmatch(r"[A-Za-z0-9_-]{16,64}", value) is not None


@app.route("/api/app/e2e/device", methods=["POST"])
def app_e2e_device():
    """Register this phone's public keys (or renew its signed prekey), and top up one-time prekeys."""
    from cryptography.hazmat.primitives import hashes
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.hazmat.primitives.asymmetric.utils import encode_dss_signature
    data = request.get_json(silent=True) or {}
    device_id = data.get("device_id")
    keys = {k: b64_key(data.get(k)) for k in ("identity", "signing", "spk")}
    keys["spk_sig"] = b64_key(data.get("spk_sig"), 64)
    keys["spk_id"] = data.get("spk_id")
    if not valid_device_id(device_id) or not all(keys.values()) or not isinstance(keys["spk_id"], int):
        return jsonify(error="keys_bad"), 400
    try:   # the signed prekey must really be signed by this phone's signing key (ECDSA P-256, as Apple's CryptoKit makes it)
        sig = base64.b64decode(keys["spk_sig"])
        der = encode_dss_signature(int.from_bytes(sig[:32], "big"), int.from_bytes(sig[32:], "big"))
        ec.EllipticCurvePublicKey.from_encoded_point(ec.SECP256R1(), base64.b64decode(keys["signing"])).verify(
            der, base64.b64decode(keys["spk"]), ec.ECDSA(hashes.SHA256()))
        for k in ("identity", "spk"):   # real points on the curve
            ec.EllipticCurvePublicKey.from_encoded_point(ec.SECP256R1(), base64.b64decode(keys[k]))
    except Exception:
        return jsonify(error="keys_bad"), 400
    if not database.save_device(device_id, current_player(), keys):
        return jsonify(error="device_taken"), 409
    prekeys = [{"id": k["id"], "pub": k["pub"]} for k in (data.get("prekeys") or [])
               if isinstance(k, dict) and isinstance(k.get("id"), int) and b64_key(k.get("pub"))]
    return jsonify(ok=True, prekeys=database.add_prekeys(device_id, prekeys))


@app.route("/api/app/e2e/device/remove", methods=["POST"])
def app_e2e_device_remove():
    database.remove_device((request.get_json(silent=True) or {}).get("device_id"), current_player())
    return jsonify(ok=True)


@app.route("/api/app/e2e/keys")
def app_e2e_keys():
    """The public keys of every phone in this group of two, for the safety number. Uses up nothing."""
    return jsonify(devices=database.device_list(circle()))


@app.route("/api/app/e2e/bundles")
def app_e2e_bundles():
    """Public keys of every phone in this group of two, to seal a photo for. Each takes a one-time prekey."""
    return jsonify(devices=database.key_bundles(circle()))


@app.route("/api/app/e2e/photo/<int:log_id>")
def app_e2e_photo(log_id):
    """The sealed photo and the key wrapped for this phone. Only the phone can open either."""
    device_id = request.args.get("device", "")
    if database.device_owner(device_id) != current_player():
        return jsonify(error="not_yours"), 403
    found = database.get_sealed_photo(log_id, device_id, circle())
    if not found:
        return jsonify(error="no_key"), 404
    data, envelope = found
    envelope = json.loads(envelope)
    sender = database.device_keys(envelope.get("from", ""))   # to check the envelope's signature on the phone
    return jsonify(data=base64.b64encode(data).decode(), envelope=envelope,
                   sender_signing=sender["signing"] if sender else None)


def read_sealed(note_text, file, envelopes_text):
    """{"note", "photo", "envelopes"} for a sealed log, None for none, or "bad".
    Every envelope must be for a phone in this group of two."""
    if not note_text and not file:
        return None
    try:
        note = base64.b64decode(note_text or "", validate=True) or None
        envelopes = json.loads(envelopes_text or "")
    except ValueError:
        return "bad"
    photo = file.read() if file else None
    if (note and len(note) > 4000) or not isinstance(envelopes, dict) or not envelopes or len(envelopes) > 20:
        return "bad"
    allowed = set(circle())
    for device_id, body in envelopes.items():
        if not isinstance(body, dict) or database.device_owner(device_id) not in allowed or len(json.dumps(body)) > 2000:
            return "bad"
    return {"note": note, "photo": photo, "envelopes": {d: json.dumps(b) for d, b in envelopes.items()}}


# ---------- Your جار: invite, accept, part ways; and deleting your account ----------

INVITE_LIFETIME = timedelta(days=7)


def new_invite():
    """A code your friend types (or opens as a link) to become your جار. Works once, for 7 days."""
    code = "".join(secrets.choice(LINK_ALPHABET) for _ in range(10))
    database.save_app_code(hash_secret(code), current_player(), "invite", now_text(INVITE_LIFETIME))
    return f"{code[:5]}-{code[5:]}"


def accept_invite(typed):
    """Returns "ok" or the reason it didn't work."""
    if len(my_partners()) >= database.MAX_PAIRS:
        return "invite_have_partner"
    inviter = redeem_link_code(typed, kind="invite")
    if not inviter or inviter == current_player():
        return "invite_bad"
    result = database.pair(current_player(), inviter)
    return {"ok": "ok", "already": "invite_already", "full": "invite_taken"}.get(result, "invite_bad")


@app.route("/api/app/invite", methods=["POST"])
def app_invite():
    if len(my_partners()) >= database.MAX_PAIRS:
        return jsonify(error="invite_have_partner"), 400
    code = new_invite()
    return jsonify(code=code, link=url_for("join_page", code=code, _external=True), days=7)


@app.route("/api/app/invite/accept", methods=["POST"])
def app_invite_accept():
    result = accept_invite((request.get_json(silent=True) or {}).get("code"))
    return (jsonify(ok=True), 200) if result == "ok" else (jsonify(error=result), 400)


@app.route("/api/app/partner/leave", methods=["POST"])
def app_partner_leave():
    target = (request.get_json(silent=True) or {}).get("with")
    if target not in {p["id"] for p in my_partners()}:
        return jsonify(error="not_yours"), 400
    database.unpair(current_player(), target)
    return jsonify(ok=True)


@app.route("/api/app/account/delete", methods=["POST"])
def app_account_delete():
    """Apple asks that you can delete your account from inside the app. Everything goes, for good."""
    database.delete_user(current_player())
    return jsonify(ok=True)


@app.route("/join/<code>")
def join_page(code):
    """An invite link. After signing in (or making an account), you land here and become their جار."""
    result = accept_invite(code)
    flash(i18n.t("invite_joined") if result == "ok" else i18n.t(result), "ok" if result == "ok" else "error")
    return redirect(url_for("home"))


@app.route("/invite", methods=["POST"])
def invite_page():
    if len(my_partners()) >= database.MAX_PAIRS:
        flash(i18n.t("invite_have_partner"), "error")
        return redirect(url_for("settings_page"))
    return redirect(url_for("settings_page", invite=new_invite()))


@app.route("/invite/accept", methods=["POST"])
def invite_accept_page():
    result = accept_invite(request.form.get("code"))
    flash(i18n.t("invite_joined") if result == "ok" else i18n.t(result), "ok" if result == "ok" else "error")
    return redirect(url_for("home" if result == "ok" else "settings_page"))


@app.route("/partner/leave", methods=["POST"])
def partner_leave_page():
    target = request.form.get("with")
    if target in {p["id"] for p in my_partners()}:
        database.unpair(current_player(), target)
    flash(i18n.t("partner_left"), "ok")
    return redirect(url_for("settings_page"))


@app.route("/account/delete", methods=["POST"])
def account_delete_page():
    if request.form.get("confirm") != "1":
        abort(400)
    database.delete_user(current_player())
    session.clear()
    return redirect(url_for("login"))


@app.route("/privacy")
def privacy_page():
    return render_template("privacy.html")


@app.route("/terms")
def terms_page():
    """Terms of use (the EULA): Kanaf belongs to its maker alone."""
    return render_template("terms.html")


@app.route("/api/app/nudge", methods=["POST"])
def app_nudge():
    body = request.get_json(silent=True) or {}
    result = send_nudge(current_player(), body.get("message"), body.get("kind", "poetry"))
    if result != "sent":
        return jsonify(error=result), 429 if result == "wait" else 400
    return jsonify(ok=True)


@app.route("/api/app/nudges/seen", methods=["POST"])
def app_nudges_seen():
    database.mark_nudges_seen(current_player())
    return jsonify(ok=True)


# ---------- Habit categories: add and remove ----------

MAX_HABITS = 12


def change_habits(action, name, emoji="", private=False, owner=None):
    """Your own categories. Returns "ok", or the reason it was refused."""
    owner = owner or current_player()
    name = " ".join((name or "").split())[:30]
    emoji = (emoji or "").strip()[:8] or "⭐️"
    if not name:
        return "habit_name"
    if action == "add":
        name = habit_names.canonical(name)      # حفظ قرآن، تلاوة، Quran ... are one habit
        if habit_names.leaves_faith(name, leaving=private):
            return "habit_sacred"               # Islam and its practices are never a habit to leave
        mine = database.get_habits(owner)
        if len(mine) >= MAX_HABITS and name not in {h["name"] for h in mine}:
            return "habit_limit"
        database.add_habit(owner, name, emoji, private)
    else:
        if len(database.get_habits(owner)) <= 1:
            return "habit_last"
        database.remove_habit(owner, name)
    return "ok"


@app.route("/habits/<action>", methods=["POST"])
def habits_page(action):
    if action not in ("add", "remove"):
        return redirect(url_for("home"))
    name = " ".join((request.form.get("name") or "").split())[:30]
    result = change_habits(action, name, request.form.get("emoji"), request.form.get("private") == "1")
    if result != "ok":
        flash(i18n.t(result), "error")
    else:
        shown = i18n.habit_label(habit_names.canonical(name) if action == "add" else name)
        flash(i18n.t("habit_added" if action == "add" else "habit_removed", name=shown), "ok")
    back = {"with": request.form.get("with")} if request.form.get("with") else {}
    return redirect(url_for("home", **back))


@app.route("/api/app/habits/<action>", methods=["POST"])
def app_habits(action):
    if action not in ("add", "remove"):
        return jsonify(error="action"), 404
    data = request.get_json(silent=True) or {}
    result = change_habits(action, data.get("name"), data.get("emoji"), bool(data.get("private")))
    if result != "ok":
        return jsonify(error=result), 400
    return jsonify(ok=True, habits=public_habits())


# ---------- Data for the charts (the browser fetches this with JavaScript) ----------

@app.route("/api/stats")
def api_stats():
    people = circle()
    me = current_player()
    if me and request.args.get("all"):
        return jsonify(all_jiran_stats(me))
    # Habits that exist now. Your جار's habits they're leaving stay private.
    hidden = {(p, h["name"]) for p in people if p != me for h in database.get_habits(p) if h["private"]}
    logs = database.get_logs(people)
    logged = {(l["player"], l["habit"]) for l in logs}
    # Yours always; your جار's only once they've logged them, so their unused habits don't fill your chart.
    names = [h["name"] for p in people for h in database.get_habits(p)
             if (p, h["name"]) not in hidden and (p == me or (p, h["name"]) in logged)]
    habit_logs = [l for l in logs if (l["player"], l["habit"]) not in hidden]
    data = stats.chart_data(logs, people, list(dict.fromkeys(names)))
    data["habits"] = stats.chart_data(habit_logs, people, list(dict.fromkeys(names)))["habits"]
    data["names"] = {p: i18n.player_label(p) for p in people}
    data["simple"] = simple_numbers(people, logs, stats.first_wins(race_logs(people, logs), people)[0])
    if me:
        mine = [l for f in database.partners(me) for l in database.get_logs([me, f["id"]])] or database.get_logs([me])
        leaving = {h["name"] for h in database.get_habits(me, include_removed=True) if h["private"]}
        data["summary"] = stats.my_two_weeks([dict(l, habit=STEADFAST) if l["habit"] in leaving else l for l in mine], me)
    return jsonify(data)


STEADFAST = "صمدت"     # every habit someone is leaving, theirs or yours, shows as this one row: never its name


def simple_numbers(people, logs, wins):
    """The Numbers page, as simple as it gets: the «ضد» score, the last 7 days, and how often each habit.
    A habit someone is leaving is never named: all of them are one row, «صمدت»."""
    private = {(p, h["name"]) for p in people for h in database.get_habits(p, include_removed=True) if h["private"]}
    emoji = habit_emoji(people)
    today = clock.today(people[0])
    days = [today - timedelta(days=i) for i in range(6, -1, -1)]
    rows = {}
    for log in logs:
        steadfast = (log["player"], log["habit"]) in private
        row = rows.setdefault(STEADFAST if steadfast else log["habit"], {
            "name": STEADFAST if steadfast else log["habit"], "steadfast": steadfast,
            "emoji": "🌱" if steadfast else emoji.get(log["habit"], "⭐️"), "counts": {p: 0 for p in people}})
        if log["player"] in row["counts"]:
            row["counts"][log["player"]] += 1
    return {
        "wins": {p: wins.get(p, 0) for p in people},
        "days": [d.isoformat() for d in days],
        "week": {p: [d in stats.active_days(p, logs) for d in days] for p in people},
        "habits": sorted(rows.values(), key=lambda r: -sum(r["counts"].values())),
    }


def all_jiran_stats(me):
    """You against all your جيران at once. Each جار's numbers come only from their logs with you,
    never from their other groups. Yours are every group together, a log «for all» counted once."""
    friends = [f["id"] for f in database.partners(me)]
    people, logs, seen, names = [me] + friends, [], set(), []
    for f in friends:
        for l in database.get_logs([me, f]):
            key = (l["player"], l["created_at"], l["habit"]) if l["player"] == me else ("id", l["id"])
            if key not in seen:
                seen.add(key)
                logs.append(l)
    hidden = {(p, h["name"]) for p in friends for h in database.get_habits(p) if h["private"]}
    logged = {(l["player"], l["habit"]) for l in logs}
    names = [h["name"] for p in people for h in database.get_habits(p)
             if (p, h["name"]) not in hidden and (p == me or (p, h["name"]) in logged)]
    habit_logs = [l for l in logs if (l["player"], l["habit"]) not in hidden]
    data = stats.chart_data(logs, people, list(dict.fromkeys(names)))
    data["habits"] = stats.chart_data(habit_logs, people, list(dict.fromkeys(names)))["habits"]
    data["names"] = {p: i18n.player_label(p) for p in people}
    # The score against everyone: each «ضد» race is its own pair's (since that pair's last reset).
    wins = {p: 0 for p in people}
    for f in friends:
        pair = [me, f]
        found, _ = stats.first_wins(race_logs(pair, database.get_logs(pair)), pair)
        wins[me] += found.get(me, 0)
        wins[f] += found.get(f, 0)
    data["simple"] = simple_numbers(people, logs, wins)
    return data


# ---------- The daily slacking check (Vercel calls this on a schedule) ----------

@app.route("/api/cron/remind")
def cron_remind():
    # Vercel sends "Authorization: Bearer <CRON_SECRET>". Anyone else gets turned away.
    expected = f"Bearer {config.CRON_SECRET}"
    if not config.CRON_SECRET or not hmac.compare_digest(request.headers.get("Authorization", ""), expected):
        abort(401)
    return jsonify(called_out=notify.check_for_slackers(ignore_hour=True))


# ---------- Helpers ----------

@app.errorhandler(413)
def too_big(error):
    flash(i18n.t("photo_too_big"), "error")
    return redirect(url_for("home"))


# ---------- Language ----------

@app.route("/language/<code>")
def set_language(code):
    """Switch this device between English and Arabic, then go back to the same page."""
    back = urlsplit(request.referrer or "")
    # Only go back to a page on this site, never to another website.
    target = back.path if back.netloc == request.host and back.path.startswith("/") and not back.path.startswith("//") else url_for("home")
    response = redirect(target)
    if code in i18n.LANGUAGES:
        if database.get_user(session.get("player")):
            database.set_meta(f"lang:{session['player']}", code)
        response.set_cookie(i18n.COOKIE, code, max_age=60 * 60 * 24 * 365, samesite="Lax", secure=ONLINE, httponly=True)
    return response


THEMES = ("light", "dark")      # فاتح, داكن; no cookie means follow the device


@app.route("/theme/<mode>")
def set_theme(mode):
    """فاتح, داكن or تلقائي (auto) for this device, then back to the same page."""
    back = urlsplit(request.referrer or "")
    target = back.path if back.netloc == request.host and back.path.startswith("/") and not back.path.startswith("//") else url_for("home")
    response = redirect(target)
    if mode in THEMES:
        response.set_cookie("theme", mode, max_age=60 * 60 * 24 * 365, samesite="Lax", secure=ONLINE, httponly=True)
    else:
        response.delete_cookie("theme")
    return response


@app.context_processor
def language_helpers():
    """Makes t(), the name helpers and the language available inside every template."""
    return {"t": i18n.t, "habit_label": i18n.habit_label, "player_label": i18n.player_label,
            "long_date": i18n.long_date, "lang": i18n.lang(), "js_strings": i18n.js_strings(),
            "theme": request.cookies.get("theme") if request.cookies.get("theme") in THEMES else None}


@app.template_filter("when")
def when(iso_text):
    """Turn '2026-12-03T14:05:00' into 'Today, 14:05' for the proof wall, on the viewer's own clock."""
    viewer = current_player()
    moment = clock.local(iso_text, viewer) if viewer else datetime.fromisoformat(iso_text)
    day, today = moment.date(), clock.today(viewer)
    if day == today:
        label = i18n.t("today")
    elif day == today - timedelta(days=1):
        label = i18n.t("yesterday")
    else:
        label = i18n.short_date(day)
    return f"{label}{'،' if i18n.lang() == 'ar' else ','} {moment:%H:%M}"


if __name__ == "__main__":
    # Local only. With debug on, Flask runs the app twice (one copy watches your files),
    # so only start the reminder loop in the real one.
    if os.environ.get("WERKZEUG_RUN_MAIN") == "true":
        notify.start_reminder_loop()
    app.run(debug=True, host="0.0.0.0", port=config.PORT)

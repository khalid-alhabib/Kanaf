"""
Kanaf — a two-player habit tracker.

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
from datetime import datetime, timezone
from datetime import timedelta
from urllib.parse import urlsplit

import webauthn
from flask import (Flask, Response, abort, flash, g, jsonify, redirect, render_template,
                   request, session, url_for)
from webauthn.helpers import base64url_to_bytes, bytes_to_base64url
from webauthn.helpers.structs import (AuthenticatorSelectionCriteria,
                                      ResidentKeyRequirement, UserVerificationRequirement)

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

def habit_emoji():
    return {h["name"]: h["emoji"] for h in database.get_habits(include_removed=True)}


def private_habits():
    """Every private category, removed ones too, so their old logs stay private."""
    return {h["name"] for h in database.get_habits(include_removed=True) if h["private"]}


def public_habits():
    return [{"name": h["name"], "emoji": h["emoji"], "private": h["private"]} for h in database.get_habits()]
PHOTO_TYPES = {"image/jpeg", "image/png", "image/webp", "image/gif"}

database.init_db()
database.merge_habit_spellings()


# ---------- Sign-in with passkeys ----------
#
# A passkey is a key pair your phone makes and keeps behind Face ID / a fingerprint.
# The server only stores the public half, so there's no password to leak or guess.
# Creating one needs the SETUP_CODE once; after that, signing in is one tap.
# Each passkey belongs to one player, so you can only press your own button.

SIGN_IN_ENABLED = bool(config.SETUP_CODE)
OPEN_ENDPOINTS = {"login", "logout", "static", "cron_remind",
                  "passkey_register_options", "passkey_register_verify",
                  "passkey_login_options", "passkey_login_verify", "set_language",
                  "app_token", "link_redeem", "app_link_redeem", "sources_page"}


def hash_secret(text):
    return hashlib.sha256(text.encode()).hexdigest()


@app.before_request
def require_sign_in():
    """Runs before every request. If sign-in is on, you must be signed in first.
    The website uses the sign-in cookie; the iPhone app sends "Authorization: Bearer <token>"."""
    header = request.headers.get("Authorization", "")
    if header.startswith("Bearer ") and request.endpoint != "cron_remind":
        player = database.player_for_token(hash_secret(header[7:].strip()))
        if player not in config.PLAYERS:
            return jsonify(error="signed_out"), 401
        g.api_player = player
        return
    if not SIGN_IN_ENABLED or request.endpoint in OPEN_ENDPOINTS:
        return
    if session.get("player") not in config.PLAYERS:
        if request.path.startswith("/api/"):
            return jsonify(error="signed_out"), 401
        return redirect(url_for("login", next=safe_next(request.full_path)))


@app.before_request
def remember_language():
    """Keep each person's language, so the notifications they get are in it. Writes only on a change."""
    player = getattr(g, "api_player", None) or session.get("player")
    code = i18n.chosen_lang()
    if player in config.PLAYERS and code and database.get_meta(f"lang:{player}") != code:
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
    # Only offer set-up to players who don't have their passkey yet. Once both do, it's gone.
    taken = database.players_with_passkeys()
    return render_template("login.html", players=[p for p in config.PLAYERS if p not in taken], guest=config.GUEST,
                           next_page=safe_next(request.args.get("next")) or "/")


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))


@app.route("/passkey/register/options", methods=["POST"])
def passkey_register_options():
    """Step 1 of creating a passkey: check the setup code, then send the browser a challenge."""
    data = request.get_json(silent=True) or {}
    player = data.get("player", "")
    typed = data.get("setup_code", "")
    if not SIGN_IN_ENABLED or player not in config.PLAYERS:
        return jsonify(error=i18n.t("pick_name")), 400
    if not hmac.compare_digest(typed.encode(), config.SETUP_CODE.encode()):  # safe string compare
        return jsonify(error=i18n.t("bad_code")), 403
    if player in database.players_with_passkeys():
        return jsonify(error=i18n.t("already_set_up", name=i18n.player_label(player))), 403
    guest_name = None
    if player == config.GUEST:
        # The guest names themselves: letters, spaces and . ' - only, up to 24.
        guest_name = clean_guest_name(data.get("guest_name"))
        if not guest_name:
            return jsonify(error=i18n.t("bad_guest_name")), 400

    rp_id, _ = relying_party()
    options = webauthn.generate_registration_options(
        rp_id=rp_id,
        rp_name="Kanaf",
        user_id=player.encode(),
        user_name=player,
        authenticator_selection=AuthenticatorSelectionCriteria(
            resident_key=ResidentKeyRequirement.REQUIRED,  # lets you sign in without typing a name
            user_verification=UserVerificationRequirement.PREFERRED,
        ),
    )
    session["register"] = {"player": player, "challenge": bytes_to_base64url(options.challenge),
                           "guest_name": guest_name}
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

    saved = database.add_passkey(bytes_to_base64url(verified.credential_id), pending["player"],
                                 verified.credential_public_key, verified.sign_count)
    if not saved:
        return jsonify(error=i18n.t("already_set_up", name=i18n.player_label(pending["player"]))), 403
    if pending.get("guest_name"):
        database.set_meta("guest_name", pending["guest_name"])
    sign_in_as(pending["player"])
    return jsonify(ok=True)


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
    if not challenge or not saved or saved["player"] not in config.PLAYERS:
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
    logs = database.get_logs()
    nudges = nudges_for(current_player()) if current_player() else []
    if nudges:
        database.mark_nudges_seen(current_player())  # shown once, then gone
    return render_template(
        "index.html",
        players=[stats.player_summary(p, logs) for p in config.PLAYERS],
        habits=public_habits(),
        habit_emoji=habit_emoji(),
        score=stats.week_score(logs),
        feed=logs[:12],
        private_habits=private_habits(),
        today=clock.today(),
        me=current_player(),
        nudges=nudges,
    )


def save_log(player, habit, note, photo_file):
    """Check and save one log, then notify. Shared by the website and the iPhone app.
    Returns (http_status, message_key, streak)."""
    note = (note or "").strip()
    # Never trust incoming data: check it's one of our players and habits.
    if player not in config.PLAYERS or habit not in {h["name"] for h in database.get_habits()}:
        return 400, None, 0
    if SIGN_IN_ENABLED and player != current_player():
        return 403, None, 0  # you can only log for yourself
    private = habit in private_habits()
    emoji = habit_emoji().get(habit, "")
    if not note and not private:
        return 400, "note_required", 0

    # A private log never keeps a photo, so there is nothing that could expose you.
    photo, mime = (None, None) if private else read_photo(photo_file)
    database.add_log(player, habit, note[:280], photo, mime)

    streak = stats.current_streak(player, database.get_logs())
    days = f"Streak: {streak} day{'s' if streak != 1 else ''}"
    if private:
        # The notification goes to both phones, so it never includes the note.
        notify.send(f"{i18n.display_name(player)} stayed clean today {emoji}",
                    f"{days}\n\n{poetry.as_text(poetry.pick('clean'))}", ["shield"])
    else:
        notify.send(f"{i18n.display_name(player)} did {habit} {emoji}",
                    f"“{note}”\n{days}\n\n{poetry.as_text(poetry.pick('pride'))}", ["white_check_mark"])
    return 200, "logged", streak


@app.route("/log", methods=["POST"])
def log():
    form = request.form
    status, key, streak = save_log(form.get("player", ""), form.get("habit", ""), form.get("note", ""),
                                   request.files.get("photo"))
    if status in (400, 403) and key is None:
        abort(status)
    if key == "note_required":
        flash(i18n.t("note_required"), "error")
    else:
        flash(i18n.t("logged", habit=i18n.habit_label(form["habit"]),
                     player=i18n.player_label(form["player"]), n=streak), "ok")
    return redirect(url_for("home"))  # redirect so refreshing doesn't log twice


@app.route("/delete/<int:log_id>", methods=["POST"])
def delete(log_id):
    """Delete a log made by mistake. You can only delete your own."""
    if database.delete_log(log_id, current_player()):
        flash(i18n.t("deleted"), "ok")
    else:
        flash(i18n.t("only_own_delete"), "error")
    return redirect(url_for("home"))


@app.route("/photo/<int:log_id>")
def photo(log_id):
    found = database.get_photo(log_id)
    if not found:
        abort(404)
    data, mime = found
    # Photos never change, so the browser can cache them for a long time.
    return Response(data, mimetype=mime, headers={"Cache-Control": "private, max-age=31536000"})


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


def redeem_link_code(typed):
    """Returns the player the code belongs to, or None. Too many wrong codes locks redeeming for a while."""
    failures = [t for t in json.loads(database.get_meta("link_failures") or "[]") if t > now_text(-timedelta(minutes=15))]
    if len(failures) >= LINK_MAX_FAILURES:
        return None
    code = "".join(ch for ch in (typed or "").upper() if ch in LINK_ALPHABET)
    saved = database.take_app_code(hash_secret(code)) if len(code) == 10 else None
    if saved and saved["challenge"] == "link" and saved["expires_at"] >= now_text() and saved["player"] in config.PLAYERS:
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
    me = current_player()
    logs = database.get_logs()
    feed = []
    hidden = private_habits()
    for item in logs[:30]:
        private = item["habit"] in hidden
        mine = item["player"] == me
        feed.append({
            "id": item["id"], "player": item["player"], "habit": item["habit"],
            "created_at": item["created_at"], "private": private, "mine": mine,
            # A private note is only ever sent to its owner.
            "note": item["note"] if (mine or not private) else None,
            "has_photo": bool(item["has_photo"]) and not private,
        })
    return jsonify(
        me=me,
        players=[stats.player_summary(p, logs) for p in config.PLAYERS],
        score=stats.week_score(logs),
        habits=public_habits(),
        feed=feed,
        nudges=nudges_for(me),
        review=stats.two_week_review(logs),
        names={p: i18n.display_name(p) for p in config.PLAYERS},
    )


@app.route("/api/app/log", methods=["POST"])
def app_log():
    status, key, streak = save_log(current_player(), request.form.get("habit", ""),
                                   request.form.get("note", ""), request.files.get("photo"))
    if status != 200:
        return jsonify(error=key or "not_allowed"), status
    return jsonify(ok=True, streak=streak)


@app.route("/api/app/delete/<int:log_id>", methods=["POST"])
def app_delete(log_id):
    if not database.delete_log(log_id, current_player()):
        return jsonify(error="not_yours"), 403
    return jsonify(ok=True)


# ---------- Nudges: poke your friend, with a verse ----------

NUDGE_GAP = timedelta(minutes=30)


def other_player(player):
    return next((p for p in config.PLAYERS if p != player), None)


def send_nudge(sender, message=None):
    """Returns "sent", "wait" (nudged less than 30 minutes ago) or "no".
    message: your own words; without them, a random line of poetry goes instead."""
    message = " ".join((message or "").split())[:200] or None
    target = other_player(sender)
    if not sender or not target:
        return "no"
    last = database.last_nudge_time(sender)
    if last and datetime.fromisoformat(last) > clock.now() - NUDGE_GAP:
        return "wait"
    index = poetry.VERSES.index(poetry.pick("effort"))
    database.add_nudge(sender, target, index, message)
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
                      "verse": {k: verse[k] for k in ("first", "second", "poet")}})
    return found


@app.route("/sources")
def sources_page():
    """Where everything comes from: public-domain texts, credited ideas, licensed fonts and code."""
    import sources
    return render_template("sources.html", sources=sources.SOURCES)


@app.route("/nudge", methods=["POST"])
def nudge():
    me = current_player()
    result = send_nudge(me, request.form.get("message"))
    if result == "sent":
        flash(i18n.t("nudged", name=i18n.player_label(other_player(me))), "ok")
    elif result == "wait":
        flash(i18n.t("nudge_wait"), "error")
    return redirect(url_for("home"))


def clean_guest_name(raw):
    """A friend's name: letters, spaces and . ' - only, up to 24. None if it isn't one."""
    name = " ".join((raw or "").split())
    return name if re.fullmatch(r"[^\W\d_][\w .'-]{0,23}", name, re.UNICODE) else None


def rename_guest(raw):
    """Either of you can change the friend's name, once they've joined. Returns (ok, message)."""
    if not database.get_meta("guest_name"):
        return False, i18n.t("rename_wait")
    name = clean_guest_name(raw)
    if not name:
        return False, i18n.t("bad_guest_name")
    database.set_meta("guest_name", name)
    return True, i18n.t("renamed", name=name)


@app.route("/api/app/guest-name", methods=["POST"])
def app_guest_name():
    ok, message = rename_guest((request.get_json(silent=True) or {}).get("name"))
    return (jsonify(ok=True, message=message), 200) if ok else (jsonify(error=message), 400)


@app.route("/settings")
def settings_page():
    """Kept off the home page: your friend's name."""
    name = database.get_meta("guest_name")
    return render_template("settings.html", friend_joined=bool(name), friend_name=name or "")


@app.route("/guest-name", methods=["POST"])
def guest_name():
    ok, message = rename_guest(request.form.get("name"))
    flash(message, "ok" if ok else "error")
    return redirect(url_for("settings_page"))


@app.route("/api/app/nudge", methods=["POST"])
def app_nudge():
    result = send_nudge(current_player(), (request.get_json(silent=True) or {}).get("message"))
    if result != "sent":
        return jsonify(error=result), 429 if result == "wait" else 400
    return jsonify(ok=True)


@app.route("/api/app/nudges/seen", methods=["POST"])
def app_nudges_seen():
    database.mark_nudges_seen(current_player())
    return jsonify(ok=True)


# ---------- Habit categories: add and remove ----------

MAX_HABITS = 12


def change_habits(action, name, emoji="", private=False):
    """Returns "ok", or the reason it was refused."""
    name = " ".join((name or "").split())[:30]
    emoji = (emoji or "").strip()[:8] or "⭐️"
    if not name:
        return "habit_name"
    if action == "add":
        name = habit_names.canonical(name)      # حفظ قرآن، تلاوة، Quran ... are one habit
        if habit_names.leaves_faith(name, leaving=private):
            return "habit_sacred"               # Islam and its practices are never a habit to leave
        if len(database.get_habits()) >= MAX_HABITS and name not in {h["name"] for h in database.get_habits()}:
            return "habit_limit"
        database.add_habit(name, emoji, private)
    else:
        if len(database.get_habits()) <= 1:
            return "habit_last"
        database.remove_habit(name)
    return "ok"


@app.route("/habits/<action>", methods=["POST"])
def habits_page(action):
    if action not in ("add", "remove"):
        return redirect(url_for("home"))
    result = change_habits(action, request.form.get("name"), request.form.get("emoji"),
                           request.form.get("private") == "1")
    if result != "ok":
        flash(i18n.t(result), "error")
    return redirect(url_for("home"))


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
        if session.get("player") in config.PLAYERS:
            database.set_meta(f"lang:{session['player']}", code)
        response.set_cookie(i18n.COOKIE, code, max_age=60 * 60 * 24 * 365, samesite="Lax", secure=ONLINE, httponly=True)
    return response


@app.context_processor
def language_helpers():
    """Makes t(), the name helpers and the language available inside every template."""
    return {"t": i18n.t, "habit_label": i18n.habit_label, "player_label": i18n.player_label,
            "long_date": i18n.long_date, "lang": i18n.lang(), "js_strings": i18n.js_strings()}


@app.template_filter("when")
def when(iso_text):
    """Turn '2026-12-03T14:05:00' into 'Today, 14:05' for the proof wall."""
    from datetime import datetime
    moment = datetime.fromisoformat(iso_text)
    day, today = moment.date(), clock.today()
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

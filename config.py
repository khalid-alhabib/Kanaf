"""
Settings for Kanaf.

Anything secret is read from environment variables, so it never ends up on GitHub.
On Vercel you set those in Project → Settings → Environment Variables.
Locally, the defaults below are used.
"""
import os

# The two players, by internal id. The first is you (mint). The second is your guest (peach):
# whoever sets up the second passkey types their own name, which is shown everywhere instead of this id.
PLAYERS = ["Khalid", "Bader"]
GUEST = PLAYERS[1]

# The habits you can log. Add, remove or rename freely.
HABITS = [
    {"name": "Gym", "emoji": "🏋️"},
    {"name": "Reading", "emoji": "📖"},
    {"name": "Coding", "emoji": "💻"},
    {"name": "Run", "emoji": "🏃"},
    # Private: log a day you avoided your own bad habit. You never name the habit,
    # your note is only shown to you, and the other person only sees "stayed clean".
    {"name": "Stayed clean", "emoji": "🛡️", "private": True},
]
HABIT_NAMES = [h["name"] for h in HABITS]
PRIVATE_HABITS = {h["name"] for h in HABITS if h.get("private")}

# The reference clock: every log is saved on Saudi time. Each person's day still ends at their own
# midnight, wherever their phone is (clock.py); this is only the fallback until a phone reports its zone.
# (Until December 2026 this was America/New_York; database.py moved the saved times over once.)
TIMEZONE = "Asia/Riyadh"

# --- Secrets & settings from environment variables ---

# Signs the login cookie. Set a long random string on Vercel.
SECRET_KEY = os.environ.get("SECRET_KEY", "dev-only-not-secret")

# Sign-in is with passkeys (Face ID / Touch ID / fingerprint): one per person, per device.
# To create a passkey on a new device you type this setup code once, so strangers can't add their own.
# Empty = no sign-in at all (fine on your own laptop).
# (APP_PASSCODE is still read so older setups keep working.)
SETUP_CODE = os.environ.get("SETUP_CODE") or os.environ.get("APP_PASSCODE", "")

# Phone notifications with the free ntfy app. Empty = notifications off.
NTFY_TOPIC = os.environ.get("NTFY_TOPIC", "")
NTFY_SERVER = "https://ntfy.sh"

# Apple push notifications, for the «ضد» race in the Dynamic Island (apns.py). The key is the .p8 file's text
# from developer.apple.com → Keys: a secret, set only in Vercel's environment variables. Empty = ntfy instead.
APNS_KEY = os.environ.get("APNS_KEY", "")
APNS_KEY_ID = os.environ.get("APNS_KEY_ID", "")
APNS_TEAM_ID = os.environ.get("APNS_TEAM_ID", "SN9N53QMXV")      # the Apple developer team (not a secret)
BUNDLE_ID = "io.github.khalid-alhabib.kanaf"

# Vercel sends this with its scheduled call, so strangers can't trigger reminders.
CRON_SECRET = os.environ.get("CRON_SECRET", "")

# Postgres on Vercel (set automatically when you connect a Neon database).
# Empty = use a local SQLite file instead.
DATABASE_URL = os.environ.get("DATABASE_URL") or os.environ.get("POSTGRES_URL") or ""

# --- Local development only ---
REMINDER_HOUR = 21   # the local reminder loop calls out slackers from this hour on
PORT = 5001          # not 5000: macOS AirPlay uses that one
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
SQLITE_PATH = os.path.join(BASE_DIR, "habits.db")

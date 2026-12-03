# Kanaf

A two-player habit tracker. Each of you hits your own big button, writes a line of proof (with an optional photo), and the app tracks streaks, draws charts and pings both phones.

- **Online:** runs on **Vercel** (free Hobby plan) with a free **Neon** Postgres database.
- **On your laptop:** runs with a local SQLite file, so you can code without any setup.

---

## 1. Run it on your Mac first

```bash
cd kanaf
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
python app.py
```

Open **http://127.0.0.1:5001**. Locally there's no passcode and data goes into `habits.db`.
In `config.py`, change `"Friend"` to your friend's name.

---

## 2. Put it on GitHub

Create a **private** repo at https://github.com/new called `kanaf`, then in this folder:

```bash
git init
git add .
git commit -m "Kanaf"
git branch -M main
git remote add origin https://github.com/YOUR-USERNAME/kanaf.git
git push -u origin main
```

(`.gitignore` keeps `venv/` and `habits.db` out of GitHub.)

---

## 3. Deploy on Vercel

1. Go to https://vercel.com, **sign up with GitHub**, then **Add New → Project** and import `kanaf`. Click **Deploy**.
   The first deploy will show an error page saying "No database connected". That's expected; the next steps fix it.
2. **Add the database:** in your project open the **Storage** tab → **Create Database** → **Neon** → Free plan → create it and **connect it to the project**. This adds `DATABASE_URL` for you.
3. **Add your settings:** **Settings → Environment Variables**, add these four:

   | Name | Value |
   |---|---|
   | `SECRET_KEY` | a long random string (see below) |
   | `SETUP_CODE` | a code you type once per device to create your passkey |
   | `CRON_SECRET` | another long random string |
   | `NTFY_TOPIC` | your notification topic, e.g. `kanaf-khalid-8f3k2q` |

   Make random strings with: `python3 -c "import secrets; print(secrets.token_hex(32))"`
4. **Redeploy:** **Deployments** tab → the latest one → **⋯ → Redeploy**. New settings only apply to new deployments.
5. Open your `https://kanaf-xxxx.vercel.app` link on your phone, tap **First time on this device?**, pick your name, type the setup code and create a passkey (Face ID / Touch ID / fingerprint). Your friend does the same on their phone. After that, signing in is one tap, and each of you can only log on your own side.

### Put it on your home screens
Open the link on each phone → **Share → Add to Home Screen** (iPhone) or **⋮ → Add to Home screen** (Android). It opens full-screen with its own icon, like an app.

### Phone notifications
Install the free **ntfy** app on both phones, tap **+**, and subscribe to the exact `NTFY_TOPIC` you set. Every log pings both of you.

The **slacking check** runs once a day through `vercel.json`. It's scheduled for 02:00 UTC, which is between 9 and 10 pm New York time in winter and 10 to 11 pm in summer, since on the free plan Vercel runs it sometime within that hour. Anyone who hasn't logged that day gets called out.

### Updating the app
Edit the code, then:
```bash
git add .
git commit -m "what I changed"
git push
```
Vercel redeploys automatically in about a minute.

---

## How the code is laid out

| File | What it does |
|---|---|
| `config.py` | Names, habits, timezone, and which settings come from environment variables. **Start here.** |
| `app.py` | Flask routes: page, login, logging, photos, chart data, the scheduled reminder |
| `database.py` | Talks to Postgres online or SQLite locally; the rest of the app doesn't care which |
| `stats.py` | Streaks, weekly score, numbers for the charts (plain Python) |
| `notify.py` | Sends ntfy notifications and the slacking check |
| `clock.py` | "Now" and "today" in *your* timezone (servers run on UTC) |
| `templates/` | The HTML pages (Jinja `{{ }}` / `{% %}`) |
| `public/static/` | CSS, JavaScript, fonts, icons. Vercel serves these from `public/`. |
| `vercel.json` | The daily reminder schedule |

How one button press flows through the app: the browser shrinks the photo (`app.js`) and POSTs the form to `/log`. Then `app.py` checks the input, `database.add_log()` saves it, `notify.send()` pings the phones, and a redirect reloads the page with the new numbers.

## Ideas to code next (easiest first)

1. Add a new habit in `config.py`. That's all it takes.
2. Add a **Delete** button on proofs (a `/delete/<id>` route and a `DELETE FROM logs` query).
3. Add a **"new record!"** message when someone beats their best streak.
5. Add a **weekly bar chart** of logs per week.
6. Add **dark mode** with `@media (prefers-color-scheme: dark)` in `style.css`.

## Troubleshooting

- **The page says "No database connected"** → step 3.2, then redeploy.
- **The setup code doesn't work** → check `SETUP_CODE` in Vercel, then redeploy.
- **Passkeys only work on the main `.vercel.app` address**, not on preview links, because a passkey is tied to one domain.
- **You want to see errors** → in Vercel, open your project, then **Logs**.
- **You upgraded from the first local version** → delete the old `habits.db` (the tables changed).

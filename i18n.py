"""
English / Arabic text for the interface.

Each device picks its own language (saved in a cookie), so one of you can use
English while the other uses Arabic. Only what's *shown* is translated: the data
saved in the database always uses the English names from config.py.

To add or change a phrase, edit both dictionaries below.
"""
from flask import request

LANGUAGES = ("en", "ar")
COOKIE = "lang"

STRINGS = {
    "en": {
        "wordmark": "Kanaf",
        "habit_name": "Give the category a name.",
        "settings": "Settings",
        "signup_wait": "Too many new accounts right now. Try again in a little while.",
        "invite_have_partner": "You already have 3 جيران, the most for now.",
        "invite_bad": "That invite didn't work. Ask for a new one.",
        "invite_taken": "They already have 3 جيران.",
        "invite_joined": "You're each other's جار now.",
        "partner_left": "You've parted ways. Your logs stay yours.",
        "invite_already": "You're already each other's جار.",
        "invite_title": "Invite your جار",
        "invite_make": "Make an invite",
        "invite_share": "Send this code or link. It works once, for 7 days.",
        "invite_enter": "Have an invite code?",
        "invite_join": "Join",
        "partner_leave": "Part ways",
        "partner_leave_confirm": "You'll stop seeing each other's logs. Your own logs stay.",
        "delete_account": "Delete my account",
        "delete_account_confirm": "This deletes your account and everything in it, for good: logs, photos, categories.",
        "privacy": "Privacy",
        "terms": "Terms of use",
        "theme": "Appearance",
        "theme_auto": "Automatic",
        "theme_light": "Light",
        "theme_dark": "Dark",
        "your_name": "Your name",
        "create_account": "Create account with a passkey",
        "no_partner_yet": "Invite someone to be your جار, from Settings.",
        "nickname_hint": "Only you see this name.",
        "groups": "Your جيران",
        "photos_in_app": "Notes and photos are written in the iPhone app, end to end encrypted.",
        "photo_sealed": "🔒 Note and photo: open in the app",
        "friend_name": "Your friend's name",
        "rename": "Change name",
        "renamed": "Saved: {name}",
        "rename_wait": "Your friend hasn't joined yet.",
        "habit_sacred": "Islam and its practices, the Quran and hadith, are to keep, never to leave.",
        "habit_limit": "That's the most categories Kanaf keeps (12).",
        "habits_manage": "Add or remove habits",
        "habit_new": "New habit",
        "habit_emoji": "Emoji",
        "habit_private": "Private: a habit I'm leaving (only I see its name)",
        "habit_add": "Add habit",
        "habit_remove": "Remove",
        "habit_added": "Added: {name}",
        "habit_removed": "Removed: {name}. Its old logs stay.",
        "note_dropped": "Logged. The note couldn't be sealed, so it wasn't saved.",
        "habit_last": "Keep at least one category.",
        "guest_name": "Your name",
        "bad_guest_name": "Type your name (up to 24 letters).",
        "link_device": "Link",
        "link_title": "Code",
        "link_hint": "Works once, for 5 minutes.",
        "link_have_code": "Have a code?",
        "link_enter": "Sign in",
        "link_bad": "Code didn't work.",
        "slack_title": "{name} hasn't logged today",
        "slack_body": "{name} hasn't logged anything today.",
        "slack_streak": " The {n}-day streak ends at midnight.",
        "nudged_push": "{sender} nudged {target} 👋",
        "race_reset_push": "{name} reset the vs counter: it's 0 – 0 again",
        "live_scored": "{name} scored ✨",
        "live_first": "{name} logged first 🥇",
        "live_nudged": "{name} nudged you 👋",
        "nudge": "Nudge {name} 👋",
        "nudge_hadith": "Nudge with a hadith",
        "nudged": "{name} has been nudged.",
        "nudge_wait": "You nudged a moment ago. Give it half an hour.",
        "nudge_message": "Your words, or leave empty for a line of poetry",
        "nudge_from": "{name} nudged you 👋",
        "switch_to": "عربي",
        "sources": "Sources",
        "back": "Back",
        "missed_one": "Missed a day? That's fine. Just don't let it become two.",
        "missed_one_credit": "An idea from Atomic Habits by James Clear",
        "sign_out": "Sign out",
        "score_caption": "days logged first",
        "versus": "VS",
        "freezes": "❄️ {n}",
        "just_frozen": "❄️ A freeze saved your streak",
        "day_streak": "day streak",
        "streak_together": "day streak, together",
        "waiting": "Today counts once {name} logs",
        "best": "Best: {n} days",
        "total": "Total: {n} logs",
        "done_today": "✓ Done today",
        "not_logged": "Not logged today",
        "not_yours": "Only {name} can log here.",
        "what_did": "What did you do?",
        "proof": "Proof",
        "proof_placeholder": "e.g. 45 min upper body, new bench PR",
        "private_placeholder": "Optional, only you will see it",
        "private_hint": "🔒 Private. {other} sees only that you stayed clean, never what from or your note.",
        "add_photo": "📷 Add a photo (optional)",
        "log_it": "Log it",
        "uploading": "Uploading…",
        "whos_ahead": "Who's ahead",
        "race_sub": "Running total of logs over the last 30 days",
        "weeks_title": "Last 12 weeks",
        "weeks_sub": "Each square is a day. Darker means more logs.",
        "habits_title": "Habits",
        "habits_sub": "Times logged, all time",
        "proof_wall": "Proof wall",
        "did": "did",
        "stayed_clean": "stayed clean",
        "only_you_note": "🔒 Only you can see this note",
        "delete": "Delete",
        "delete_confirm": "Delete this log? This can't be undone.",
        "empty": "No proof yet. Whoever logs first takes the lead.",
        "photo_alt": "Photo proof from {name}",
        "today": "Today",
        "yesterday": "Yesterday",
        "less": "Less",
        "more": "More",
        "logs_count": "{n} logs",
        "log_count_one": "1 log",
        # Messages after an action
        "note_required": "Write a short note as proof, then log it again.",
        "logged": "Logged {habit}. {player} is on a {n}-day streak.",
        "photo_too_big": "That photo is too big. Try a smaller one or a screenshot of it.",
        "deleted": "Deleted.",
        "only_own_delete": "You can only delete your own logs.",
        # Sign-in page
        "signin_sub": "Sign in with the passkey on this device: Face ID, Touch ID or your fingerprint.",
        "signin_button": "Sign in",
        "setup_summary": "New here?",
        "who_are_you": "Who are you?",
        "setup_code": "Setup code",
        "create_passkey": "Create passkey",
        "signin_cancelled": "Sign-in was cancelled. Tap the button to try again.",
        "setup_cancelled": "Passkey setup was cancelled. Try again.",
        "device_has_passkey": "This device already has a Kanaf passkey. Delete it in your phone's Passwords settings, then try again.",
        "something_wrong": "Something went wrong.",
        "pick_name": "Pick your name first.",
        "bad_code": "That setup code isn't right.",
        "already_set_up": "{name} is already set up. Each player gets one passkey, for good.",
        "start_again": "Start again.",
        "couldnt_save": "That passkey couldn't be saved. Try again.",
        "unknown_passkey": "This device's passkey isn't known here.",
        "signin_failed": "Sign-in didn't work. Try again.",
    },
    "ar": {
        "wordmark": "كنف",
        "habit_name": "اكتب اسمًا للفئة.",
        "settings": "الإعدادات",
        "signup_wait": "حسابات جديدة كثيرة الآن. حاول بعد قليل.",
        "invite_have_partner": "لديك 3 جيران، وهو الحد الآن.",
        "invite_bad": "لم تنجح الدعوة. اطلب دعوة جديدة.",
        "invite_taken": "لديه 3 جيران بالفعل.",
        "invite_joined": "صرتما جارين.",
        "partner_left": "افترقتما. سجلاتك باقية لك.",
        "invite_already": "أنتما جاران بالفعل.",
        "invite_title": "ادعُ جارك",
        "invite_make": "أنشئ دعوة",
        "invite_share": "أرسل هذا الرمز أو الرابط. يصلح مرة واحدة، لمدة 7 أيام.",
        "invite_enter": "لديك رمز دعوة؟",
        "invite_join": "انضمّ",
        "partner_leave": "إنهاء الجيرة",
        "partner_leave_confirm": "لن يرى أحدكما سجلات الآخر. سجلاتك باقية.",
        "delete_account": "احذف حسابي",
        "delete_account_confirm": "سيُحذف حسابك وكل ما فيه نهائيًا: السجلات والصور والفئات.",
        "privacy": "الخصوصية",
        "terms": "شروط الاستخدام",
        "theme": "المظهر",
        "theme_auto": "تلقائي",
        "theme_light": "فاتح",
        "theme_dark": "داكن",
        "your_name": "اسمك",
        "create_account": "أنشئ حسابًا بمفتاح مرور",
        "no_partner_yet": "ادعُ شخصًا ليكون جارك، من الإعدادات.",
        "nickname_hint": "هذا الاسم لا يراه غيرك.",
        "groups": "جيرانك",
        "photos_in_app": "الملاحظات والصور تُكتب في تطبيق الآيفون، مشفّرة من طرف إلى طرف.",
        "photo_sealed": "🔒 الملاحظة والصورة: افتحهما في التطبيق",
        "friend_name": "اسم صديقك",
        "rename": "تغيير الاسم",
        "renamed": "تم الحفظ: {name}",
        "rename_wait": "لم ينضمّ صديقك بعد.",
        "habit_sacred": "الإسلام وشعائره والقرآن والحديث تُبنى، ولا تُترك.",
        "habit_limit": "هذا أقصى عدد للفئات في كنف (12).",
        "habits_manage": "أضف عادة أو احذفها",
        "habit_new": "عادة جديدة",
        "habit_emoji": "رمز",
        "habit_private": "خاصة: عادة أتركها (اسمها لا يراه غيري)",
        "habit_add": "أضف العادة",
        "habit_remove": "احذف",
        "habit_added": "أُضيفت: {name}",
        "habit_removed": "حُذفت: {name}. تبقى سجلاتها القديمة.",
        "note_dropped": "سُجّلت. تعذّر تشفير الملاحظة، فلم تُحفظ.",
        "habit_last": "أبقِ فئة واحدة على الأقل.",
        "guest_name": "اسمك",
        "bad_guest_name": "اكتب اسمك (حتى 24 حرفًا).",
        "link_device": "ربط",
        "link_title": "الرمز",
        "link_hint": "مرة واحدة، خلال 5 دقائق.",
        "link_have_code": "معك رمز؟",
        "link_enter": "دخول",
        "link_bad": "لم ينجح الرمز.",
        "slack_title": "{name} لم يدوّن اليوم",
        "slack_body": "{name} لم يدوّن شيئًا اليوم.",
        "slack_streak": " وتنقطع سلسلته ({n}) عند منتصف الليل.",
        "nudged_push": "{sender} نبّه {target} 👋",
        "race_reset_push": "{name} صفّر عداد «ضد»: صفر لصفر من جديد",
        "live_scored": "{name} سجّل ✨",
        "live_first": "{name} سجّل أولًا 🥇",
        "live_nudged": "{name} نبّهك 👋",
        "nudge": "نبّه {name} 👋",
        "nudge_hadith": "نبّه بحديث",
        "nudged": "تم تنبيه {name}.",
        "nudge_wait": "نبّهت قبل قليل. انتظر نصف ساعة.",
        "nudge_message": "كلماتك، أو اتركها لبيت شعر",
        "nudge_from": "{name} ينبّهك 👋",
        "switch_to": "English",
        "sources": "المصادر",
        "back": "رجوع",
        "missed_one": "فاتك يوم؟ لا بأس، المهم ألّا يصير يومين.",
        "missed_one_credit": "فكرة من كتاب «العادات الذرية» لجيمس كلير",
        "sign_out": "خروج",
        "score_caption": "أيام السبق",
        "versus": "ضد",
        "freezes": "❄️ {n}",
        "just_frozen": "❄️ حفظ التجميد سلسلتك",
        "day_streak": "أيام متتالية",
        "streak_together": "يومًا متتاليًا معًا",
        "waiting": "يُحسب اليوم حين يسجّل {name}",
        "best": "الأفضل: {n} يوم",
        "total": "المجموع: {n} تسجيل",
        "done_today": "✓ أنجز اليوم",
        "not_logged": "لم يدوّن اليوم",
        "not_yours": "فقط {name} يستطيع التسجيل هنا.",
        "what_did": "ماذا أنجزت؟",
        "proof": "الإثبات",
        "proof_placeholder": "مثال: 45 دقيقة تمارين، رقم جديد في البنش",
        "private_placeholder": "اختياري، لن يراه أحد غيرك",
        "private_hint": "🔒 خاص. {other} يرى فقط أنك صمدت، ولا يعرف ممّ صمدت، ولا يرى ملاحظتك.",
        "add_photo": "📷 أضف صورة (اختياري)",
        "log_it": "دوّن",
        "uploading": "جارٍ الرفع…",
        "whos_ahead": "من المتقدّم",
        "race_sub": "مجموع التسجيلات خلال آخر 30 يومًا",
        "weeks_title": "آخر 12 أسبوعًا",
        "weeks_sub": "كل مربع يوم. الأغمق يعني تسجيلات أكثر.",
        "habits_title": "العادات",
        "habits_sub": "عدد مرات التسجيل منذ البداية",
        "proof_wall": "جدار الإثبات",
        "did": "أنجز",
        "stayed_clean": "صمد اليوم",
        "only_you_note": "🔒 أنت فقط ترى هذه الملاحظة",
        "delete": "حذف",
        "delete_confirm": "حذف هذا التسجيل؟ لا يمكن التراجع عن ذلك.",
        "empty": "لا يوجد إثبات بعد. من يدوّن أولًا يتقدّم.",
        "photo_alt": "صورة إثبات من {name}",
        "today": "اليوم",
        "yesterday": "أمس",
        "less": "أقل",
        "more": "أكثر",
        "logs_count": "{n} تسجيل",
        "log_count_one": "تسجيل واحد",
        "note_required": "اكتب ملاحظة قصيرة كإثبات، ثم دوّن مرة أخرى.",
        "logged": "تم تسجيل {habit}. {player} على سلسلة {n} يوم.",
        "photo_too_big": "الصورة كبيرة جدًا. جرّب صورة أصغر أو لقطة شاشة لها.",
        "deleted": "تم الحذف.",
        "only_own_delete": "يمكنك حذف تسجيلاتك فقط.",
        "signin_sub": "ادخل بمفتاح المرور على هذا الجهاز: بصمة الوجه أو بصمة الإصبع.",
        "signin_button": "دخول",
        "setup_summary": "جديد؟",
        "who_are_you": "من أنت؟",
        "setup_code": "رمز الإعداد",
        "create_passkey": "إنشاء",
        "signin_cancelled": "تم إلغاء الدخول. اضغط الزر للمحاولة مرة أخرى.",
        "setup_cancelled": "تم إلغاء إنشاء مفتاح المرور. حاول مرة أخرى.",
        "device_has_passkey": "يوجد مفتاح مرور لكنف على هذا الجهاز. احذفه من إعدادات كلمات السر في جوالك ثم حاول مرة أخرى.",
        "something_wrong": "حدث خطأ ما.",
        "pick_name": "اختر اسمك أولًا.",
        "bad_code": "رمز الإعداد غير صحيح.",
        "already_set_up": "تم إعداد {name} مسبقًا. لكل شخص مفتاح مرور واحد بشكل دائم.",
        "start_again": "ابدأ من جديد.",
        "couldnt_save": "تعذّر حفظ مفتاح المرور. حاول مرة أخرى.",
        "unknown_passkey": "مفتاح المرور على هذا الجهاز غير معروف هنا.",
        "signin_failed": "لم ينجح الدخول. حاول مرة أخرى.",
    },
}

# Names shown in Arabic. The English names stay the "real" ones in the database.
HABITS_AR = {"Gym": "النادي", "Reading": "القراءة", "Coding": "البرمجة", "Run": "الجري", "Stayed clean": "صمود", "Quran": "القرآن", "Hadith": "الحديث"}
PLAYERS_AR = {"Khalid": "خالد"}

WEEKDAYS_AR = ["الإثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت", "الأحد"]
MONTHS_AR = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
             "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]


HEADER = "X-Kanaf-Lang"   # the iPhone app says which language it is showing


def chosen_lang():
    """The language this request asked for, or None if it didn't say."""
    from flask import has_request_context
    if not has_request_context():
        return None
    chosen = request.headers.get(HEADER) or request.cookies.get(COOKIE)
    return chosen if chosen in LANGUAGES else None


def lang():
    """This device's language: from the app's header or the site's cookie. Arabic by default: Kanaf is for Saudis."""
    return chosen_lang() or "ar"


def player_lang(player):
    """The language a person last used, so their notifications come in it."""
    import database
    saved = database.get_meta(f"lang:{player}")
    return saved if saved in LANGUAGES else "ar"


def t_in(code, key, **values):
    """Like t(), but in a given language (for notifications, which have no device to ask)."""
    return STRINGS[code][key].format(**values)


def t(key, **values):
    """The phrase for `key` in this device's language, with {placeholders} filled in."""
    return STRINGS[lang()][key].format(**values)


def habit_label(name):
    return HABITS_AR.get(name, name) if lang() == "ar" else name


def display_name(user_id, code=None):
    """The name a person chose for themselves (or their جار gave them).
    code: a language to use instead of this request's (notifications run outside a request)."""
    import database
    from flask import has_request_context
    arabic = (code or (lang() if has_request_context() else "ar")) == "ar"
    from flask import g
    viewer = g.get("viewer") if has_request_context() else None
    user = database.get_user(user_id)
    # What you call them (only you see it), else the name they chose.
    name = (viewer and viewer != user_id and database.nickname(viewer, user_id)) or (user["name"] if user else (user_id or ""))
    return PLAYERS_AR.get(name, name) if (arabic and code) else name


def player_label(name):
    shown = display_name(name)
    return PLAYERS_AR.get(shown, shown) if lang() == "ar" else shown


def long_date(day):
    """'Thursday, December 3' or 'الخميس، ٣ ديسمبر'."""
    if lang() == "ar":
        return f"{WEEKDAYS_AR[day.weekday()]}، {day.day} {MONTHS_AR[day.month - 1]}"
    return f"{day:%A, %B} {day.day}"


def short_date(day):
    """'Thu Dec 3' or 'الخميس ٣ ديسمبر'."""
    if lang() == "ar":
        return f"{WEEKDAYS_AR[day.weekday()]} {day.day} {MONTHS_AR[day.month - 1]}"
    return f"{day:%a %b} {day.day}"


def js_strings():
    """The phrases the page's JavaScript needs, plus Arabic names for the charts."""
    keys = ["uploading", "add_photo", "proof_placeholder", "private_placeholder", "delete_confirm",
            "less", "more", "logs_count", "log_count_one", "signin_cancelled", "setup_cancelled",
            "device_has_passkey", "something_wrong"]
    ar = lang() == "ar"
    return {
        "lang": lang(),
        "locale": "ar-u-nu-latn" if ar else "en",  # Arabic month names, Western digits
        "text": {k: STRINGS[lang()][k] for k in keys},
        "habits": HABITS_AR if ar else {},
        "players": {},          # filled in per page by the server, for the two people on it
    }

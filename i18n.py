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
        "habit_limit": "That's the most categories Kanaf keeps (12).",
        "habit_last": "Keep at least one category.",
        "guest_name": "Your name",
        "bad_guest_name": "Type your name (up to 24 letters).",
        "link_device": "Link a device",
        "link_title": "Your code",
        "link_hint": "Type it on your other device within 5 minutes. It works once.",
        "link_have_code": "Have a code from your other device?",
        "link_enter": "Sign in with code",
        "link_bad": "That code didn't work. Make a new one and try again.",
        "nudge": "Nudge {name} 👋",
        "nudged": "{name} has been nudged.",
        "nudge_wait": "You nudged a moment ago. Give it half an hour.",
        "nudge_from": "{name} nudged you 👋",
        "switch_to": "عربي",
        "sign_out": "Sign out {name}",
        "score_caption": "days this week",
        "day_streak": "day streak",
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
        "signin_button": "Sign in with passkey",
        "setup_summary": "First time? Set up your passkey (one per person, for good)",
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
        "habit_limit": "هذا أقصى عدد للفئات في كنف (12).",
        "habit_last": "أبقِ فئة واحدة على الأقل.",
        "guest_name": "اسمك",
        "bad_guest_name": "اكتب اسمك (حتى 24 حرفًا).",
        "link_device": "ربط جهاز",
        "link_title": "رمزك",
        "link_hint": "اكتبه على جهازك الآخر خلال 5 دقائق. يعمل مرة واحدة.",
        "link_have_code": "معك رمز من جهازك الآخر؟",
        "link_enter": "الدخول بالرمز",
        "link_bad": "لم ينجح الرمز. أنشئ رمزًا جديدًا وحاول مرة أخرى.",
        "nudge": "نبّه {name} 👋",
        "nudged": "تم تنبيه {name}.",
        "nudge_wait": "نبّهت قبل قليل. انتظر نصف ساعة.",
        "nudge_from": "{name} ينبّهك 👋",
        "switch_to": "English",
        "sign_out": "تسجيل خروج {name}",
        "score_caption": "أيام هذا الأسبوع",
        "day_streak": "أيام متتالية",
        "best": "الأفضل: {n} يوم",
        "total": "المجموع: {n} تسجيل",
        "done_today": "✓ أنجز اليوم",
        "not_logged": "لم يسجّل اليوم",
        "not_yours": "فقط {name} يستطيع التسجيل هنا.",
        "what_did": "ماذا أنجزت؟",
        "proof": "الإثبات",
        "proof_placeholder": "مثال: 45 دقيقة تمارين، رقم جديد في البنش",
        "private_placeholder": "اختياري، لن يراه أحد غيرك",
        "private_hint": "🔒 خاص. {other} يرى فقط أنك صمدت، ولا يعرف ممّ صمدت، ولا يرى ملاحظتك.",
        "add_photo": "📷 أضف صورة (اختياري)",
        "log_it": "سجّل",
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
        "empty": "لا يوجد إثبات بعد. من يسجّل أولًا يتقدّم.",
        "photo_alt": "صورة إثبات من {name}",
        "today": "اليوم",
        "yesterday": "أمس",
        "less": "أقل",
        "more": "أكثر",
        "logs_count": "{n} تسجيل",
        "log_count_one": "تسجيل واحد",
        "note_required": "اكتب ملاحظة قصيرة كإثبات، ثم سجّل مرة أخرى.",
        "logged": "تم تسجيل {habit}. {player} على سلسلة {n} يوم.",
        "photo_too_big": "الصورة كبيرة جدًا. جرّب صورة أصغر أو لقطة شاشة لها.",
        "deleted": "تم الحذف.",
        "only_own_delete": "يمكنك حذف تسجيلاتك فقط.",
        "signin_sub": "ادخل بمفتاح المرور على هذا الجهاز: بصمة الوجه أو بصمة الإصبع.",
        "signin_button": "الدخول بمفتاح المرور",
        "setup_summary": "أول مرة؟ أنشئ مفتاح المرور (واحد لكل شخص، وبشكل دائم)",
        "who_are_you": "من أنت؟",
        "setup_code": "رمز الإعداد",
        "create_passkey": "إنشاء مفتاح المرور",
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
HABITS_AR = {"Gym": "النادي", "Reading": "القراءة", "Coding": "البرمجة", "Run": "الجري", "Stayed clean": "صمود"}
PLAYERS_AR = {"Khalid": "خالد"}

WEEKDAYS_AR = ["الإثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت", "الأحد"]
MONTHS_AR = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
             "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]


def lang():
    """This device's language: from its cookie, English by default."""
    chosen = request.cookies.get(COOKIE, "en")
    return chosen if chosen in LANGUAGES else "en"


def t(key, **values):
    """The phrase for `key` in this device's language, with {placeholders} filled in."""
    return STRINGS[lang()][key].format(**values)


def habit_label(name):
    return HABITS_AR.get(name, name) if lang() == "ar" else name


def display_name(name):
    """The name people see: the guest's own chosen name, or "Guest" until they set up."""
    import config, database
    from flask import has_request_context
    if name == config.GUEST:
        arabic = has_request_context() and lang() == "ar"   # nightly reminders run outside a request
        return database.get_meta("guest_name") or ("ضيف" if arabic else "Guest")
    return name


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
        "players": {p: player_label(p) for p in __import__("config").PLAYERS},
    }

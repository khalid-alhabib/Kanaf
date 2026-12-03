import Foundation

enum Lang: String, CaseIterable {
    case en, ar
    var isArabic: Bool { self == .ar }
    /// Arabic month and day names, but Western digits, matching the website.
    var locale: Locale { Locale(identifier: isArabic ? "ar-u-nu-latn" : "en_US") }
}

/// English / Arabic text, the same phrases as the website (i18n.py).
enum Strings {
    private static let en: [String: String] = [
        "signin_sub": "Kanaf for two, for you and one guest.",
        "signin_button": "Sign in with passkey",
        "signin_first_time": "First time? Set up your passkey on the website first, then sign in here.",
        "signin_failed": "Sign-in didn't work. Try again.",
        "network": "Can't reach Kanaf. Check your connection and try again.",
        "score_caption": "days this week",
        "day_streak": "day streak",
        "best": "Best: %d days",
        "total": "Total: %d logs",
        "done_today": "✓ Done today",
        "not_logged": "Not logged today",
        "not_yours": "Only %@ can log here.",
        "log_it": "Log it",
        "what_did": "What did you do?",
        "proof": "Proof",
        "proof_placeholder": "e.g. 45 min upper body, new bench PR",
        "private_placeholder": "Optional, only you will see it",
        "private_hint": "🔒 Private. %@ sees only that you stayed clean, never what from or your note.",
        "add_photo": "Add a photo (optional)",
        "change_photo": "Change photo",
        "remove_photo": "Remove",
        "note_required": "Write a short note as proof, then log it again.",
        "logged": "Logged. %@ is on a %d-day streak.",
        "cancel": "Cancel",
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
        "deleted": "Deleted.",
        "empty": "No proof yet. Whoever logs first takes the lead.",
        "today": "Today",
        "yesterday": "Yesterday",
        "language": "عربي",
        "sign_out": "Sign out",
        "sign_out_confirm": "Sign out of Kanaf on this iPhone?",
        "error": "Something went wrong. Try again.",
        "link_device": "Link a device",
        "link_title": "Code",
        "link_hint": "Works once, for 5 minutes.",
        "link_have_code": "Code from your other device",
        "link_enter": "Sign in",
        "link_bad": "Code didn't work.",
        "link_where": "Get a code on a device where you're signed in: Settings → Link a device, or on the website.",
        "signin_passkey_instead": "Passkey",
        "habit_name": "Give the category a name.",
        "friend_name": "Your friend's name",
        "rename": "Change name",
        "renamed": "Saved: %@",
        "rename_wait": "Your friend hasn't joined yet.",
        "habit_sacred": "Islam and its practices, the Quran and hadith, are to keep, never to leave.",
        "habit_limit": "That's the most categories Kanaf keeps (12).",
        "habit_last": "Keep at least one category.",
        "nudge": "Nudge %@ 👋",
        "nudged": "%@ has been nudged.",
        "nudge_wait": "You nudged a moment ago. Give it half an hour.",
        "nudge_from": "%@ nudged you 👋",
        "todays_words": "Today's words",
        "reminders_on": "Remind me at 9 pm",
        "reminders_set": "Done. Kanaf will remind you at 9 pm.",
    ]

    private static let ar: [String: String] = [
        "signin_sub": "كنف لاثنين: لك ولضيف واحد.",
        "signin_button": "الدخول بمفتاح المرور",
        "signin_first_time": "أول مرة؟ أنشئ مفتاح المرور من الموقع أولًا، ثم ادخل من هنا.",
        "signin_failed": "لم ينجح الدخول. حاول مرة أخرى.",
        "network": "تعذّر الوصول إلى كنف. تحقق من الاتصال وحاول مرة أخرى.",
        "score_caption": "أيام هذا الأسبوع",
        "day_streak": "أيام متتالية",
        "best": "الأفضل: %d يوم",
        "total": "المجموع: %d تسجيل",
        "done_today": "✓ أنجز اليوم",
        "not_logged": "لم يدوّن اليوم",
        "not_yours": "فقط %@ يستطيع التسجيل هنا.",
        "log_it": "دوّن",
        "what_did": "ماذا أنجزت؟",
        "proof": "الإثبات",
        "proof_placeholder": "مثال: 45 دقيقة تمارين، رقم جديد في البنش",
        "private_placeholder": "اختياري، لن يراه أحد غيرك",
        "private_hint": "🔒 خاص. %@ يرى فقط أنك صمدت، ولا يعرف ممّ صمدت، ولا يرى ملاحظتك.",
        "add_photo": "أضف صورة (اختياري)",
        "change_photo": "غيّر الصورة",
        "remove_photo": "إزالة",
        "note_required": "اكتب ملاحظة قصيرة كإثبات، ثم دوّن مرة أخرى.",
        "logged": "تم التسجيل. سلسلة %@ الآن: %d.",
        "cancel": "إلغاء",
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
        "deleted": "تم الحذف.",
        "empty": "لا يوجد إثبات بعد. من يدوّن أولًا يتقدّم.",
        "today": "اليوم",
        "yesterday": "أمس",
        "language": "English",
        "sign_out": "تسجيل الخروج",
        "sign_out_confirm": "تسجيل الخروج من كنف على هذا الجوال؟",
        "error": "حدث خطأ ما. حاول مرة أخرى.",
        "link_device": "ربط جهاز",
        "link_title": "الرمز",
        "link_hint": "مرة واحدة، خلال 5 دقائق.",
        "link_have_code": "رمز من جهازك الآخر",
        "link_enter": "دخول",
        "link_bad": "لم ينجح الرمز.",
        "link_where": "خذ رمزًا من جهاز دخلت منه: الإعدادات ← ربط جهاز، أو من الموقع.",
        "signin_passkey_instead": "مفتاح المرور",
        "habit_name": "اكتب اسمًا للفئة.",
        "friend_name": "اسم صديقك",
        "rename": "تغيير الاسم",
        "renamed": "تم الحفظ: %@",
        "rename_wait": "لم ينضمّ صديقك بعد.",
        "habit_sacred": "الإسلام وشعائره والقرآن والحديث تُبنى، ولا تُترك.",
        "habit_limit": "هذا أقصى عدد للفئات في كنف (12).",
        "habit_last": "أبقِ فئة واحدة على الأقل.",
        "nudge": "نبّه %@ 👋",
        "nudged": "تم تنبيه %@.",
        "nudge_wait": "نبّهت قبل قليل. انتظر نصف ساعة.",
        "nudge_from": "%@ ينبّهك 👋",
        "todays_words": "كلمات اليوم",
        "reminders_on": "ذكّرني الساعة 9 مساءً",
        "reminders_set": "تم، سيذكّرك كنف الساعة 9 مساءً.",
    ]

    static let habitsAr = ["Gym": "النادي", "Reading": "القراءة", "Coding": "البرمجة", "Run": "الجري", "Stayed clean": "صمود", "Quran": "القرآن", "Hadith": "الحديث"]
    static let playersAr = ["Khalid": "خالد", "Guest": "ضيف"]   // a guest who typed a name keeps it
    /// Names people chose for themselves (the guest types theirs at sign-up). Filled from the server.
    nonisolated(unsafe) static var displayNames: [String: String] = [:]

    static func t(_ key: String, _ lang: Lang, _ args: CVarArg...) -> String {
        t(key, lang, args: args)
    }

    static func t(_ key: String, _ lang: Lang, args: [CVarArg]) -> String {
        let table = lang.isArabic ? ar : en
        let format = table[key] ?? en[key] ?? key
        return args.isEmpty ? format : String(format: format, locale: lang.locale, arguments: args)
    }

    static func player(_ name: String, _ lang: Lang) -> String {
        // The guest slot's internal id is "Bader"; until the guest types a name it shows as Guest / ضيف.
        let shown = displayNames[name] ?? (name == "Khalid" ? name : "Guest")
        return lang.isArabic ? playersAr[shown] ?? shown : shown
    }
    static func habit(_ name: String, _ lang: Lang) -> String { lang.isArabic ? habitsAr[name] ?? name : name }
}

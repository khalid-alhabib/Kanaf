import Foundation

/// A word a day: its root, its pattern, the words that grow from the root,
/// its meaning (adapted from لسان العرب لابن منظور), and one habit to do or to stop.
struct Word: Hashable {
    let word: String
    let root: [String]          // the three root letters
    let pattern: String         // الوزن
    let meaning: String         // بتصرّف من لسان العرب
    let english: String
    let branches: [(word: String, gloss: String)]
    let doIt: Bool              // true: do this today. false: stop this today.
    let challengeAr: String
    let challengeEn: String

    static func == (a: Word, b: Word) -> Bool { a.word == b.word }
    func hash(into h: inout Hasher) { h.combine(word) }
}

enum Words {
    static let all: [Word] = [
        Word(word: "كَنَف", root: ["ك", "ن", "ف"], pattern: "فَعَل",
             meaning: "الكَنَف: الجانب والناحية والظلّ، وأنت في كنف الله أي في حِرزه وستره.",
             english: "shelter, a protective side",
             branches: [("كَنَفَ", "حاط وصان"), ("اكتنف", "أحاط به من جانبيه"), ("كَنيف", "ما يستر"), ("أكناف", "النواحي")],
             doIt: true, challengeAr: "اطمئن على صديق اليوم.", challengeEn: "Check on a friend today."),
        Word(word: "صَبْر", root: ["ص", "ب", "ر"], pattern: "فَعْل",
             meaning: "الصبر: حبس النفس عن الجزع.",
             english: "patience, holding yourself steady",
             branches: [("صابر", "من يصبر"), ("صَبور", "كثير الصبر"), ("اصطبر", "تكلّف الصبر"), ("تصبّر", "حمل نفسه على الصبر")],
             doIt: false, challengeAr: "توقّف عن الشكوى يومًا كاملًا.", challengeEn: "Stop complaining for a whole day."),
        Word(word: "عَزْم", root: ["ع", "ز", "م"], pattern: "فَعْل",
             meaning: "العزم: الجِدّ، وما عقد عليه القلب من أمر أنه فاعله.",
             english: "resolve",
             branches: [("عزيمة", "الإرادة الماضية"), ("عازم", "من عقد النية"), ("أولو العزم", "أهل الثبات"), ("عزائم", "جمع عزيمة")],
             doIt: true, challengeAr: "ابدأ بأصعب مهمة قبل غيرها.", challengeEn: "Do the hardest task first."),
        Word(word: "حِلْم", root: ["ح", "ل", "م"], pattern: "فِعْل",
             meaning: "الحِلم: الأناة والعقل، وضبط النفس عند الغضب.",
             english: "forbearance",
             branches: [("حليم", "ذو الحلم"), ("تحلّم", "تكلّف الحلم"), ("أحلام", "العقول")],
             doIt: false, challengeAr: "لا تردّ وأنت غاضب اليوم.", challengeEn: "Don't reply while angry today."),
        Word(word: "جُهْد", root: ["ج", "ه", "د"], pattern: "فُعْل",
             meaning: "الجُهد: الطاقة والوُسع، والجَهد: المشقّة.",
             english: "effort, all you can give",
             branches: [("اجتهد", "بذل وسعه"), ("مجتهد", "باذل الجهد"), ("جهاد", "بذل الجهد"), ("إجهاد", "التعب")],
             doIt: true, challengeAr: "نصف ساعة عمل مركّز بلا جوال.", challengeEn: "Thirty minutes of focused work, phone away."),
        Word(word: "وِرْد", root: ["و", "ر", "د"], pattern: "فِعْل",
             meaning: "الوِرد: النصيب من القراءة ونحوها يُلزمه المرء نفسه، وأصله الماء يُورَد.",
             english: "a daily portion you keep",
             branches: [("مَورِد", "موضع الماء"), ("وارد", "القادم إلى الماء"), ("ورود", "البلوغ والوصول"), ("أوراد", "جمع ورد")],
             doIt: true, challengeAr: "اقرأ عشر صفحات.", challengeEn: "Read ten pages."),
        Word(word: "قَصْد", root: ["ق", "ص", "د"], pattern: "فَعْل",
             meaning: "القصد: استقامة الطريق، والعدل بين الإسراف والتقتير.",
             english: "moderation, the straight way",
             branches: [("اقتصد", "توسّط في الإنفاق"), ("مقصد", "الغاية"), ("قاصد", "المتّجه"), ("اقتصاد", "التوسّط")],
             doIt: false, challengeAr: "لا تشترِ شيئًا لا تحتاجه اليوم.", challengeEn: "Buy nothing you don't need today."),
        Word(word: "سَهَر", root: ["س", "ه", "ر"], pattern: "فَعَل",
             meaning: "السَّهَر: الأَرَق وامتناع النوم بالليل.",
             english: "staying up at night",
             branches: [("ساهر", "من لا ينام"), ("سهران", "الساهر"), ("أسهر", "منعه النوم"), ("الساهرة", "وجه الأرض")],
             doIt: false, challengeAr: "نم قبل منتصف الليل، والجوال بعيد عن السرير.", challengeEn: "Sleep before midnight, phone away from the bed."),
        Word(word: "شُكْر", root: ["ش", "ك", "ر"], pattern: "فُعْل",
             meaning: "الشكر: عرفان الإحسان ونشره.",
             english: "gratitude",
             branches: [("شاكر", "من يشكر"), ("شَكور", "كثير الشكر"), ("تشكّر", "أظهر الشكر"), ("مشكور", "من يُشكر")],
             doIt: true, challengeAr: "اشكر شخصًا بالاسم على شيء محدد.", challengeEn: "Thank someone by name for something specific."),
        Word(word: "ذِكْر", root: ["ذ", "ك", "ر"], pattern: "فِعْل",
             meaning: "الذِّكر: الحفظ للشيء تذكره، وجري الشيء على اللسان.",
             english: "remembrance, keeping in mind",
             branches: [("تذكّر", "استحضر"), ("ذاكرة", "قوة الحفظ"), ("مذاكرة", "الدرس"), ("تذكرة", "ما يُذكَّر به")],
             doIt: true, challengeAr: "احفظ بيتًا من صفحة الكلمات.", challengeEn: "Learn one verse from the Words page by heart."),
    ]

    /// The same word all day, a new one each day.
    static var ofToday: Word {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        return all[day % all.count]
    }

    /// Ticking off today's challenge is kept on this phone only.
    private static var todayKey: String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        return "challenge-" + f.string(from: Date())
    }
    static var doneToday: Bool {
        get { UserDefaults.standard.bool(forKey: todayKey) }
        set { UserDefaults.standard.set(newValue, forKey: todayKey) }
    }
}

import Foundation

/// Words about eloquence (البلاغة والفصاحة), each with where it comes from. Only sound sources:
/// hadith from al-Bukhari or Muslim, quotes from the books named. Unknown speakers are marked «قائله مجهول».
struct Saying: Hashable {
    let text: String
    let source: String
}

enum Sayings {
    static let eloquence: [Saying] = [
        Saying(text: "قال رسول الله ﷺ: «إنّ من البيان لسحرًا»", source: "رواه البخاري"),
        Saying(text: "والبيان اسمٌ جامعٌ لكلّ شيءٍ كشف لك قناع المعنى", source: "الجاحظ، البيان والتبيين"),
        Saying(text: "إنّ أحقّ العلوم بالتعلّم، وأولاها بالتحفّظ، بعد المعرفة بالله جلّ ثناؤه، علمُ البلاغة ومعرفةُ الفصاحة، الذي به يُعرف إعجاز كتاب الله تعالى",
               source: "أبو هلال العسكري، كتاب الصناعتين"),
        Saying(text: "البلاغة في الكلام مطابقته لمقتضى الحال مع فصاحته", source: "الخطيب القزويني، تلخيص المفتاح"),
        Saying(text: "الفصاحة في المفرد خلوصه من تنافر الحروف والغرابة ومخالفة القياس", source: "الخطيب القزويني، تلخيص المفتاح"),
        Saying(text: "خير الكلام ما قلّ ودلّ", source: "مثل، قائله مجهول"),
    ]

    static var ofToday: Saying {
        let all = eloquence
        return all[Lisan.todayIndex % all.count]
    }

    // MARK: For a memorisation habit (حفظ القرآن / حفظ الحديث)

    static let quran = (
        verse: Saying(text: "﴿وَلَقَدْ يَسَّرْنَا الْقُرْآنَ لِلذِّكْرِ فَهَلْ مِنْ مُدَّكِرٍ﴾", source: "سورة القمر، الآية 17"),
        hadith: Saying(text: "قال رسول الله ﷺ: «خيركم من تعلّم القرآن وعلّمه»", source: "رواه البخاري")
    )
    static let hadith = (
        verse: Saying(text: "﴿وَمَا آتَاكُمُ الرَّسُولُ فَخُذُوهُ وَمَا نَهَاكُمْ عَنْهُ فَانْتَهُوا﴾", source: "سورة الحشر، الآية 7"),
        hadith: Saying(text: "قال رسول الله ﷺ: «بلّغوا عنّي ولو آية»", source: "رواه البخاري")
    )

    static let prayer = (
        verse: Saying(text: "﴿حَافِظُوا عَلَى الصَّلَوَاتِ وَالصَّلَاةِ الْوُسْطَىٰ وَقُومُوا لِلَّهِ قَانِتِينَ﴾", source: "سورة البقرة، الآية 238"),
        hadith: Saying(text: "سُئل رسول الله ﷺ: أيّ العمل أحبّ إلى الله؟ قال: «الصلاة على وقتها»", source: "متفق عليه")
    )
    static let fasting = (
        verse: Saying(text: "﴿يَا أَيُّهَا الَّذِينَ آمَنُوا كُتِبَ عَلَيْكُمُ الصِّيَامُ كَمَا كُتِبَ عَلَى الَّذِينَ مِن قَبْلِكُمْ لَعَلَّكُمْ تَتَّقُونَ﴾", source: "سورة البقرة، الآية 183"),
        hadith: Saying(text: "قال رسول الله ﷺ: «للصائم فرحتان: فرحة عند فطره، وفرحة عند لقاء ربه»", source: "متفق عليه")
    )

    /// How the moment looks: warm light for the Quran and hadith, dawn and five lights for prayer,
    /// a crescent in a night sky for fasting.
    enum Light { case quran, prayer, fasting }
    static func light(of words: (verse: Saying, hadith: Saying)) -> Light {
        if words.verse == prayer.verse { return .prayer }
        if words.verse == fasting.verse { return .fasting }
        return .quran
    }

    /// Which celebration a habit gets, if any.
    /// قرآن، قران، القرآن الكريم، حفظ قرآن، تلاوة، Quran, Qur'an ... and حديث، أحاديث، hadith ...
    /// Same rules as the server (habit_names.py): spelling, تشكيل, "ال" and capitals don't matter.
    static func memorisation(_ habit: String) -> (verse: Saying, hadith: Saying)? {
        let words = Set(normalisedWords(habit))
        if !words.isDisjoint(with: quranWords) { return quran }
        if !words.isDisjoint(with: hadithWords) { return hadith }
        if !words.isDisjoint(with: prayerWords) { return prayer }
        if !words.isDisjoint(with: fastingWords) { return fasting }
        return nil
    }
    private static let quranWords: Set<String> = ["قران", "قرءان", "تلاوه", "تلاوت", "quran", "quraan", "koran", "tilawa", "tilawah"]
    private static let prayerWords: Set<String> = ["صلاه", "صلوات", "صلاتي", "قيام", "تراويح", "prayer", "prayers", "pray", "praying", "salah", "salat", "namaz"]
    private static let fastingWords: Set<String> = ["صوم", "صيام", "صائم", "fasting", "fast", "fasts", "sawm", "siyam"]
    private static let hadithWords: Set<String> = ["حديث", "احاديث", "hadith", "hadiths", "ahadith", "hadeeth"]

    /// Same rule as the server (habit_names.leaves_faith): Islam, its practices, the Quran and hadith
    /// are never a habit to leave, and no habit may mean leaving them.
    static func leavesFaith(_ habit: String, leaving: Bool) -> Bool {
        let words = Set(normalisedWords(habit))
        let sacred = !words.isDisjoint(with: faithWords) || memorisation(habit) != nil
        return !words.isDisjoint(with: apostasyWords) || (sacred && (leaving || !words.isDisjoint(with: leaveWords)))
    }
    private static let faithWords: Set<String> = ["اسلام", "مسلم", "دين", "ديني", "صلاه", "صلوات", "صوم", "صيام", "زكاه", "حج", "عمره", "ايمان", "الله", "رسول", "نبي", "islam", "muslim", "religion", "deen", "prayer", "prayers", "salah", "salat", "fasting", "zakat", "hajj", "umrah", "allah", "faith", "iman"]
    private static let leaveWords: Set<String> = ["ترك", "اترك", "تركت", "يترك", "هجر", "leave", "leaving", "quit", "quitting", "stop", "stopping", "abandon", "abandoning"]
    private static let apostasyWords: Set<String> = ["رده", "ارتداد", "مرتد", "الحاد", "apostasy", "apostate"]

    static func normalisedWords(_ text: String) -> [String] {
        let plain = Lisan.key(text).lowercased()
            .replacingOccurrences(of: "ٱ", with: "ا")
            .replacingOccurrences(of: "ة", with: "ه")
            .replacingOccurrences(of: "ى", with: "ي")
            .replacingOccurrences(of: "ؤ", with: "و")
            .replacingOccurrences(of: "ئ", with: "ي")
            .replacingOccurrences(of: "['’`ʼ]", with: "", options: .regularExpression)
        return plain.split(whereSeparator: { !$0.isLetter }).map { word in
            word.hasPrefix("ال") && word.count > 4 ? String(word.dropFirst(2)) : String(word)
        }
    }

    // MARK: Leaving a bad habit

    /// The well-known wording «من ترك شيئًا لله عوّضه الله خيرًا منه» is not proven as the Prophet's words;
    /// this is the authentic one, with the same meaning.
    /// Shown when you add a habit to build: keep it small enough to keep.
    static let lasting = Saying(text: "قال رسول الله ﷺ: «أحبُّ الأعمالِ إلى الله أدومُها وإن قلّ»", source: "متفق عليه")

    static let leaving = Saying(
        text: "قال رسول الله ﷺ: «إنك لن تدع شيئًا لله عز وجل إلا بدّلك الله به ما هو خير لك منه»",
        source: "رواه أحمد، وإسناده صحيح")

    /// Ideas from well-known habit books, in our own words (ideas can be shared; their wording is the authors').
    static let quitTips: [(ar: String, en: String, book: String)] = [
        ("أبعد المحفّز عن عينك. ما لا تراه يقلّ أن يغريك.",
         "Hide the trigger. What you can't see tempts you less.", "Atomic Habits · James Clear"),
        ("صعّب الطريق إليها: كل خطوة إضافية بينك وبينها تُضعفها.",
         "Add steps between you and the habit. Every extra step weakens it.", "Atomic Habits · James Clear"),
        ("اكتب ما تخسره بسببها، واقرأه حين تشتاق إليها.",
         "Write down what it costs you, and read it when the urge comes.", "Atomic Habits · James Clear"),
        ("قل «لست ممن يفعل هذا» بدل «أحاول أن أترك».",
         "Say \"I'm not someone who does this\", not \"I'm trying to quit\".", "Atomic Habits · James Clear"),
        ("زلّة واحدة لا تهدم شيئًا. المهم ألا تتكرّر في اليوم التالي.",
         "One slip changes nothing. Just don't let it happen twice in a row.", "Atomic Habits · James Clear"),
        ("اعرف ما يسبقها: المكان والوقت والشعور. ثم غيّر الفعل وأبقِ المكافأة.",
         "Notice what comes before it: place, time, feeling. Keep the reward, change the routine.", "The Power of Habit · Charles Duhigg"),
        ("اسأل نفسك: ما الذي أشتاق إليه حقًّا؟ راحة؟ صحبة؟ ملل؟ ثم أعطِ نفسك ذلك بطريق آخر.",
         "Ask what you really crave: rest, company, relief from boredom. Then get it another way.", "The Power of Habit · Charles Duhigg"),
        ("ابدأ صغيرًا جدًّا، وافرح بكل يوم تنجح فيه ولو قليلًا.",
         "Start very small, and celebrate every day you manage it.", "Tiny Habits · BJ Fogg"),
        ("لا تعتمد على قوة الإرادة؛ غيّر البيئة من حولك.",
         "Don't lean on willpower. Change what's around you.", "Tiny Habits · BJ Fogg"),
    ]

    /// Today's tip: the same all day, a new one tomorrow.
    static var todayTip: (ar: String, en: String, book: String) {
        quitTips[(Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0) % quitTips.count]
    }

    // MARK: Today's challenge: one thing to do or to stop, turn by turn

    static let challenges: [(doIt: Bool, ar: String, en: String)] = [
        (true, "استعمل كلمة اليوم في جملة تقولها لأحد.", "Use today's word in something you say to someone."),
        (false, "لا تتصفّح الجوال أول نصف ساعة من يومك.", "No phone for the first half hour of your day."),
        (true, "اقرأ عشر صفحات.", "Read ten pages."),
        (false, "لا تردّ وأنت غاضب اليوم.", "Don't reply while angry today."),
        (true, "اطمئن على صديق.", "Check on a friend."),
        (false, "لا تشترِ شيئًا لا تحتاجه.", "Buy nothing you don't need."),
        (true, "احفظ بيتًا أو آية.", "Learn a verse of poetry or of the Quran by heart."),
        (false, "نم قبل منتصف الليل والجوال بعيد عن السرير.", "Sleep before midnight, phone away from the bed."),
        (true, "اشكر شخصًا بالاسم على شيء محدد.", "Thank someone by name for something specific."),
        (false, "توقّف عن الشكوى يومًا كاملًا.", "No complaining for a whole day."),
        (true, "ابدأ بأصعب مهمة قبل غيرها.", "Do the hardest task first."),
        (false, "لا تأكل بعد العشاء.", "Nothing to eat after dinner."),
    ]
    static var challengeOfToday: (doIt: Bool, ar: String, en: String) { challenges[Lisan.todayIndex % challenges.count] }

    private static var challengeKey: String { "challenge-\(Lisan.todayIndex)" }
    static var challengeDone: Bool {
        get { UserDefaults.standard.bool(forKey: challengeKey) }
        set { UserDefaults.standard.set(newValue, forKey: challengeKey) }
    }
}

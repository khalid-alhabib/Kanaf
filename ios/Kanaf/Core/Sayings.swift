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
        ("يجب عند ترك عادةٍ استبدالُها بعادةٍ أخرى، فلا تترك مكانها فارغًا.",
         "When you leave a habit, replace it with another. Don't leave its place empty.", "The Power of Habit · Charles Duhigg"),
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

// MARK: Root moments: some roots get their own small moment when tapped

/// A few roots carry a name of Allah or of the Prophet ﷺ, or an image worth seeing: tapping one of them
/// plays a light moment like the habit celebration, with its own animation and words.
/// Only the Quran, sahih hadith, and Lisan al-Arab for what a word means: no weak report, and no name
/// for Allah that is not established (الحنّان is not, so حنن shows only the word's meaning).
struct RootMoment: Equatable {
    enum Look {
        case prophet, eternity, tenderness, height, harvest, glory, mercy, generosity, gaze, fullMoon
        case victory, building, peace, mending, dividing
        case erasing, gathering, last, footsteps, repentance      // names of the Prophet ﷺ
        // Names and descriptions of the Prophet ﷺ in the Quran
        case sending, prophethood, witness, gladTidings, warning, calling, lamp, servant
        case wrapped, cloaked, seal, unlettered, reminder, compassion

        /// A picture only where it shows what the word means (the moon for بدر, ∞ for خلد). None beside a
        /// name of Allah or of the Prophet ﷺ when it would only decorate it, and none that only stands for an idea
        /// (laurels, a dove): those roots keep their light and their words.
        var hasPicture: Bool {
            switch self {
            case .prophet, .glory, .generosity, .victory, .peace: false
            // Only the lamp (سراج) and the seal (خاتم) are pictures of the word itself.
            case .sending, .prophethood, .witness, .gladTidings, .warning, .calling, .servant,
                 .wrapped, .cloaked, .unlettered, .reminder, .compassion: false
            default: true
            }
        }
    }
    let look: Look
    /// A name of Allah from this root. It goes at the very top, above every verse and explanation.
    var name: String? = nil
    var title: String? = nil        // a short line under the words
    let lines: [Saying]
    var note: String? = nil         // a small line at the bottom of the card

    /// Nothing comes above the words of Allah: the Quran first, then hadith, then everything else
    /// (Lisan al-Arab, poetry). Kept in this order whatever order the lines are written in.
    var ordered: [Saying] {
        func rank(_ s: Saying) -> Int {
            s.text.hasPrefix("﴿") ? 0 : s.text.hasPrefix("قال رسول الله ﷺ") ? 1 : 2
        }
        return lines.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }
}

extension Sayings {
    /// The moment for a root, if it has one. Keyed by the root as the dictionary spells it, without harakat:
    /// not by `Lisan.key`, which would mix قفا with قفأ and رنا with رنأ.
    static func moment(root: String) -> RootMoment? {
        let bare = String(String.UnicodeScalarView(root.unicodeScalars.filter { !(0x064B...0x0652).contains($0.value) }))
        return rootMoments[bare]
    }

    /// «إنّ لي أسماءً: أنا محمد، وأنا أحمد، وأنا الماحي الذي يمحو الله بي الكفر، وأنا الحاشر الذي يُحشر الناس
    /// على قدمي، وأنا العاقب» (متفق عليه)، و«أنا محمد، وأحمد، والمقفّي، والحاشر، ونبيّ التوبة، ونبيّ الرحمة» (رواه مسلم).
    private static let names = Saying(
        text: "قال رسول الله ﷺ: «أنا محمد، وأحمد، والمقفّي، والحاشر، ونبيّ التوبة، ونبيّ الرحمة»", source: "رواه مسلم")

    private static let rootMoments: [String: RootMoment] = [
        "حمد": RootMoment(look: .prophet, title: "ومن هذا الجذر اسما النبي ﷺ: محمد وأحمد", lines: [
            Saying(text: "﴿مُحَمَّدٌ رَسُولُ اللَّهِ﴾", source: "سورة الفتح، الآية 29"),
            Saying(text: "﴿وَمُبَشِّرًا بِرَسُولٍ يَأْتِي مِن بَعْدِي اسْمُهُ أَحْمَدُ﴾", source: "سورة الصف، الآية 6"),
        ]),
        "خلد": RootMoment(look: .eternity, lines: [
            Saying(text: "﴿قُلْ أَذَٰلِكَ خَيْرٌ أَمْ جَنَّةُ الْخُلْدِ الَّتِي وُعِدَ الْمُتَّقُونَ﴾", source: "سورة الفرقان، الآية 15"),
            Saying(text: "الخُلْد: دوامُ البقاء في دارٍ لا يَخرج منها", source: "لسان العرب"),
        ], note: "ومن هذا الجذر اسم مطوّر كنف: خالد، ودلعه خويلد"),
        "حنن": RootMoment(look: .tenderness, lines: [
            Saying(text: "﴿وَحَنَانًا مِّن لَّدُنَّا وَزَكَاةً﴾", source: "سورة مريم، الآية 13"),
            Saying(text: "الحَنانُ: العَطْفُ والرَّحْمَةُ", source: "أبو إسحاق الزجّاج في معنى الآية، في لسان العرب"),
        ]),
        "نوف": RootMoment(look: .height, lines: [
            Saying(text: "نافَ الشيءُ يَنوف: إذا طال وارتفع", source: "لسان العرب"),
            Saying(text: "وأنافَ الشيءُ على غيره: ارتفع وأشرف", source: "لسان العرب"),
        ]),
        // Added by hand (scripts/add_jana.py), not from لسان العرب.
        "جنى": RootMoment(look: .harvest, lines: [
            Saying(text: "﴿وَجَنَى الْجَنَّتَيْنِ دَانٍ﴾", source: "سورة الرحمن، الآية 54"),
            Saying(text: "﴿تُسَاقِطْ عَلَيْكِ رُطَبًا جَنِيًّا﴾", source: "سورة مريم، الآية 25"),
        ]),
        "مجد": RootMoment(look: .glory, name: "المجيد", lines: [
            Saying(text: "﴿إِنَّهُ حَمِيدٌ مَّجِيدٌ﴾", source: "سورة هود، الآية 73"),
            Saying(text: "﴿ذُو الْعَرْشِ الْمَجِيدُ﴾", source: "سورة البروج، الآية 15"),
        ]),
        "رحم": RootMoment(look: .mercy, name: "الرحمن الرحيم", lines: [
            Saying(text: "﴿وَرَحْمَتِي وَسِعَتْ كُلَّ شَيْءٍ﴾", source: "سورة الأعراف، الآية 156"),
            Saying(text: "﴿وَمَا أَرْسَلْنَاكَ إِلَّا رَحْمَةً لِّلْعَالَمِينَ﴾", source: "سورة الأنبياء، الآية 107"),
            Saying(text: "قال رسول الله ﷺ: «لمّا قضى الله الخلق كتب في كتابه، فهو عنده فوق العرش: إنّ رحمتي غلبت غضبي»", source: "متفق عليه"),
        ], note: "ومن أسماء النبي ﷺ: نبيّ الرحمة (رواه مسلم)"),
        "كرم": RootMoment(look: .generosity, name: "الأكرم", title: "وهو سبحانه أكرم الأكرمين", lines: [
            Saying(text: "﴿اقْرَأْ وَرَبُّكَ الْأَكْرَمُ﴾", source: "سورة العلق، الآية 3"),
            Saying(text: "تستّرْ بالسخاء فكلُّ عيبٍ\nيغطّيه كما قيل السخاءُ", source: "يُنسب إلى الشافعي"),
        ]),
        "رنا": RootMoment(look: .gaze, lines: [
            Saying(text: "الرُّنُوّ: إدامةُ النظر مع سكون الطَّرْف", source: "لسان العرب"),
        ]),
        "فوز": RootMoment(look: .victory, title: "ومن هذا الجذر: فائز", lines: [
            Saying(text: "﴿فَمَن زُحْزِحَ عَنِ النَّارِ وَأُدْخِلَ الْجَنَّةَ فَقَدْ فَازَ﴾", source: "سورة آل عمران، الآية 185"),
            Saying(text: "﴿وَذَٰلِكَ هُوَ الْفَوْزُ الْعَظِيمُ﴾", source: "سورة التوبة، الآية 72"),
        ]),
        "عمر": RootMoment(look: .building, title: "ومن هذا الجذر: عمرو وعمر وعامر", lines: [
            Saying(text: "﴿هُوَ أَنشَأَكُم مِّنَ الْأَرْضِ وَاسْتَعْمَرَكُمْ فِيهَا﴾", source: "سورة هود، الآية 61"),
            Saying(text: "﴿إِنَّمَا يَعْمُرُ مَسَاجِدَ اللَّهِ مَنْ آمَنَ بِاللَّهِ وَالْيَوْمِ الْآخِرِ﴾", source: "سورة التوبة، الآية 18"),
        ]),
        "سلم": RootMoment(look: .peace, name: "السلام", title: "ومن هذا الجذر: سلمان", lines: [
            Saying(text: "﴿وَاللَّهُ يَدْعُو إِلَىٰ دَارِ السَّلَامِ﴾", source: "سورة يونس، الآية 25"),
            Saying(text: "قال رسول الله ﷺ: «المسلم من سلم المسلمون من لسانه ويده»", source: "متفق عليه"),
        ]),
        "فصل": RootMoment(look: .dividing, title: "ومن هذا الجذر: فيصل", lines: [
            Saying(text: "﴿إِنَّهُ لَقَوْلٌ فَصْلٌ ۝ وَمَا هُوَ بِالْهَزْلِ﴾", source: "سورة الطارق، الآيتان 13 و14"),
            Saying(text: "﴿وَهُوَ خَيْرُ الْفَاصِلِينَ﴾", source: "سورة الأنعام، الآية 57"),
            Saying(text: "والفَيْصَل: الحاكم، ويقال: القضاء بين الحقّ والباطل", source: "لسان العرب"),
        ]),
        "صلح": RootMoment(look: .mending, title: "ومن هذا الجذر: إصلاح وصالح", lines: [
            Saying(text: "﴿إِنْ أُرِيدُ إِلَّا الْإِصْلَاحَ مَا اسْتَطَعْتُ﴾", source: "سورة هود، الآية 88"),
            Saying(text: "﴿وَالصُّلْحُ خَيْرٌ﴾", source: "سورة النساء، الآية 128"),
        ]),
        // Names of the Prophet ﷺ, only from the two sahih hadiths above (محمد وأحمد are under حمد, نبيّ الرحمة under رحم).
        "محا": RootMoment(look: .erasing, title: "الماحي من أسماء النبي ﷺ", lines: [
            Saying(text: "قال رسول الله ﷺ: «وأنا الماحي الذي يمحو الله بي الكفر»", source: "متفق عليه"),
        ]),
        "حشر": RootMoment(look: .gathering, title: "الحاشر من أسماء النبي ﷺ", lines: [
            Saying(text: "قال رسول الله ﷺ: «وأنا الحاشر الذي يُحشر الناس على قدمي»", source: "متفق عليه"),
        ]),
        "عقب": RootMoment(look: .last, title: "العاقب من أسماء النبي ﷺ: آخر الأنبياء", lines: [
            Saying(text: "﴿وَلَٰكِن رَّسُولَ اللَّهِ وَخَاتَمَ النَّبِيِّينَ﴾", source: "سورة الأحزاب، الآية 40"),
            Saying(text: "قال رسول الله ﷺ: «وأنا العاقب»", source: "متفق عليه"),
        ]),
        "قفا": RootMoment(look: .footsteps, title: "المقفّي من أسماء النبي ﷺ: جاء على آثار الأنبياء قبله", lines: [
            Saying(text: "﴿ثُمَّ قَفَّيْنَا عَلَىٰ آثَارِهِم بِرُسُلِنَا﴾", source: "سورة الحديد، الآية 27"),
            names,
        ]),
        // Names and descriptions of the Prophet ﷺ in the Quran: only what the Quran itself calls him.
        "رسل": RootMoment(look: .sending, title: "من أسماء النبي ﷺ وصفاته في القرآن: الرسول", lines: [
            Saying(text: "﴿مُّحَمَّدٌ رَّسُولُ اللَّهِ﴾", source: "سورة الفتح، الآية 29"),
            Saying(text: "﴿لَقَدْ جَاءَكُمْ رَسُولٌ مِّنْ أَنفُسِكُمْ﴾", source: "سورة التوبة، الآية 128"),
        ]),
        "نبأ": RootMoment(look: .prophethood, title: "من أسماء النبي ﷺ وصفاته في القرآن: النبي", lines: [
            Saying(text: "﴿يَا أَيُّهَا النَّبِيُّ إِنَّا أَرْسَلْنَاكَ شَاهِدًا وَمُبَشِّرًا وَنَذِيرًا﴾", source: "سورة الأحزاب، الآية 45"),
            Saying(text: "﴿إِنَّ اللَّهَ وَمَلَائِكَتَهُ يُصَلُّونَ عَلَى النَّبِيِّ﴾", source: "سورة الأحزاب، الآية 56"),
        ]),
        "شهد": RootMoment(look: .witness, name: "الشهيد", title: "من أسماء النبي ﷺ وصفاته في القرآن: الشاهد", lines: [
            Saying(text: "﴿وَاللَّهُ عَلَىٰ كُلِّ شَيْءٍ شَهِيدٌ﴾", source: "سورة البروج، الآية 9"),
            Saying(text: "﴿إِنَّا أَرْسَلْنَاكَ شَاهِدًا﴾", source: "سورة الأحزاب، الآية 45"),
        ]),
        "بشر": RootMoment(look: .gladTidings, title: "من أسماء النبي ﷺ وصفاته في القرآن: المبشّر والبشير", lines: [
            Saying(text: "﴿إِنَّا أَرْسَلْنَاكَ بِالْحَقِّ بَشِيرًا وَنَذِيرًا﴾", source: "سورة البقرة، الآية 119"),
        ]),
        "نذر": RootMoment(look: .warning, title: "من أسماء النبي ﷺ وصفاته في القرآن: النذير", lines: [
            Saying(text: "﴿إِنْ أَنتَ إِلَّا نَذِيرٌ﴾", source: "سورة فاطر، الآية 23"),
        ]),
        "دعا": RootMoment(look: .calling, title: "من أسماء النبي ﷺ وصفاته في القرآن: الداعي إلى الله", lines: [
            Saying(text: "﴿وَدَاعِيًا إِلَى اللَّهِ بِإِذْنِهِ وَسِرَاجًا مُّنِيرًا﴾", source: "سورة الأحزاب، الآية 46"),
        ]),
        "سرج": RootMoment(look: .lamp, title: "من أسماء النبي ﷺ وصفاته في القرآن: السراج المنير", lines: [
            Saying(text: "﴿وَدَاعِيًا إِلَى اللَّهِ بِإِذْنِهِ وَسِرَاجًا مُّنِيرًا﴾", source: "سورة الأحزاب، الآية 46"),
        ]),
        "عبد": RootMoment(look: .servant, title: "من أسماء النبي ﷺ وصفاته في القرآن: عبد الله", lines: [
            Saying(text: "﴿سُبْحَانَ الَّذِي أَسْرَىٰ بِعَبْدِهِ لَيْلًا﴾", source: "سورة الإسراء، الآية 1"),
            Saying(text: "﴿وَأَنَّهُ لَمَّا قَامَ عَبْدُ اللَّهِ يَدْعُوهُ﴾", source: "سورة الجن، الآية 19"),
        ]),
        "زمل": RootMoment(look: .wrapped, title: "ناداه الله ﷺ بها في القرآن: المزّمّل", lines: [
            Saying(text: "﴿يَا أَيُّهَا الْمُزَّمِّلُ ۝ قُمِ اللَّيْلَ إِلَّا قَلِيلًا﴾", source: "سورة المزمل، الآيتان 1 و2"),
        ]),
        "دثر": RootMoment(look: .cloaked, title: "ناداه الله ﷺ بها في القرآن: المدّثّر", lines: [
            Saying(text: "﴿يَا أَيُّهَا الْمُدَّثِّرُ ۝ قُمْ فَأَنذِرْ﴾", source: "سورة المدثر، الآيتان 1 و2"),
        ]),
        "ختم": RootMoment(look: .seal, title: "من أسماء النبي ﷺ وصفاته في القرآن: خاتم النبيين", lines: [
            Saying(text: "﴿مَّا كَانَ مُحَمَّدٌ أَبَا أَحَدٍ مِّن رِّجَالِكُمْ وَلَٰكِن رَّسُولَ اللَّهِ وَخَاتَمَ النَّبِيِّينَ﴾", source: "سورة الأحزاب، الآية 40"),
        ]),
        "أمم": RootMoment(look: .unlettered, title: "من أسماء النبي ﷺ وصفاته في القرآن: النبي الأمّي", lines: [
            Saying(text: "﴿الَّذِينَ يَتَّبِعُونَ الرَّسُولَ النَّبِيَّ الْأُمِّيَّ﴾", source: "سورة الأعراف، الآية 157"),
        ]),
        "ذكر": RootMoment(look: .reminder, title: "من أسماء النبي ﷺ وصفاته في القرآن: المذكّر", lines: [
            Saying(text: "﴿فَذَكِّرْ إِنَّمَا أَنتَ مُذَكِّرٌ﴾", source: "سورة الغاشية، الآية 21"),
        ]),
        "رأف": RootMoment(look: .compassion, name: "الرؤوف", title: "ووصف الله نبيّه ﷺ بالرأفة والرحمة", lines: [
            Saying(text: "﴿إِنَّ اللَّهَ بِالنَّاسِ لَرَءُوفٌ رَّحِيمٌ﴾", source: "سورة البقرة، الآية 143"),
            Saying(text: "﴿بِالْمُؤْمِنِينَ رَءُوفٌ رَّحِيمٌ﴾", source: "سورة التوبة، الآية 128"),
        ]),
        "توب": RootMoment(look: .repentance, name: "التوّاب", title: "ونبيّ التوبة من أسماء النبي ﷺ", lines: [
            Saying(text: "﴿إِنَّ اللَّهَ يُحِبُّ التَّوَّابِينَ﴾", source: "سورة البقرة، الآية 222"),
            names,
        ]),
        "بدر": RootMoment(look: .fullMoon, lines: [
            Saying(text: "﴿وَلَقَدْ نَصَرَكُمُ اللَّهُ بِبَدْرٍ وَأَنتُمْ أَذِلَّةٌ﴾", source: "سورة آل عمران، الآية 123"),
            Saying(text: "سيذكرني قومي إذا جدّ جدّهم\nوفي الليلة الظلماء يُفتقد البدرُ", source: "أبو فراس الحمداني"),
        ]),
    ]
}

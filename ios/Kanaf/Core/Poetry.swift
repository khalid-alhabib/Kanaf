import Foundation

/// One بيت: two halves (صدر and عجز) and its poet. The same list as the server's poetry.py.
struct Verse: Decodable, Hashable {
    let first: String
    let second: String
    let poet: String
    var theme: String = ""

    enum CodingKeys: String, CodingKey { case first, second, poet }

    /// A hadith or a saying has one line (second is empty); a بيت has two.
    var isVerse: Bool { !second.isEmpty }
    var isHadith: Bool { poet.hasPrefix("متفق") || poet.hasPrefix("رواه") }

    var notificationText: String {
        if isHadith { return "قال رسول الله ﷺ: «\(first)»\n— \(poet)" }
        if poet.hasPrefix("قال") { return "\(poet): «\(first)»" }
        if !isVerse { return "«\(first)»\n— \(poet)" }
        return "\(first)\n\(second)\n— \(poet)"
    }
}

enum Poetry {
    static let verses: [Verse] = [
        // المتنبي
        Verse(first: "على قدر أهل العزم تأتي العزائم", second: "وتأتي على قدر الكرام المكارم", poet: "المتنبي", theme: "pride"),
        Verse(first: "إذا غامرتَ في شرفٍ مرومِ", second: "فلا تقنع بما دون النجومِ", poet: "المتنبي", theme: "effort"),
        Verse(first: "وإذا كانت النفوس كبارًا", second: "تعبت في مرادها الأجسامُ", poet: "المتنبي", theme: "effort"),
        Verse(first: "لولا المشقة ساد الناس كلهمُ", second: "الجود يُفقر والإقدام قتّالُ", poet: "المتنبي", theme: "effort"),
        Verse(first: "ولم أرَ في عيوب الناس عيبًا", second: "كنقص القادرين على التمامِ", poet: "المتنبي", theme: "effort"),
        Verse(first: "الخيل والليل والبيداء تعرفني", second: "والسيف والرمح والقرطاس والقلمُ", poet: "المتنبي", theme: "pride"),
        // أبو فراس الحمداني
        Verse(first: "سيذكرني قومي إذا جدّ جدّهم", second: "وفي الليلة الظلماء يُفتقد البدرُ", poet: "أبو فراس الحمداني", theme: "pride"),
        Verse(first: "تهون علينا في المعالي نفوسنا", second: "ومن خطب الحسناء لم يُغلها المهرُ", poet: "أبو فراس الحمداني", theme: "effort"),
        Verse(first: "ونحن أناسٌ لا توسّط عندنا", second: "لنا الصدر دون العالمين أو القبرُ", poet: "أبو فراس الحمداني", theme: "pride"),
        // يُنسب إلى الإمام الشافعي (ديوانه جُمع بعده)
        Verse(first: "بقدر الكدّ تُكتسب المعالي", second: "ومن طلب العلا سهر الليالي", poet: "يُنسب إلى الإمام الشافعي", theme: "effort"),
        Verse(first: "ومن رام العلا من غير كدٍّ", second: "أضاع العمر في طلب المحالِ", poet: "يُنسب إلى الإمام الشافعي", theme: "effort"),
        Verse(first: "شكوت إلى وكيعٍ سوء حفظي", second: "فأرشدني إلى ترك المعاصي", poet: "يُنسب إلى الإمام الشافعي", theme: "clean"),
        Verse(first: "ما حكّ جلدك مثلُ ظفرك", second: "فتولَّ أنت جميع أمرك", poet: "يُنسب إلى الإمام الشافعي", theme: "effort"),
        Verse(first: "دع الأيام تفعل ما تشاء", second: "وطب نفسًا إذا حكم القضاءُ", poet: "يُنسب إلى الإمام الشافعي", theme: "clean"),
        // أبو القاسم الشابي
        Verse(first: "ومن لا يحب صعود الجبال", second: "يعش أبد الدهر بين الحفرْ", poet: "أبو القاسم الشابي", theme: "effort"),
        // قائله مجهول
        Verse(first: "لا تحسبنّ المجد تمرًا أنت آكله", second: "لن تبلغ المجد حتى تلعق الصبرا", poet: "قائله مجهول", theme: "effort"),
        // أحاديث من صحيحي البخاري ومسلم
        Verse(first: "أحبّ الأعمال إلى الله أدومها وإن قلّ", second: "", poet: "متفق عليه", theme: "effort"),
        Verse(first: "إنما الأعمال بالنيات", second: "", poet: "متفق عليه", theme: "pride"),
        Verse(first: "ليس الشديد بالصُّرَعة، إنما الشديد الذي يملك نفسه عند الغضب", second: "", poet: "متفق عليه", theme: "clean"),
        Verse(first: "المؤمن القوي خيرٌ وأحبّ إلى الله من المؤمن الضعيف، وفي كلٍّ خير، احرص على ما ينفعك، واستعن بالله ولا تعجز", second: "", poet: "رواه مسلم", theme: "effort"),
        Verse(first: "نعمتان مغبونٌ فيهما كثيرٌ من الناس: الصحة والفراغ", second: "", poet: "رواه البخاري", theme: "effort"),
        Verse(first: "لا يؤمن أحدكم حتى يحبّ لأخيه ما يحبّ لنفسه", second: "", poet: "متفق عليه", theme: "friend"),
        Verse(first: "يسّروا ولا تعسّروا، وبشّروا ولا تنفّروا", second: "", poet: "متفق عليه", theme: "friend"),
        // أقوال
        Verse(first: "عاتِبْ من ترجو رجوعه", second: "", poet: "قال الأصمعي: قال أعرابي", theme: "nudge"),
    ]

    /// The same words all day, a new one each day.
    static var ofToday: Verse {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        return verses[day % verses.count]
    }

    static func pick(_ theme: String? = nil) -> Verse {
        let choices = verses.filter { theme == nil || $0.theme == theme }
        return (choices.isEmpty ? verses : choices).randomElement()!
    }
}

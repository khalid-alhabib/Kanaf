import Foundation

/// Words you've learned: every word of the day you opened, kept on this iPhone only.
enum Learned {
    private static let key = "learnedDays"
    private static let reviewKey = "lastWordReview"

    static var days: [Int] { UserDefaults.standard.array(forKey: key) as? [Int] ?? [] }

    static func markToday() {
        var all = days
        if !all.contains(Lisan.todayIndex) {
            all.append(Lisan.todayIndex)
            UserDefaults.standard.set(all, forKey: key)
        }
    }

    static var entries: [RootEntry] { days.reversed().compactMap { Lisan.shared.entry(day: $0) } }

    /// The weekly review is ready when you have 4+ words and haven't reviewed in 7 days.
    static var reviewDue: Bool {
        guard days.count >= 4 else { return false }
        let last = UserDefaults.standard.integer(forKey: reviewKey)
        return last == 0 || Lisan.todayIndex - last >= 7
    }

    /// Days the review has been waiting since it became due (0 = due today). Skipped reviews say so.
    static var reviewPendingDays: Int {
        guard reviewDue else { return 0 }
        let last = UserDefaults.standard.integer(forKey: reviewKey)
        let dueSince = last == 0 ? (days.sorted().dropFirst(3).first ?? Lisan.todayIndex) : last + 7
        return max(0, Lisan.todayIndex - dueSince)
    }

    static func reviewed() { UserDefaults.standard.set(max(Lisan.todayIndex, 1), forKey: reviewKey) }

    /// The word a meaning belongs to: the root's first leaf, or the root itself.
    static func headword(_ e: RootEntry) -> String {
        // The written explanation's first word when there is one: it is clean. Else Ibn Manzur's,
        // trimmed of stray marks («ـِ رجل…» came out with a lone kasra on a tatweel).
        let raw = Lisan.shared.gist(day: e.day)?.meanings.first?.word ?? e.meanings.first?.w ?? e.leaves.first?.w ?? e.root
        let marks = CharacterSet(charactersIn: "\u{0640}").union(.punctuationCharacters).union(.whitespaces)
            .union(CharacterSet(charactersIn: "\u{064B}"..."\u{0652}"))
        let trimmed = raw.unicodeScalars.drop { marks.contains($0) }
        return trimmed.isEmpty ? e.root : String(String.UnicodeScalarView(trimmed))
    }
}

/// One question: a meaning, and four words to choose from.
struct Question: Identifiable {
    let id = UUID()
    let meaning: String
    let answer: String
    let choices: [String]

    /// The meaning to ask about, with the word itself hidden: the plain explanation when there is one
    /// (in the app's language), else Ibn Manzur's first meaning. Any word built on the root becomes «(…)», a blank that reads as one.
    static func clue(for entry: RootEntry) -> String {
        let arabic = UserDefaults.standard.string(forKey: "lang").map { $0 == "ar" } ?? true
        if let gist = Lisan.shared.gist(day: entry.day) {
            var text = hide(arabic ? gist.core_ar : gist.core_en, root: entry.root)
            // In English, the word also appears in Latin letters (kanaf, al-kanaf): hide those too.
            let latin = Set(gist.meanings.map { $0.translit.lowercased().replacingOccurrences(of: "al-", with: "") }
                .flatMap { $0.split(separator: " ").map(String.init) }.filter { $0.count >= 3 })
            for w in latin.sorted(by: { $0.count > $1.count }) {
                text = text.replacingOccurrences(of: "\\b(al-)?\(NSRegularExpression.escapedPattern(for: w))\\b",
                                                 with: "_____", options: [.regularExpression, .caseInsensitive])
            }
            return text
        }
        return hide(entry.meanings.first?.m ?? "", root: entry.root)
    }

    /// Letters without their vowel marks, and the alef, ya and ta marbuta forms made one.
    static func bare(_ s: String) -> String {
        var out = ""
        for u in s.unicodeScalars {
            switch u.value {
            case 0x064B...0x065F, 0x0670, 0x0640: continue           // harakat, dagger alef, tatweel
            case 0x0622, 0x0623, 0x0625, 0x0671: out.append("ا")      // آ أ إ ٱ
            case 0x0649: out.append("ي")                              // ى
            case 0x0624: out.append("و")                              // ؤ
            case 0x0626: out.append("ي")                              // ئ
            default: out.unicodeScalars.append(u)
            }
        }
        return out
    }

    /// Hide every word built on the root: its strong letters, in order, inside the word.
    /// (Weak letters و ي ا come and go between forms, as in قول → قال, so they aren't required.)
    static func hide(_ text: String, root: String) -> String {
        let letters = Array(bare(root))
        let strong = letters.filter { !"ويا".contains($0) }
        let needed = strong.count >= 2 ? strong : letters
        guard !needed.isEmpty else { return text }
        func built(_ word: String) -> Bool {
            var rest = Substring(bare(word))
            for prefix in ["وال", "فال", "بال", "كال", "لل", "ال"] where rest.hasPrefix(prefix) && rest.count - prefix.count >= needed.count {
                rest = rest.dropFirst(prefix.count); break
            }
            var i = rest.startIndex
            for c in needed {
                guard let found = rest[i...].firstIndex(of: c) else { return false }
                i = rest.index(after: found)
            }
            return true
        }
        var out = "", word = ""
        func flush() { out += word.isEmpty ? "" : (built(word) ? "(…)" : word); word = "" }
        for ch in text {
            if ch.unicodeScalars.allSatisfy({ (0x0600...0x06FF).contains($0.value) }) && ch != "،" && ch != "؛" && ch != "؟" {
                word.append(ch)
            } else { flush(); out.append(ch) }
        }
        flush()
        return out
    }

    /// Up to 6 questions from your words; wrong choices come from your other words, then from the dictionary.
    static func make(from words: [RootEntry]) -> [Question] {
        let usable = words.filter { !$0.meanings.isEmpty }
        return usable.shuffled().prefix(6).map { entry in
            let answer = Learned.headword(entry)
            var wrong = usable.filter { $0.day != entry.day }.map(Learned.headword).shuffled()
            while wrong.count < 3, let random = Lisan.shared.entry(day: Int.random(in: 0..<max(Lisan.shared.count, 1))) {
                wrong.append(Learned.headword(random))
            }
            return Question(meaning: Question.clue(for: entry), answer: answer,
                            choices: (Array(Set(wrong.filter { $0 != answer }).prefix(3)) + [answer]).shuffled())
        }
    }
}

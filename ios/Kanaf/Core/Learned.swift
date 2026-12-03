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

    static func reviewed() { UserDefaults.standard.set(max(Lisan.todayIndex, 1), forKey: reviewKey) }

    /// The word a meaning belongs to: the root's first leaf, or the root itself.
    static func headword(_ e: RootEntry) -> String { e.meanings.first?.w ?? e.leaves.first?.w ?? e.root }
}

/// One question: a meaning, and four words to choose from.
struct Question: Identifiable {
    let id = UUID()
    let meaning: String
    let answer: String
    let choices: [String]

    /// Up to 6 questions from your words; wrong choices come from your other words, then from the dictionary.
    static func make(from words: [RootEntry]) -> [Question] {
        let usable = words.filter { !$0.meanings.isEmpty }
        return usable.shuffled().prefix(6).map { entry in
            let answer = Learned.headword(entry)
            var wrong = usable.filter { $0.day != entry.day }.map(Learned.headword).shuffled()
            while wrong.count < 3, let random = Lisan.shared.entry(day: Int.random(in: 0..<max(Lisan.shared.count, 1))) {
                wrong.append(Learned.headword(random))
            }
            return Question(meaning: entry.meanings.first!.m, answer: answer,
                            choices: (Array(Set(wrong.filter { $0 != answer }).prefix(3)) + [answer]).shuffled())
        }
    }
}

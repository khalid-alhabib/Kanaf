import Foundation
import SQLite3

/// لسان العرب for Ibn Manzur, bundled with the app (Resources/lisan.sqlite, built by scripts/build_lisan.py).
struct Leaf: Decodable, Hashable { let w: String; let t: String }          // word, its type
struct Meaning: Decodable, Hashable { let w: String; let m: String }       // word, its meaning
struct Example: Decodable, Hashable { let text: String; let kind: String; let by: String? }

/// A plain explanation of the root, in our own words from Ibn Manzur's entry (scripts/explain_lisan.py),
/// for readers who may not know Arabic.
struct Gist: Decodable, Hashable {
    struct Word: Decodable, Hashable {
        let word: String; let translit: String; let ar: String; let en: String
        var form_ar: String? = nil; var form_en: String? = nil      // what this form adds to the meaning
    }
    /// A disagreement the entry records: one view, and who held it (or «قيل»).
    struct View: Decodable, Hashable { let ar: String; let en: String; let by: String }
    let core_ar: String
    let core_en: String
    let meanings: [Word]
    var khilaf: [View]? = nil
}

struct RootEntry: Identifiable, Hashable {
    let day: Int
    let root: String
    let type: String          // فعل، اسم or حرف
    let familiar: Bool
    let leaves: [Leaf]
    let meanings: [Meaning]
    let example: Example?
    let story: String?        // how the word came to be, in Ibn Manzur's words; its chain is not verified
    var id: Int { day }
    var letters: [String] { root.map(String.init) }
    /// False for the few roots we added by hand (scripts/add_jana.py): they are not from لسان العرب.
    var fromLisan: Bool { !Lisan.notFromLisan.contains(Lisan.key(root)) }
}

final class Lisan {
    static let shared = Lisan()
    /// Roots added by hand, not from Ibn Manzur's entry. Keyed by `key`.
    static let notFromLisan: Set<String> = ["جني"]
    private var db: OpaquePointer?

    private init() {
        guard let url = Bundle.main.url(forResource: "lisan", withExtension: "sqlite") else { return }
        sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil)
    }

    /// Counted once: COUNT(*) reads the whole 57 MB file, and entry(day:) used to do it on every lookup.
    lazy var count: Int = Int(query("SELECT MAX(day) + 1 FROM roots", []) { sqlite3_column_int($0, 0) }.first ?? 0)

    /// Day 0 was 3 December 2026 (كنف). One root a day, through the whole dictionary.
    static var todayIndex: Int {
        #if DEBUG
        if let day = Int(ProcessInfo.processInfo.environment["KANAF_DAY"] ?? "") { return day }   // testing only
        #endif
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3))!
        return max(0, calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: Date())).day ?? 0)
    }

    func entry(day: Int) -> RootEntry? {
        let total = max(count, 1)
        return query("SELECT day, root, type, familiar, leaves, meanings, example, story FROM roots WHERE day = ?",
                     [String(day % total)], row).first
    }

    var today: RootEntry? { entry(day: Self.todayIndex) }

    /// The plain explanation, once scripts/explain_lisan.py has written it (nil before that).
    func gist(day: Int) -> Gist? {
        query("SELECT gist FROM roots WHERE day = ?", [String(day % max(count, 1))]) { Self.optionalString($0, 0) }
            .first.flatMap { $0 }.flatMap { try? JSONDecoder().decode(Gist.self, from: Data($0.utf8)) }
    }

    /// Ibn Manzur's full entry. Lines of poetry are separated by "|".
    func fullText(day: Int) -> String {
        query("SELECT text FROM roots WHERE day = ?", [String(day)]) { Self.string($0, 0) }.first ?? ""
    }

    /// A sentence from Ibn Manzur's entry that uses this word, to show it in use. Prefers «يقال …» lines.
    func example(for word: String, day: Int) -> String? {
        let first = word.split(separator: " ").first.map(String.init) ?? word
        let needle = Self.key(first).replacingOccurrences(of: "^ال", with: "", options: .regularExpression)
        guard needle.count >= 2 else { return nil }
        // The word itself, allowing و ف ب ل ك and ال before it and ـه ـها ـهم ـون ـين ـة ـات after it.
        let pattern = "(^|[^\\p{Arabic}])(و|ف|ب|ل|ك)?(ال)?" + NSRegularExpression.escapedPattern(for: needle)
            + "(ه|ها|هم|هما|ا|ون|ين|ه|ات|ان)?([^\\p{Arabic}]|$)"
        guard let wordRegex = try? NSRegularExpression(pattern: pattern) else { return nil }
        var best: (score: Int, text: String)?
        for raw in fullText(day: day).components(separatedBy: CharacterSet(charactersIn: ".؛|")) {
            let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (16...150).contains(s.count) else { continue }
            let plain = Self.key(s)
            guard wordRegex.firstMatch(in: plain, range: NSRange(plain.startIndex..., in: plain)) != nil else { continue }
            var score = -s.count / 50
            if plain.contains("يقال") || plain.contains("تقول") { score += 3 }
            if plain.hasPrefix("قال") || plain.contains("حكاه") || plain.contains("عن ابن") { score -= 2 }
            if best == nil || score > best!.score { best = (score, s) }
        }
        return best?.text
    }

    /// Roots that start with what was typed, ignoring harakat and the kind of alef. A name with its own
    /// moment (عمرو، حنان، نواف ...) also finds its root first, since names are not spelled like roots.
    func search(_ typed: String) -> [(day: Int, root: String)] {
        let key = Self.key(typed)
        let sql = key.isEmpty ? "SELECT day, root FROM roots ORDER BY key"
                              : "SELECT day, root FROM roots WHERE key LIKE ? || '%' ORDER BY length(key), key LIMIT 300"
        let found: [(day: Int, root: String)] = query(sql, key.isEmpty ? [] : [key]) { (Int(sqlite3_column_int($0, 0)), Self.string($0, 1)) }
        guard let root = Self.names[key] ?? Self.names[key.replacingOccurrences(of: "^ال", with: "", options: .regularExpression)],
              let named: (day: Int, root: String) = query("SELECT day, root FROM roots WHERE root = ?", [root], { (Int(sqlite3_column_int($0, 0)), Self.string($0, 1)) }).first
        else { return found }
        return [named] + found.filter { $0.day != named.day }
    }

    /// Names and words that lead to a root with its own moment (Sayings.moment). Keys as `key` writes them.
    static let names: [String: String] = [
        "محمد": "حمد", "احمد": "حمد", "حميد": "حمد", "خالد": "خلد", "خويلد": "خلد", "خلود": "خلد",
        "حنان": "حنن", "نواف": "نوف", "منيف": "نوف", "جني": "جنى", "مجيد": "مجد", "ماجد": "مجد",
        "رحمن": "رحم", "رحيم": "رحم", "رحمه": "رحم", "رحمة": "رحم", "كريم": "كرم", "اكرم": "كرم", "كرم": "كرم",
        "رنو": "رنا", "رنا": "رنا", "بدر": "بدر",
        "فايز": "فوز", "فائز": "فوز", "فوز": "فوز", "عمرو": "عمر", "عمر": "عمر", "عامر": "عمر",
        "سلمان": "سلم", "سالم": "سلم", "سلام": "سلم", "فيصل": "فصل", "فاصل": "فصل", "اصلاح": "صلح", "صالح": "صلح", "صلاح": "صلح",
        "رسول": "رسل", "نبي": "نبأ", "شاهد": "شهد", "شهيد": "شهد", "بشير": "بشر", "مبشر": "بشر",
        "نذير": "نذر", "داعي": "دعا", "سراج": "سرج", "منير": "سرج", "عبدالله": "عبد", "عبد الله": "عبد", "مزمل": "زمل", "مدثر": "دثر",
        "خاتم": "ختم", "امي": "أمم", "مذكر": "ذكر", "رووف": "رأف", "رؤوف": "رأف", "رءوف": "رأف",
        "ماحي": "محا", "حاشر": "حشر", "عاقب": "عقب", "مقفي": "قفا", "توبه": "توب", "توبة": "توب",
    ]

    static func key(_ text: String) -> String {
        let noMarks = text.unicodeScalars.filter { !(0x064B...0x0652).contains($0.value) && $0.value != 0x0670 && $0.value != 0x0640 }
        return String(String.UnicodeScalarView(noMarks))
            .replacingOccurrences(of: "[أإآ]", with: "ا", options: .regularExpression)
            .replacingOccurrences(of: "ى", with: "ي")
            .trimmingCharacters(in: .whitespaces)
    }

    // MARK: SQLite

    private func row(_ s: OpaquePointer) -> RootEntry {
        let decoder = JSONDecoder()
        func json<T: Decodable>(_ col: Int32, _ type: T.Type) -> T? {
            guard let text = Self.optionalString(s, col) else { return nil }
            return try? decoder.decode(T.self, from: Data(text.utf8))
        }
        return RootEntry(day: Int(sqlite3_column_int(s, 0)), root: Self.string(s, 1), type: Self.string(s, 2),
                         familiar: sqlite3_column_int(s, 3) == 1,
                         leaves: json(4, [Leaf].self) ?? [], meanings: json(5, [Meaning].self) ?? [],
                         example: json(6, Example.self), story: Self.optionalString(s, 7))
    }

    private func query<T>(_ sql: String, _ args: [String], _ read: (OpaquePointer) -> T) -> [T] {
        guard let db else { return [] }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else { return [] }
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (i, arg) in args.enumerated() { sqlite3_bind_text(statement, Int32(i + 1), arg, -1, transient) }
        var out: [T] = []
        while sqlite3_step(statement) == SQLITE_ROW { out.append(read(statement)) }
        return out
    }

    private static func string(_ s: OpaquePointer, _ col: Int32) -> String { optionalString(s, col) ?? "" }
    private static func optionalString(_ s: OpaquePointer, _ col: Int32) -> String? {
        sqlite3_column_text(s, col).map { String(cString: $0) }
    }
}


/// When to use each kind of word: one plain rule per form, shown under the leaf and in the full list.
enum Usage {
    static func note(_ type: String) -> String? { notes[type] }

    static let notes: [String: String] = [
        "فعل ماضٍ": "للحدث الذي وقع وانتهى.",
        "فعل مضارع": "للحدث الذي يقع الآن أو سيقع، أو للعادة المتكرّرة.",
        "فعل ماضٍ مزيد": "فعل زِيدت حروفه فزاد معناه: للمبالغة أو المشاركة أو الطلب أو التحوّل، بحسب وزنه.",
        "مصدر": "اسم الحدث نفسه بلا زمن: حين تتكلّم عن الفعل فكرةً لا حدثًا.",
        "اسم فاعل": "لمن قام بالفعل أو اتّصف به.",
        "اسم مفعول": "لمن وقع عليه الفعل.",
        "صيغة مبالغة": "لمن يكثر منه الفعل ويتكرّر.",
        "صفة مشبهة": "لصفة ثابتة في صاحبها، لا عارضة.",
        "صفة أو اسم تفضيل": "على وزن «أفعل»: صفةٌ للون أو عيب، أو للمفاضلة بين اثنين زاد أحدهما على الآخر.",
        "اسم مكان أو زمان": "لمكان الفعل أو وقته.",
        "اسم مكان": "للمكان الذي يقع فيه الفعل.",
        "اسم آلة": "للأداة التي يُستعان بها على الفعل.",
        "اسم مرّة": "لوقوع الفعل مرّة واحدة.",
        "اسم هيئة": "لهيئة الفعل وطريقته حين يقع.",
        "جمع": "للكثير: ثلاثة فأكثر.",
        "اسم أو مصدر": "قد يكون اسمًا لشيء أو مصدرًا للحدث، ويُعرف من سياق الجملة.",
        "اسم": "اسم لشيء أو معنى من هذا الجذر.",
        "اسم أو جمع": "قد يكون مفردًا أو جمعًا، ويُعرف من السياق.",
    ]
}

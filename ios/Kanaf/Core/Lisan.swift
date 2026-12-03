import Foundation
import SQLite3

/// لسان العرب for Ibn Manzur, bundled with the app (Resources/lisan.sqlite, built by scripts/build_lisan.py).
struct Leaf: Decodable, Hashable { let w: String; let t: String }          // word, its type
struct Meaning: Decodable, Hashable { let w: String; let m: String }       // word, its meaning
struct Example: Decodable, Hashable { let text: String; let kind: String; let by: String? }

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
}

final class Lisan {
    static let shared = Lisan()
    private var db: OpaquePointer?

    private init() {
        guard let url = Bundle.main.url(forResource: "lisan", withExtension: "sqlite") else { return }
        sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil)
    }

    var count: Int { Int(query("SELECT COUNT(*) FROM roots", []) { sqlite3_column_int($0, 0) }.first ?? 0) }

    /// Day 0 was 3 December 2026 (كنف). One root a day, through the whole dictionary.
    static var todayIndex: Int {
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

    /// Ibn Manzur's full entry. Lines of poetry are separated by "|".
    func fullText(day: Int) -> String {
        query("SELECT text FROM roots WHERE day = ?", [String(day)]) { Self.string($0, 0) }.first ?? ""
    }

    /// Roots that start with what was typed, ignoring harakat and the kind of alef.
    func search(_ typed: String) -> [(day: Int, root: String)] {
        let key = Self.key(typed)
        let sql = key.isEmpty ? "SELECT day, root FROM roots ORDER BY key"
                              : "SELECT day, root FROM roots WHERE key LIKE ? || '%' ORDER BY length(key), key LIMIT 300"
        return query(sql, key.isEmpty ? [] : [key]) { (Int(sqlite3_column_int($0, 0)), Self.string($0, 1)) }
    }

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

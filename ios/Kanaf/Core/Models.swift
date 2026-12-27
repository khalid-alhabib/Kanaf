import Foundation

/// What /api/app/state returns: everything the home screen needs.
struct HomeState: Decodable {
    let me: String?
    let players: [PlayerSummary]
    let score: [Int]
    var habits: [Habit]          // var: removing a habit updates the list at once
    let feed: [FeedItem]
    let nudges: [Nudge]
    let review: Review?
    let names: [String: String]
    let groups: [Group]          // your جيران, up to 3: each is its own group of two
    let group: String?           // the one you're looking at
    let maxGroups: Int
    let firstToday: String?      // who logged first today in this group (the server knows every log, not just 30)

    struct Group: Decodable, Hashable, Identifiable { let id: String; let name: String }

    enum CodingKeys: String, CodingKey { case me, players, score, habits, feed, nudges, review, names, groups, group, maxGroups, firstToday }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        me = try c.decodeIfPresent(String.self, forKey: .me)
        players = try c.decode([PlayerSummary].self, forKey: .players)
        score = try c.decode([Int].self, forKey: .score)
        habits = try c.decode([Habit].self, forKey: .habits)
        feed = try c.decode([FeedItem].self, forKey: .feed)
        nudges = try c.decodeIfPresent([Nudge].self, forKey: .nudges) ?? []
        review = try c.decodeIfPresent(Review.self, forKey: .review)
        names = try c.decodeIfPresent([String: String].self, forKey: .names) ?? [:]
        groups = try c.decodeIfPresent([Group].self, forKey: .groups) ?? []
        group = try c.decodeIfPresent(String.self, forKey: .group)
        maxGroups = try c.decodeIfPresent(Int.self, forKey: .maxGroups) ?? 5
        firstToday = try c.decodeIfPresent(String.self, forKey: .firstToday)
    }
}

/// The last two weeks, for both of you. Shown for two days after each fortnight ends.
struct Review: Decodable {
    let start: String
    let end: String
    let show: Bool
    let players: [Row]
    let weeks: Int?          // how long the two of you have been in each other's جوار

    struct Row: Decodable, Identifiable {
        let name: String
        let days: Int
        let logs: Int
        let longest: Int
        let topHabit: String?
        var id: String { name }
    }
}

/// A poke from your friend, with the verse that came with it.
struct Nudge: Decodable, Hashable {
    let from: String
    let createdAt: String
    let verse: Verse
    var message: String? = nil      // their own words, sent instead of the verse
}

struct PlayerSummary: Decodable, Identifiable {
    let name: String
    let streak: Int
    let best: Int
    let doneToday: Bool
    let total: Int
    var freezes: Int? = nil       // streak freezes held (one per 7 days in a row, at most 2)
    var justFrozen: Bool? = nil   // a freeze saved the streak in the last two days
    var missedOne: Bool? = nil    // missed yesterday, not written yet today: don't let it become two
    var waiting: Bool? = nil      // logged today; the day counts once their جار logs too
    var wins: Int? = nil          // days they logged first with this جار: their score in the race
    var id: String { name }
}

struct Habit: Decodable, Hashable, Identifiable {
    let name: String
    let emoji: String
    let isPrivate: Bool
    var id: String { name }

    enum CodingKeys: String, CodingKey { case name, emoji, isPrivate = "private" }

    /// A habit just added on this phone, shown at once while the server saves it.
    init(name: String, emoji: String, isPrivate: Bool) { self.name = name; self.emoji = emoji; self.isPrivate = isPrivate }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        emoji = try c.decode(String.self, forKey: .emoji)
        isPrivate = try c.decodeIfPresent(Bool.self, forKey: .isPrivate) ?? false
    }
}

struct FeedItem: Decodable, Identifiable {
    let id: Int
    let player: String
    let habit: String
    let createdAt: String
    let isPrivate: Bool
    let mine: Bool
    let note: String?      // nil for someone else's private log: the server never sends it
    let hasPhoto: Bool
    var sealed: Bool? = nil        // end-to-end encrypted: only opened on the phones it was sealed for
    var sealedNote: String? = nil  // the note, sealed (base64)
    var envelope: E2E.Envelope? = nil   // this log's key, wrapped for this phone
    var senderSigning: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, player, habit, createdAt, mine, note, hasPhoto, sealed, sealedNote, envelope, senderSigning, isPrivate = "private"
    }
}

/// What /api/stats returns. Keys are player and habit names, so they are not converted from snake_case.
/// Your own two weeks, with no one to compare against: each habit and how many times.
struct Summary: Decodable {
    let start: String
    let end: String
    let days: Int
    let logs: Int
    let longest: Int
    let habits: [Habit]
    struct Habit: Decodable { let name: String; let count: Int }
}

struct Stats: Decodable {
    let players: [String]
    let labels: [String]
    let race: [String: [Int]]
    let habits: HabitCounts
    var summary: Summary? = nil      // your own last two weeks, every group together
    var simple: Simple? = nil        // the simple Numbers page (older servers don't send it)

    /// The «ضد» score, the last 7 days, and how often each habit. A habit being left is one row: «صمدت».
    struct Simple: Decodable {
        let wins: [String: Int]
        let days: [String]
        let week: [String: [Bool]]
        let habits: [Row]
        struct Row: Decodable { let name: String; let steadfast: Bool; let emoji: String; let counts: [String: Int] }
    }

    struct HabitCounts: Decodable {
        let names: [String]
        let counts: [String: [Int]]
    }
}

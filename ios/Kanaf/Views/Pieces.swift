import SwiftUI

/// The dark badge at the top: the race to log first. Each side is the days that person logged first
/// with this جار (each group has its own race).
struct Scoreboard: View {
    @Environment(AppModel.self) private var model
    let score: [Int]
    var first: String? = nil     // who logged first today: the day's race
    @State private var glow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Whoever logged first today, from the feed (newest first, so the last of today's logs).
    static func firstToday(_ home: HomeState) -> String? {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = Config.timeZone
        f.dateFormat = "yyyy-MM-dd"
        let today = f.string(from: Date())
        // Each log belongs to one group, so this feed is this pair's alone: the first to log wins the day,
        // and stays the winner all day. A win in one group never shows in another.
        guard home.players.count > 1 else { return nil }
        return home.feed.last { $0.createdAt.hasPrefix(today) }?.player
    }

    /// Days each player logged first, from the server; if the server doesn't send them yet,
    /// counted here from this pair's feed (oldest log of each day wins it).
    static func wins(_ home: HomeState) -> [Int] {
        if home.players.allSatisfy({ $0.wins != nil }) { return home.players.map { $0.wins ?? 0 } }
        var first: [String: String] = [:]
        for log in home.feed.reversed() where first[String(log.createdAt.prefix(10))] == nil {
            first[String(log.createdAt.prefix(10))] = log.player
        }
        return home.players.map { p in first.values.filter { $0 == p.name }.count }
    }

    private func side(_ i: Int) -> some View {
        let n = i == 0 ? (score.first ?? 0) : (score.last ?? 0)
        let ahead = n > (i == 0 ? (score.last ?? 0) : (score.first ?? 0))
        let color = Colorway.of(index: i).soft
        // Whoever is ahead glows in their own colour, breathing gently.
        return Text("\(n)").foregroundStyle(color)
            .shadow(color: ahead ? color.opacity(glow ? 0.95 : 0.55) : .clear, radius: ahead ? (glow ? 14 : 8) : 0)
            .shadow(color: ahead ? color.opacity(0.5) : .clear, radius: ahead ? 4 : 0)
            .animation(reduceMotion ? nil : .easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: glow)
            .contentTransition(.numericText(value: Double(n)))
            .animation(.spring(response: 0.5, dampingFraction: 0.7), value: n)
    }

    var body: some View {
        VStack(spacing: 2) {
            HStack(alignment: .center, spacing: 14) {
                side(0)
                // «ضد» in Arabic, VS in English: a match between two, in the middle of the scores.
                Text(model.lang.isArabic ? "ضد" : "VS")
                    .font(model.lang.isArabic ? .custom("ArefRuqaa-Bold", size: 30) : KFont.number(28))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 10).padding(.vertical, 2)
                    .background(.white.opacity(0.12), in: Capsule())
                side(1)
            }
            .font(KFont.number(42))
            .environment(\.layoutDirection, model.lang.isArabic ? .rightToLeft : .leftToRight)
            Text(model.t("score_caption"))
                .font(model.lang.isArabic ? .custom("ArefRuqaa-Bold", size: 14) : .system(size: 12))
                .foregroundStyle(.white.opacity(0.75))
            if let first {
                Text(model.t("first_today", Strings.player(first, model.lang)))
                    .font(KFont.text(13, model.lang, bold: true))
                    .foregroundStyle(.yellow)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Palette.inverse)
        .accessibilityElement(children: .combine)
        .onAppear { glow = true }
    }
}

struct PlayerCard: View {
    @Environment(AppModel.self) private var model
    let player: PlayerSummary
    let colorway: Colorway
    let isMe: Bool
    let otherSignedIn: Bool
    let onLog: () -> Void
    @State private var choosingNudge = false
    @State private var writingNudge = false
    @State private var nudgeText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Strings.player(player.name, model.lang))
                .font(KFont.title(40, model.lang))
                .foregroundStyle(colorway.text)

            HStack(alignment: .lastTextBaseline, spacing: 10) {
                Text("\(player.streak)")
                    .font(KFont.number(96))
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText(value: Double(player.streak)))
                    .animation(.spring(response: 0.5, dampingFraction: 0.7), value: player.streak)
                // Logged today, but the day counts only once your جار logs too: show the day waiting.
                if player.waiting == true {
                    Text("+1")
                        .font(KFont.number(34))
                        .foregroundStyle(colorway.text.opacity(0.45))
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: "hourglass").font(.caption2.bold())
                                .foregroundStyle(colorway.text.opacity(0.6)).offset(x: 10, y: -4)
                        }
                        .accessibilityLabel(model.lang.isArabic ? "يوم ينتظر جارك" : "a day waiting for your جار")
                }
                if player.streak >= 3 {
                    Image(systemName: "flame.fill")
                        .font(.title2)
                        .foregroundStyle(.orange)
                        .symbolEffect(.bounce, value: player.streak)
                }
                Text(model.t("day_streak"))
                    .font(model.lang.isArabic ? KFont.title(20, model.lang) : KFont.text(16, model.lang, bold: true))
                    .foregroundStyle(Palette.muted)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { facts }
                VStack(alignment: .leading, spacing: 2) { facts }
            }
            .font(KFont.text(14, model.lang))

            // The streak grows only on days you both logged: say who the day is waiting on.
            if player.waiting == true,
               let other = model.home?.players.first(where: { $0.name != player.name }) {
                Label(model.t("waiting", Strings.player(other.name, model.lang)), systemImage: "hourglass")
                    .font(KFont.text(14, model.lang, bold: true))
                    .foregroundStyle(colorway.text)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if isMe, player.missedOne == true {
                // "Never miss twice": James Clear's idea, in our own words, credited.
                VStack(alignment: .leading, spacing: 2) {
                    Label(model.lang.isArabic ? "فاتك يوم؟ لا بأس، المهم ألّا يصير يومين." : "Missed a day? That's fine. Just don't let it become two.",
                          systemImage: "arrow.uturn.forward")
                        .font(KFont.text(16, model.lang, bold: true))
                        .foregroundStyle(colorway.text)
                    Text(model.lang.isArabic ? "فكرة من كتاب «العادات الذرية» لجيمس كلير" : "An idea from Atomic Habits by James Clear")
                        .font(KFont.small(12)).foregroundStyle(Palette.muted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if isMe {
                BigButton(title: model.t("log_it"), colorway: colorway, action: onLog)
                    .padding(.top, 6)
            } else if otherSignedIn {
                Button {
                    choosingNudge = true
                } label: {
                    Text(model.t("nudge", Strings.player(player.name, model.lang)))
                        .font(KFont.text(16, model.lang, bold: true))
                        .foregroundStyle(colorway.text)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .background(Palette.surface, in: Capsule())
                        .overlay(Capsule().stroke(colorway.base, lineWidth: 1.5))
                }
                .buttonStyle(PressDown())
                .padding(.top, 4)
                // Choose: a random line of poetry, or your own words.
                .confirmationDialog(model.t("nudge", Strings.player(player.name, model.lang)), isPresented: $choosingNudge) {
                    // A hadith is not poetry: its own choice, first, from al-Bukhari and Muslim.
                    Button(model.lang.isArabic ? "حديث شريف" : "A hadith") {
                        Task { await model.sendNudge(hadith: true) }
                    }
                    Button(model.lang.isArabic ? "بيت شعر عشوائي" : "A random line of poetry") {
                        Task { await model.sendNudge() }
                    }
                    Button(model.lang.isArabic ? "اكتب رسالة" : "Write a message") { writingNudge = true }
                    Button(model.t("cancel"), role: .cancel) {}
                }
                .alert(model.t("nudge", Strings.player(player.name, model.lang)), isPresented: $writingNudge) {
                    TextField(model.lang.isArabic ? "رسالتك" : "Your message", text: $nudgeText)
                    Button(model.lang.isArabic ? "أرسل" : "Send") {
                        let words = nudgeText.trimmingCharacters(in: .whitespacesAndNewlines)
                        nudgeText = ""
                        Task { await model.sendNudge(words: words.isEmpty ? nil : words) }
                    }
                    Button(model.t("cancel"), role: .cancel) { nudgeText = "" }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .padding(.top, 4)
        .background(colorway.tint)
        .overlay(alignment: .top) { colorway.lid.frame(height: 14) }
        .padding(.top, 0)
    }

    @ViewBuilder private var facts: some View {
        Text(model.t("best", player.best)).foregroundStyle(Palette.muted)
        Text(model.t("total", player.total)).foregroundStyle(Palette.muted)
        if let n = player.freezes, n > 0 {
            Label("\(n)", systemImage: "snowflake")
                .foregroundStyle(.cyan)
                .accessibilityLabel(model.lang.isArabic ? "تجميد السلسلة: \(n)" : "Streak freezes: \(n)")
        }
        if player.justFrozen == true {
            Label(model.lang.isArabic ? "حفظ التجميد سلسلتك" : "A freeze saved your streak", systemImage: "snowflake")
                .font(KFont.text(14, model.lang, bold: true))
                .foregroundStyle(.cyan)
        }
        Text(player.doneToday ? model.t("done_today") : model.t("not_logged"))
            .font(KFont.text(14, model.lang, bold: true))
            .foregroundStyle(player.doneToday ? Palette.good : colorway.text)
    }
}

/// Dates in Kanaf's timezone, in the chosen language.
enum Dates {
    private static let parser: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = Config.timeZone
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return f
    }()

    private static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = Config.timeZone
        return c
    }

    static func parse(_ iso: String) -> Date? {
        parser.date(from: iso) ?? parseDay(iso)
    }

    static func parseDay(_ iso: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = Config.timeZone
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: String(iso.prefix(10)))
    }

    static func format(_ date: Date, _ template: String, _ lang: Lang) -> String {
        let f = DateFormatter()
        f.locale = lang.locale
        f.timeZone = Config.timeZone
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: date)
    }

    static func longToday(_ lang: Lang) -> String { format(Date(), "EEEEMMMMd", lang) }

    /// "Today, 14:05" / "Yesterday, 22:40" / "Mon Nov 30, 09:15", like the website.
    static func when(_ iso: String, _ lang: Lang) -> String {
        guard let date = parse(iso) else { return iso }
        let time = format(date, "HHmm", lang)
        let label: String
        if calendar.isDateInToday(date) { label = Strings.t("today", lang) }
        else if calendar.isDateInYesterday(date) { label = Strings.t("yesterday", lang) }
        else { label = format(date, "EEEMMMd", lang) }
        return label + (lang.isArabic ? "، " : ", ") + time
    }
}

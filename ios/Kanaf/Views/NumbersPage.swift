import SwiftUI

/// Numbers, as simple as it gets: who's ahead in «ضد», the last 7 days, and how often each habit.
/// A habit someone is leaving is never named here: all of them are one row, «صمدت».
struct NumbersPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    JiranBar(offersAll: true)
                    if let stats = shown, let simple = stats.simple {
                        scoreCard(stats.players, simple)
                        weekCard(stats.players, simple)
                        habitsCard(stats.players, simple)
                    } else if shown != nil {
                        Text(ar ? "حدّث كنف لترى الأرقام." : "Update Kanaf to see the numbers.")
                            .font(KFont.text(16, model.lang)).foregroundStyle(Palette.muted).padding(.top, 40)
                    } else {
                        ProgressView().padding(.top, 40)
                    }
                    if let summary = model.stats?.summary {
                        TwoWeeksCard(summary: summary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle(model.lang.isArabic ? "الأرقام" : "Numbers")
            .refreshable { await model.refreshAll() }
        }
        .task { await model.loadStats() }
    }

    /// This group, or you against all your جيران.
    private var shown: Stats? { model.numbersAll && model.groups.count > 1 ? model.allStats : model.stats }

    private var ar: Bool { model.lang.isArabic }
    private func name(_ p: String) -> String { Strings.player(p, model.lang) }

    /// Each person's colour: the two colourways first, then more for a third and fourth person.
    private func color(_ index: Int) -> Color {
        let more = [Color(light: 0x7A5CC7, dark: 0xB59CF2), Color(light: 0x2F6FB5, dark: 0x7FB2EA)]
        return index < 2 ? Colorway.of(index: index).base : more[min(index - 2, more.count - 1)]
    }

    private func card<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(KFont.title(22, model.lang))
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 24))
    }

    // MARK: 1. Who's ahead

    private func scoreCard(_ players: [String], _ s: Stats.Simple) -> some View {
        let ranked = players.enumerated().sorted { (s.wins[$0.element] ?? 0) > (s.wins[$1.element] ?? 0) }
        let top = ranked.first.map { s.wins[$0.element] ?? 0 } ?? 0
        let second = ranked.dropFirst().first.map { s.wins[$0.element] ?? 0 } ?? 0
        return card(ar ? "مين متقدم؟" : "Who's ahead?") {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ForEach(Array(players.enumerated()), id: \.element) { i, p in
                    VStack(spacing: 2) {
                        Text("\(s.wins[p] ?? 0)")
                            .font(KFont.number(56)).monospacedDigit()
                            .foregroundStyle(color(i))
                        Text(name(p)).font(KFont.text(15, model.lang, bold: true)).foregroundStyle(Palette.ink)
                    }
                    .frame(maxWidth: .infinity)
                    if i < players.count - 1 {
                        Text("—").font(KFont.number(30)).foregroundStyle(Palette.muted)
                    }
                }
            }
            Text(top == second ? (ar ? "تعادل" : "It's a tie")
                 : (ar ? "\u{2068}\(name(ranked[0].element))\u{2069} متقدم بـ \(top - second)" : "\(name(ranked[0].element)) leads by \(top - second)"))
                .font(KFont.text(16, model.lang, bold: true))
                .foregroundStyle(top == second ? Palette.muted : color(ranked[0].offset))
                .frame(maxWidth: .infinity)
            Text(ar ? "نقطة لمن يسجّل أولًا في يومه" : "A point to whoever logs first in their day")
                .font(KFont.small(12)).foregroundStyle(Palette.muted).frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: 2. The last 7 days

    private func weekCard(_ players: [String], _ s: Stats.Simple) -> some View {
        card(ar ? "آخر ٧ أيام" : "Last 7 days") {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 12) {
                GridRow {
                    Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    ForEach(s.days, id: \.self) { day in
                        Text(Dates.parseDay(day).map { Dates.format($0, "EEEEE", model.lang) } ?? "")
                            .font(KFont.small(12)).foregroundStyle(Palette.muted)
                            .frame(maxWidth: .infinity)
                    }
                }
                ForEach(Array(players.enumerated()), id: \.element) { i, p in
                    GridRow {
                        Text(String(name(p).prefix(1)))
                            .font(KFont.text(15, model.lang, bold: true)).foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(color(i), in: Circle())
                        ForEach(Array((s.week[p] ?? []).enumerated()), id: \.offset) { _, done in
                            Circle()
                                .fill(done ? color(i) : Color.clear)
                                .overlay(Circle().stroke(done ? color(i) : Palette.muted.opacity(0.35), lineWidth: 2))
                                .frame(width: 22, height: 22)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(ar ? "\(name(p)): \((s.week[p] ?? []).filter { $0 }.count) من ٧ أيام"
                                           : "\(name(p)): \((s.week[p] ?? []).filter { $0 }.count) of 7 days")
                }
            }
        }
    }

    // MARK: 3. How often each habit

    private func habitsCard(_ players: [String], _ s: Stats.Simple) -> some View {
        card(ar ? "العادات" : "Habits") {
            if s.habits.isEmpty {
                Text(ar ? "لا تسجيلات بعد." : "Nothing logged yet.").font(KFont.text(15, model.lang)).foregroundStyle(Palette.muted)
            }
            ForEach(s.habits, id: \.name) { row in
                HStack(spacing: 10) {
                    Text(row.emoji).font(.title3)
                    Text(row.steadfast ? "صمدت" : Strings.habit(row.name, model.lang))
                        .font(KFont.text(16, model.lang, bold: true)).lineLimit(1)
                    Spacer(minLength: 8)
                    HStack(spacing: 8) {    // same order as the score above
                        ForEach(Array(players.enumerated()), id: \.element) { i, p in
                            Text("\(row.counts[p] ?? 0)")
                                .font(KFont.number(18)).monospacedDigit()
                                .foregroundStyle(.white)
                                .frame(minWidth: 34).padding(.vertical, 4)
                                .background(color(i).opacity((row.counts[p] ?? 0) == 0 ? 0.35 : 1), in: Capsule())
                                .accessibilityLabel("\(name(p)) \(row.counts[p] ?? 0)")
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Every two weeks: your own habits, with no one to compare against. All your groups together.
struct TwoWeeksCard: View {
    @Environment(AppModel.self) private var model
    let summary: Summary

    var body: some View {
        let top = max(summary.habits.map(\.count).max() ?? 1, 1)
        VStack(alignment: .leading, spacing: 12) {
            Text(model.lang.isArabic ? "أسبوعاك" : "Your two weeks")
                .font(KFont.title(24, model.lang))
            Text("\(Dates.format(Dates.parseDay(summary.start) ?? Date(), "MMMd", model.lang)) – \(Dates.format(Dates.parseDay(summary.end) ?? Date(), "MMMd", model.lang))")
                .font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 18) {
                stat("\(summary.days)/14", model.lang.isArabic ? "يومًا نشطًا" : "active days")
                stat("\(summary.longest)", model.lang.isArabic ? "أطول سلسلة" : "longest run")
                stat("\(summary.logs)", model.lang.isArabic ? "تسجيلًا" : "logs")
            }
            if summary.habits.isEmpty {
                Text(model.lang.isArabic ? "لم تسجّل عادة في هذين الأسبوعين." : "No habits logged these two weeks.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(summary.habits, id: \.name) { habit in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(Strings.habit(habit.name, model.lang)).font(KFont.text(15, model.lang, bold: true))
                        Spacer()
                        Text("\(habit.count)").font(KFont.number(20)).monospacedDigit()
                    }
                    GeometryReader { geo in
                        Capsule().fill(Colorway.of(index: 0).base)
                            .frame(width: max(8, geo.size.width * CGFloat(habit.count) / CGFloat(top)))
                    }
                    .frame(height: 8)
                    .background(Colorway.of(index: 0).tint, in: Capsule())
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 24))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(KFont.number(28))
            Text(label).font(.footnote).foregroundStyle(.secondary)
        }
    }
}

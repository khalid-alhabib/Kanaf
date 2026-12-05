import Charts
import SwiftUI

/// Numbers: two simple charts, and a math fact for those who turn them on in Settings.
struct NumbersPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    JiranBar(offersAll: true)
                    if let stats = shown {
                        panel(model.t("whos_ahead"), model.t("race_sub")) { race(stats) }
                        panel(model.t("habits_title"), model.t("habits_sub")) { habits(stats) }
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

    /// The charts on show: this group, or you against all your جيران.
    private var shown: Stats? { model.numbersAll && model.groups.count > 1 ? model.allStats : model.stats }

    /// Each person's colour: the two colourways first, then more for a third and fourth person.
    private func colors(_ s: Stats) -> [Color] {
        let more = [Color(light: 0x7A5CC7, dark: 0xB59CF2), Color(light: 0x2F6FB5, dark: 0x7FB2EA)]
        return s.players.indices.map { $0 < 2 ? Colorway.of(index: $0).base : more[min($0 - 2, more.count - 1)] }
    }

    private func panel<C: View>(_ title: String, _ sub: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(KFont.title(24, model.lang))
            Text(sub).font(.subheadline).foregroundStyle(.secondary)
            content().padding(.top, 8)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 24))
    }

    private func name(_ p: String) -> String { Strings.player(p, model.lang) }

    private func race(_ s: Stats) -> some View {
        Chart {
            ForEach(s.players, id: \.self) { p in
                ForEach(Array((s.race[p] ?? []).enumerated()), id: \.offset) { i, total in
                    if i < s.labels.count {
                        LineMark(x: .value("Day", i), y: .value("Logs", total))
                            .foregroundStyle(by: .value("Player", name(p)))
                            .interpolationMethod(.monotone)
                    }
                }
            }
        }
        .chartForegroundStyleScale(domain: s.players.map(name), range: colors(s))
        .chartLegend(position: .top, alignment: .leading)
        // Dates: every 10 days back from the last day, each centred under its own line, all in one format.
        .chartXAxis {
            AxisMarks(values: weekTicks(s)) { _ in
                AxisGridLine()
                AxisTick()
            }
        }
        // Each date written exactly under its own line (Charts' own labels drift beside it).
        .chartOverlay { proxy in
            GeometryReader { geo in
                if let plot = proxy.plotFrame.map({ geo[$0] }) {
                    ForEach(weekTicks(s), id: \.self) { i in
                        if let x = proxy.position(forX: i), let day = Dates.parseDay(s.labels[i]) {
                            Text(Dates.format(day, "d MMM", model.lang))
                                .font(KFont.small(11)).monospacedDigit().foregroundStyle(.secondary)
                                .fixedSize()
                                .position(x: plot.minX + x, y: plot.maxY + 16)
                        }
                    }
                }
            }
        }
        .padding(.bottom, 24)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine()
                AxisValueLabel().font(KFont.small(11))
            }
        }
        .chartXScale(domain: 0...max(s.labels.count - 1, 1), range: .plotDimension(padding: 22))   // room so the end dates aren't cut
        .environment(\.layoutDirection, .leftToRight)     // graphs read left to right, like all of math today
        .frame(height: 200)
    }

    /// The last day and every 10 days before it (positions in the list of days).
    private func weekTicks(_ s: Stats) -> [Int] {
        let last = s.labels.count - 1
        guard last >= 0 else { return [] }
        return Array(stride(from: last, through: 0, by: -10).reversed())   // 3 dates: room for large text
    }

    private func habits(_ s: Stats) -> some View {
        Chart {
            ForEach(s.players, id: \.self) { p in
                ForEach(Array(s.habits.names.enumerated()), id: \.offset) { i, h in
                    BarMark(x: .value("Times", s.habits.counts[p]?[i] ?? 0), y: .value("Habit", Strings.habit(h, model.lang)))
                        .foregroundStyle(by: .value("Player", name(p)))
                        .position(by: .value("Player", name(p)))
                        .cornerRadius(4)
                }
            }
        }
        .chartForegroundStyleScale(domain: s.players.map(name), range: colors(s))
        .chartLegend(position: .top, alignment: .leading)
        .environment(\.layoutDirection, .leftToRight)     // graphs read left to right, like all of math today
        .frame(height: CGFloat(max(s.habits.names.count, 1)) * 40 + 30)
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

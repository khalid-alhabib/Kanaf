import Charts
import SwiftUI

/// Numbers: two simple charts, and a math fact for those who turn them on in Settings.
struct NumbersPage: View {
    @Environment(AppModel.self) private var model
    @State private var fact = MathFacts.random()
    @AppStorage("mathFacts") private var mathFacts = false   // turned on in Settings

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    JiranBar()
                    if mathFacts { factCard }
                    if let stats = model.stats {
                        panel(model.t("whos_ahead"), model.t("race_sub")) { race(stats) }
                        panel(model.t("habits_title"), model.t("habits_sub")) { habits(stats) }
                    } else {
                        ProgressView().padding(.top, 40)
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
        .onAppear { withAnimation(.spring) { fact = MathFacts.random() } }   // a new fact every visit
    }

    private var factCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(fact.tag, systemImage: ["Data": "chart.bar.xaxis", "Stats": "chart.bar", "Lin Alg": "square.grid.3x3"][fact.tag] ?? "function")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.quaternary, in: Capsule())
                Spacer()
                Button {
                    withAnimation(.spring) { fact = MathFacts.random() }
                } label: { Image(systemName: "arrow.triangle.2.circlepath") }
                .accessibilityLabel(model.lang.isArabic ? "حقيقة أخرى" : "Another fact")
            }
            Text(model.lang.isArabic ? fact.ar : fact.en)
                .font(KFont.text(17, model.lang, bold: true))
                .fixedSize(horizontal: false, vertical: true)
                .id(fact.en)
                .transition(.push(from: .bottom))
        }
        .padding(18)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 24))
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
        .chartForegroundStyleScale(domain: s.players.map(name), range: s.players.indices.map { Colorway.of(index: $0).base })
        .chartLegend(position: .top, alignment: .leading)
        // Dates: every 7 days back from the last day, each centred under its own line, all in one format.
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
                                .font(.caption2).monospacedDigit().foregroundStyle(.secondary)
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
                AxisValueLabel().font(.caption2)
            }
        }
        .chartXScale(domain: 0...max(s.labels.count - 1, 1), range: .plotDimension(padding: 22))   // room so the end dates aren't cut
        .environment(\.layoutDirection, .leftToRight)     // graphs read left to right, like all of math today
        .frame(height: 200)
    }

    /// The last day and every 7 days before it (positions in the list of days).
    private func weekTicks(_ s: Stats) -> [Int] {
        let last = s.labels.count - 1
        guard last >= 0 else { return [] }
        return Array(stride(from: last, through: 0, by: -7).reversed())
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
        .chartForegroundStyleScale(domain: s.players.map(name), range: s.players.indices.map { Colorway.of(index: $0).base })
        .chartLegend(position: .top, alignment: .leading)
        .environment(\.layoutDirection, .leftToRight)     // graphs read left to right, like all of math today
        .frame(height: CGFloat(max(s.habits.names.count, 1)) * 40 + 30)
    }
}

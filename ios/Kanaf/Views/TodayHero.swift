import SwiftUI

// The Today page, focused: one race card (who's winning, who's logged today), one shared streak,
// one big button. Like the best habit apps: a clear focus, one tap to log, little else on screen.

/// «ضد»: both of you side by side, your scores, today's status, and a crown on whoever leads.
struct RaceHero: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let home: HomeState
    @State private var glow = false

    private var ar: Bool { model.lang.isArabic }

    var body: some View {
        let wins = Scoreboard.wins(home)
        let top = wins.max() ?? 0
        let tie = Set(wins).count <= 1
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(home.players.prefix(2).enumerated()), id: \.element.id) { i, player in
                    side(player, index: i, score: wins[safe: i] ?? 0, leads: !tie && (wins[safe: i] ?? 0) == top)
                        .frame(maxWidth: .infinity)
                    if i == 0 {
                        Text(ar ? "ضد" : "VS")
                            .font(ar ? .custom("ArefRuqaa-Bold", size: 26) : KFont.number(24))
                            .offset(y: ar ? -3 : 0)
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 50, height: 50)
                            .background(.white.opacity(0.12), in: Circle())
                            .padding(.top, 46)
                    }
                }
            }
            Text(tie ? (ar ? "تعادل: من يسجّل أولًا اليوم يتقدّم" : "Tied: whoever logs first today leads")
                     : (ar ? "نقطة لمن يسجّل أولًا في يومه" : "A point to whoever logs first in their day"))
                .font(KFont.small(13)).foregroundStyle(.white.opacity(0.7))
        }
        .padding(.vertical, 20).padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .background(Palette.inverse, in: RoundedRectangle(cornerRadius: 28))
        .onAppear { glow = true }
        .accessibilityElement(children: .combine)
    }

    private func side(_ p: PlayerSummary, index: Int, score: Int, leads: Bool) -> some View {
        let colorway = Colorway.of(index: index)
        let first = home.firstToday == p.name
        return VStack(spacing: 6) {
            ZStack(alignment: .top) {
                Text(String(Strings.player(p.name, model.lang).prefix(1)))
                    .font(KFont.text(22, model.lang, bold: true)).foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(colorway.base, in: Circle())
                    .overlay(Circle().stroke(p.doneToday ? Palette.good : .white.opacity(0.25), lineWidth: 3))
                if leads {
                    Text("👑").font(.system(size: 22)).offset(y: -20)
                        .accessibilityLabel(ar ? "متقدم" : "leading")
                }
            }
            .padding(.top, 10)
            Text(Strings.player(p.name, model.lang))
                .font(KFont.text(16, model.lang, bold: true)).foregroundStyle(.white).lineLimit(1)
            Text("\(score)")
                .font(KFont.number(60)).monospacedDigit()
                .foregroundStyle(colorway.soft)
                .shadow(color: leads ? colorway.soft.opacity(glow ? 0.9 : 0.4) : .clear, radius: leads ? (glow ? 14 : 6) : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: glow)
                .contentTransition(.numericText(value: Double(score)))
            Text(first ? (ar ? "🥇 الأول اليوم" : "🥇 First today")
                       : p.doneToday ? (ar ? "✓ سجّل اليوم" : "✓ Logged today") : (ar ? "لسّه" : "Not yet"))
                .font(KFont.small(13, bold: true))
                .foregroundStyle(p.doneToday ? Palette.inverse : .white.opacity(0.8))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(p.doneToday ? AnyShapeStyle(Color(light: 0xBDEBD3, dark: 0xBDEBD3)) : AnyShapeStyle(.white.opacity(0.12)),
                            in: Capsule())
        }
    }
}

/// The streak you share: one number for the two of you, and what today needs.
struct StreakHero: View {
    @Environment(AppModel.self) private var model
    let home: HomeState

    private var ar: Bool { model.lang.isArabic }

    var body: some View {
        let me = home.players.first { $0.name == home.me } ?? home.players.first
        let other = home.players.first { $0.name != me?.name }
        let streak = me?.streak ?? 0
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(LinearGradient(colors: [.yellow, .orange, .red], startPoint: .top, endPoint: .bottom))
                    .symbolEffect(.bounce, value: streak)
                    .opacity(streak > 0 ? 1 : 0.35)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text("\(streak)").font(KFont.number(52)).foregroundStyle(Palette.ink)
                            .contentTransition(.numericText(value: Double(streak)))
                        if me?.waiting == true {
                            Text("+1").font(KFont.number(26)).foregroundStyle(Palette.muted)
                        }
                    }
                    Text(ar ? "يوم معًا" : (streak == 1 ? "day together" : "days together"))
                        .font(KFont.text(15, model.lang, bold: true)).foregroundStyle(Palette.muted)
                }
                Spacer()
                if let n = me?.freezes, n > 0 {
                    Label("\(n)", systemImage: "snowflake").font(KFont.text(15, model.lang, bold: true)).foregroundStyle(.cyan)
                        .accessibilityLabel(ar ? "تجميد السلسلة: \(n)" : "Streak freezes: \(n)")
                }
            }
            Text(status(me, other))
                .font(KFont.text(15, model.lang)).foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if me?.missedOne == true {
                Text(ar ? "فاتك يوم؟ لا بأس، المهم ألّا يصير يومين. (فكرة من «العادات الذرية» لجيمس كلير)"
                        : "Missed a day? Fine. Just don't let it become two. (An idea from Atomic Habits by James Clear)")
                    .font(KFont.small(13)).foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 24))
    }

    /// What today needs, in one line: the streak grows only on days you both log.
    private func status(_ me: PlayerSummary?, _ other: PlayerSummary?) -> String {
        let them = other.map { Strings.player($0.name, model.lang) } ?? ""
        switch (me?.doneToday ?? false, other?.doneToday ?? false) {
        case (true, true): return ar ? "سجّلتوا الاثنين اليوم ✓ السلسلة تكبر." : "You both logged today ✓ The streak grows."
        case (true, false): return ar ? "اليوم يُحسب لما يسجّل \(them)." : "Today counts once \(them) logs."
        case (false, true): return ar ? "\(them) سجّل. دورك عشان يُحسب اليوم." : "\(them) logged. Your turn, so today counts."
        default: return ar ? "سجّلوا الاثنين اليوم عشان تكبر السلسلة." : "Both of you log today to grow the streak."
        }
    }
}

/// Nudge your جار: a hadith, a line of poetry, or your own words.
struct NudgeButton: View {
    @Environment(AppModel.self) private var model
    let partner: PlayerSummary
    let colorway: Colorway
    @State private var choosing = false
    @State private var writing = false
    @State private var text = ""

    var body: some View {
        let title = model.t("nudge", Strings.player(partner.name, model.lang))
        Button { choosing = true } label: {
            Text(title)
                .font(KFont.text(16, model.lang, bold: true))
                .foregroundStyle(colorway.text)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Palette.surface, in: Capsule())
                .overlay(Capsule().stroke(colorway.base, lineWidth: 1.5))
        }
        .buttonStyle(PressDown())
        .confirmationDialog(title, isPresented: $choosing) {
            Button(model.lang.isArabic ? "حديث شريف" : "A hadith") { Task { await model.sendNudge(hadith: true) } }
            Button(model.lang.isArabic ? "بيت شعر عشوائي" : "A random line of poetry") { Task { await model.sendNudge() } }
            Button(model.lang.isArabic ? "اكتب رسالة" : "Write a message") { writing = true }
            Button(model.t("cancel"), role: .cancel) {}
        }
        .alert(title, isPresented: $writing) {
            TextField(model.lang.isArabic ? "رسالتك" : "Your message", text: $text)
            Button(model.lang.isArabic ? "أرسل" : "Send") {
                let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
                text = ""
                Task { await model.sendNudge(words: words.isEmpty ? nil : words) }
            }
            Button(model.t("cancel"), role: .cancel) { text = "" }
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

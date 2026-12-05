import SwiftUI
import UserNotifications

// MARK: - The palm: every streak day grows it, from a date seed to a palm heavy with dates.

/// The palm's ages, in the names the Arabs gave them (لسان العرب: نوي، جثث، فسل، أشي، جبر، رقل، سحق).
enum PalmStage {
    /// (from day, Arabic, English)
    static let all: [(from: Int, ar: String, en: String)] = [
        (0, "نواة", "Date pit"), (1, "جثيثة", "Sprout from the pit"), (3, "فسيلة", "Offshoot"),
        (7, "أشاءة", "Young palm"), (14, "جبّارة", "Beyond a hand's reach"), (21, "رقلة", "Taller still"),
        (30, "سحوق", "Tall, in fruit"),
    ]
    static let full = 30
    static let source = (text: "«أول ما يُقلع من صغار النخل للغرس فهو الفسيل والوديّ… إذا فاتت النخلة يد المتناول فهي جبّارة، فإذا ارتفعت عن ذلك فهي الرقلة»",
                         by: "الأصمعي، في لسان العرب")
}

/// Once the palm bears fruit: Ibn al-Athir's order, «طلع ثم خلال ثم بلح ثم بسر ثم رطب ثم تمر».
enum FruitStage {
    static let all: [(from: Int, ar: String, en: String)] = [
        (30, "طلع", "Blossom"), (33, "خلال", "Khalal, green"), (36, "بلح", "Balah"),
        (40, "بسر", "Busr, colouring"), (45, "رطب", "Rutab, fresh"), (50, "تمر", "Tamr, ripe"),
    ]
    static let source = (text: "«أول التمر طلع ثم خلال ثم بلح ثم بسر ثم رطب ثم تمر»", by: "ابن الأثير، في لسان العرب")
    static func of(_ streak: Int) -> (from: Int, ar: String, en: String)? { all.last { streak >= $0.from } }

    /// What the fruit looks like at this stage; ripe dates take the newest kind you've unlocked.
    static func look(streak: Int, best: Int) -> DateKind {
        func k(_ id: String, _ top: UInt32, _ bottom: UInt32, _ aspect: CGFloat, _ size: CGFloat) -> DateKind {
            func c(_ h: UInt32) -> Color { Color(red: Double(h >> 16 & 0xFF) / 255, green: Double(h >> 8 & 0xFF) / 255, blue: Double(h & 0xFF) / 255) }
            return DateKind(id: id, ar: "", en: "", day: 0, top: c(top), bottom: c(bottom), split: false,
                            aspect: aspect, size: size, wrinkled: false, noteAr: "", noteEn: "")
        }
        switch of(streak)?.ar {
        case "طلع": return k("tal", 0xF5EED6, 0xE3D3A6, 0.38, 1.3)
        case "خلال": return k("khalal", 0xA9CF62, 0x76A33C, 0.72, 0.8)
        case "بلح": return k("balah", 0x8DBB4E, 0x5E8E34, 0.66, 0.95)
        case "بسر": return k("busr", 0xF5CF3A, 0xE59A1E, 0.62, 1)
        case "رطب": return .rutab
        default: return DateKind.latest(best: max(best, streak)) ?? .rutab
        }
    }
}

extension PalmStage {
    static func of(_ streak: Int) -> (from: Int, ar: String, en: String) { all.last { streak >= $0.from }! }
    static func next(_ streak: Int) -> (from: Int, ar: String, en: String)? { all.first { $0.from > streak } }
}

/// The palm drawn for a streak. Grows smoothly when the streak changes; its fronds sway gently.
struct PalmTree: View, Animatable {
    var growth: Double              // 0 = a seed, 1 = a full palm (30 days)
    var fruit: Bool
    var kind: DateKind = .rutab     // which dates hang from it
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    init(streak: Int, best: Int? = nil) {
        growth = min(Double(streak), Double(PalmStage.full)) / Double(PalmStage.full)
        fruit = streak >= PalmStage.full
        kind = FruitStage.look(streak: streak, best: best ?? streak)
    }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in draw(&context, size, t) }
        }
        .accessibilityHidden(true)
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        let W = size.width, H = size.height
        let ground = H * 0.86
        let cx = W / 2
        let sand = Color(red: 0.86, green: 0.74, blue: 0.53)
        let bark = Color(red: 0.55, green: 0.38, blue: 0.22)
        let barkDark = Color(red: 0.42, green: 0.28, blue: 0.16)
        let leaf = Color(red: 0.24, green: 0.55, blue: 0.30)
        let leafDark = Color(red: 0.16, green: 0.42, blue: 0.22)

        // Sand dune.
        ctx.fill(Path(ellipseIn: CGRect(x: W * 0.08, y: ground - 10, width: W * 0.84, height: 34)), with: .color(sand))

        // A seed: a date pit resting in the sand.
        if growth <= 0.001 {
            let pit = CGRect(x: cx - 13, y: ground - 9, width: 26, height: 14)
            ctx.fill(Path(ellipseIn: pit), with: .color(bark))
            var crease = Path(); crease.move(to: CGPoint(x: cx - 8, y: ground - 2)); crease.addLine(to: CGPoint(x: cx + 8, y: ground - 2))
            ctx.stroke(crease, with: .color(barkDark), lineWidth: 1.5)
            return
        }

        // Trunk: grows after the first few days, slightly leaning, in stacked rings.
        let trunkH = max(0, (growth - 0.12) / 0.88) * H * 0.55
        let lean = CGFloat(growth) * W * 0.04
        let crown = CGPoint(x: cx + lean, y: ground - trunkH - 4)
        if trunkH > 2 {
            let rings = max(1, Int(trunkH / 9))
            let width = 10 + CGFloat(growth) * 12
            for i in 0..<rings {
                let f0 = CGFloat(i) / CGFloat(rings), f1 = CGFloat(i + 1) / CGFloat(rings)
                let y0 = ground - trunkH * f0, y1 = ground - trunkH * f1
                let x0 = cx + lean * f0 * f0, x1 = cx + lean * f1 * f1
                let w0 = width * (1 - 0.25 * f0), w1 = width * (1 - 0.25 * f1)
                var ring = Path()
                ring.move(to: CGPoint(x: x0 - w0 / 2, y: y0))
                ring.addLine(to: CGPoint(x: x1 - w1 / 2 - 2, y: y1 + 1))
                ring.addLine(to: CGPoint(x: x1 + w1 / 2 + 2, y: y1 + 1))
                ring.addLine(to: CGPoint(x: x0 + w0 / 2, y: y0))
                ring.closeSubpath()
                ctx.fill(ring, with: .color(i % 2 == 0 ? bark : barkDark))
            }
        }

        // Fronds: more and longer as it grows; older ones droop.
        let count = min(13, 2 + Int(growth * 11))
        let length = 18 + CGFloat(growth) * H * 0.34
        for i in 0..<count {
            let f = count == 1 ? 0.5 : Double(i) / Double(count - 1)
            // From up-left round to up-right; a grown palm spreads wider and droops.
            let spread = 55 + 75 * growth
            let degrees = -90 - spread + 2 * spread * f
            let sway = sin(t * 0.9 + Double(i) * 0.7) * 3
            let angle = (degrees + sway) * .pi / 180
            let droop = CGFloat(growth) * length * 0.45 * CGFloat(abs(f - 0.5) * 2)
            let tip = CGPoint(x: crown.x + cos(angle) * length, y: crown.y + sin(angle) * length + droop)
            let control = CGPoint(x: crown.x + cos(angle) * length * 0.55, y: crown.y + sin(angle) * length * 0.55 - length * 0.18)
            var spine = Path(); spine.move(to: crown); spine.addQuadCurve(to: tip, control: control)
            ctx.stroke(spine, with: .color(leafDark), style: StrokeStyle(lineWidth: 2 + CGFloat(growth) * 1.5, lineCap: .round))
            // Leaflets along the spine.
            let steps = 6 + Int(growth * 10)
            for s in 1..<steps {
                let u = CGFloat(s) / CGFloat(steps)
                let p = quad(crown, control, tip, u)
                let d = quadSlope(crown, control, tip, u)
                let len = sqrt(d.x * d.x + d.y * d.y)
                guard len > 0 else { continue }
                let n = CGPoint(x: -d.y / len, y: d.x / len)
                let l = (1 - u) * (6 + CGFloat(growth) * 12) + 2
                for side in [-1.0, 1.0] as [CGFloat] {
                    var blade = Path()
                    blade.move(to: p)
                    blade.addLine(to: CGPoint(x: p.x + n.x * l * side + d.x / len * l * 0.6, y: p.y + n.y * l * side + d.y / len * l * 0.6 + l * 0.3))
                    ctx.stroke(blade, with: .color(leaf), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                }
            }
        }

        // Dates: amber clusters under the crown once it's a full palm.
        if fruit {
            // Clusters of the newest kind of date you've unlocked.
            let unit = max(6, H * 0.028)
            for (k, dx) in [-18.0, 16.0, -1.0].enumerated() {
                for j in 0..<7 {
                    let x = crown.x + dx + CGFloat((j % 3) - 1) * unit * 0.75
                    let y = crown.y + unit * 1.4 + CGFloat(j / 3) * unit * 0.95 + CGFloat(k) * 2
                    drawDate(&ctx, kind, centre: CGPoint(x: x, y: y), height: unit * 1.25)
                }
            }
        }
        // The heart of the crown.
        ctx.fill(Path(ellipseIn: CGRect(x: crown.x - 5, y: crown.y - 5, width: 10, height: 10)), with: .color(leafDark))
    }

    private func quad(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ u: CGFloat) -> CGPoint {
        let v = 1 - u
        return CGPoint(x: v * v * a.x + 2 * v * u * c.x + u * u * b.x, y: v * v * a.y + 2 * v * u * c.y + u * u * b.y)
    }
    private func quadSlope(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ u: CGFloat) -> CGPoint {
        CGPoint(x: 2 * (1 - u) * (c.x - a.x) + 2 * u * (b.x - c.x), y: 2 * (1 - u) * (c.y - a.y) + 2 * u * (b.y - c.y))
    }
}

/// The palm's own page: yours large, your جوار's beside it.
struct PalmPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var shown = 0          // grows from a seed up to today's streak when the page opens

    var body: some View {
        let home = model.home
        let other = home?.players.first { $0.name != home?.me }
        let streak = Palm.streak(model)
        let best = Palm.best(model)
        let stage = PalmStage.of(streak)
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    PalmTree(streak: shown, best: best)
                        .frame(height: 380)
                        .background(LinearGradient(colors: [Color(red: 0.99, green: 0.93, blue: 0.80).opacity(0.7), .clear],
                                                   startPoint: .bottom, endPoint: .top),
                                    in: RoundedRectangle(cornerRadius: 28))
                    Text(model.lang.isArabic ? stage.ar : stage.en)
                        .font(KFont.title(34, model.lang))
                    Label("\(streak)", systemImage: "flame.fill")
                        .font(.title2.bold())
                        .foregroundStyle(.orange)
                    // The next step: the palm's next age, then the fruit's next stage.
                    if let next = PalmStage.next(streak) ?? FruitStage.all.first(where: { $0.from > streak }) {
                        let left = next.from - streak
                        Text(model.lang.isArabic ? "\(left) \(left <= 10 ? "أيام" : "يومًا") حتى «\(next.ar)»"
                                                 : "\(left) days to \(next.en)")
                            .font(KFont.text(16, model.lang))
                            .foregroundStyle(.secondary)
                    } else if let fruit = FruitStage.of(streak) {
                        Text(model.lang.isArabic ? "أثمرت: \(fruit.ar)" : "In fruit: \(fruit.en)")
                            .font(KFont.text(16, model.lang)).foregroundStyle(.secondary)
                    }

                    let others = (home?.players ?? []).filter { $0.name != home?.me }
                    if others.count > 1 {
                        // A circle of more than two: everyone's palm together in one garden.
                        Garden(players: others)
                    } else if let other {
                        // One palm for the two of you: how strong the bond is, not one person's effort.
                        let name = Strings.player(other.name, model.lang)
                        VStack(spacing: 6) {
                            Label(model.lang.isArabic ? "نخلتك مع \(name)" : "Your palm with \(name)", systemImage: "person.2.fill")
                                .font(KFont.title(20, model.lang))
                            Text(model.lang.isArabic
                                 ? "لكل جارٍ نخلة. تنمو بأقصر سلسلتيكما، فلا تكبر إلا إذا ثبتّما معًا."
                                 : "Each جار has their own palm. It grows with the shorter of your two streaks, so it only grows when you both keep going.")
                                .font(KFont.text(15, model.lang)).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .kanafGlass(in: RoundedRectangle(cornerRadius: 22))
                    }

                    PalmTimeline(streak: streak)
                    DatesList(best: best)

                    VStack(spacing: 4) {
                        Text("قال رسول الله ﷺ: «إن قامت الساعة وفي يد أحدكم فسيلة، فإن استطاع ألّا تقوم حتى يغرسها فليغرسها»")
                            .font(KFont.custom("IBMPlexSansArabic-Medium", 16, .body))
                            .multilineTextAlignment(.center)
                        Text("رواه أحمد، وصححه الألباني").font(KFont.small(12)).foregroundStyle(.secondary)
                    }
                    .environment(\.layoutDirection, .rightToLeft)
                    .padding(.top, 8)
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(Palette.paper.ignoresSafeArea())
            .navigationTitle(model.lang.isArabic ? "النخلة" : "The Palm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(model.lang.isArabic ? "إغلاق" : "Close")
                }
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.easeOut(duration: 2.2)) { shown = streak }
        }
    }
}

/// The palm's ages, then its fruit's stages, with where you are now.
struct PalmTimeline: View {
    @Environment(AppModel.self) private var model
    let streak: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            row(title: model.lang.isArabic ? "أعمار النخلة" : "The Palm's ages", stages: PalmStage.all,
                current: PalmStage.of(streak).from, source: PalmStage.source)
            row(title: model.lang.isArabic ? "أطوار الثمر" : "The fruit's stages", stages: FruitStage.all,
                current: FruitStage.of(streak)?.from, source: FruitStage.source)
        }
        .padding(16)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 22))
    }

    private func row(title: String, stages: [(from: Int, ar: String, en: String)], current: Int?,
                     source: (text: String, by: String)) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(KFont.title(22, model.lang))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(Array(stages.enumerated()), id: \.offset) { i, s in
                        let reached = streak >= s.from, now = s.from == current
                        HStack(spacing: 0) {
                            if i > 0 {
                                Rectangle().fill(reached ? AyahGreen.green : Color.secondary.opacity(0.25))
                                    .frame(width: 14, height: 2)
                            }
                            VStack(spacing: 3) {
                                Circle()
                                    .fill(reached ? AyahGreen.green : Color.secondary.opacity(0.25))
                                    .frame(width: now ? 16 : 10, height: now ? 16 : 10)
                                    .overlay(Circle().stroke(AyahGreen.green.opacity(now ? 0.35 : 0), lineWidth: 6))
                                Text(s.ar).font(KFont.custom("ArefRuqaa-Bold", now ? 19 : 16))
                                    .foregroundStyle(reached ? Palette.ink : .secondary)
                                Text(model.lang.isArabic ? "\(s.from)" : s.en)
                                    .font(KFont.small(11)).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .frame(minWidth: 52)
                        }
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
            }
            .defaultScrollAnchor(.trailing)
            Text(source.text + " — " + source.by)
                .font(KFont.custom("IBMPlexSansArabic-Medium", 12, .caption))
                .foregroundStyle(.secondary)
                .environment(\.layoutDirection, .rightToLeft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// For a circle: every member's palm on one stretch of sand, each with its name and streak.
struct Garden: View {
    @Environment(AppModel.self) private var model
    let players: [PlayerSummary]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.lang.isArabic ? "الحديقة" : "The garden").font(KFont.title(24, model.lang))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(players) { p in
                        VStack(spacing: 2) {
                            PalmTree(streak: p.streak).frame(width: 96, height: 130)
                            Text(Strings.player(p.name, model.lang)).font(KFont.text(14, model.lang, bold: true))
                            Text("\(p.streak)").font(KFont.small(12)).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .padding(14)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 22))
    }
}

/// The card on Today that opens the palm page.
struct PalmCard: View {
    @Environment(AppModel.self) private var model
    #if DEBUG
    @State private var open = ProcessInfo.processInfo.environment["KANAF_PALMPAGE"] != nil
    #else
    @State private var open = false
    #endif

    var body: some View {
        let home = model.home
        let streak = Palm.streak(model)
        Button { open = true } label: {
            HStack(spacing: 14) {
                PalmTree(streak: streak, best: Palm.best(model)).frame(width: 64, height: 76)
                VStack(alignment: .leading, spacing: 2) {
                    let other = home?.players.first { $0.name != home?.me }
                    Text(other.map { model.lang.isArabic ? "نخلتك مع \(Strings.player($0.name, model.lang))" : "Your palm with \(Strings.player($0.name, model.lang))" }
                         ?? (model.lang.isArabic ? "النخلة" : "The Palm"))
                        .font(KFont.title(22, model.lang))
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(model.lang.isArabic ? PalmStage.of(streak).ar : PalmStage.of(streak).en)
                        .font(KFont.text(15, model.lang)).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.forward").font(KFont.small(13, bold: true)).foregroundStyle(.tertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .kanafGlass(in: RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .fullScreenCover(isPresented: $open) { PalmPage().kanafDirection() }
    }
}

// MARK: - Every word learned

enum AllWords {
    static let saying = Saying(text: "«الحمد لله الذي بنعمته تتم الصالحات»",
                               source: "كان النبي ﷺ يقولها إذا رأى ما يحب · رواه ابن ماجه، وحسّنه الألباني")
    private static let shownKey = "allWordsShown"

    static var finished: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.environment["KANAF_ALLDONE"] != nil { return true }
        #endif
        let total = Lisan.shared.count
        return total > 0 && Set(Learned.days).count >= total
    }
    static var shown: Bool {
        get { UserDefaults.standard.bool(forKey: shownKey) }
        set { UserDefaults.standard.set(newValue, forKey: shownKey) }
    }

    /// A notification, once, the moment the last word is learned.
    static func announce() async {
        let content = UNMutableNotificationContent()
        content.title = "أتممت كلمات لسان العرب"
        content.body = "الحمد لله الذي بنعمته تتم الصالحات"
        let request = UNNotificationRequest(identifier: "all-words", content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false))
        try? await UNUserNotificationCenter.current().add(request)
    }
}

struct AllWordsDoneView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var rise = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "book.closed.fill")
                .font(.system(size: 64))
                .foregroundStyle(AyahGreen.green)
                .symbolEffect(.bounce, value: rise)
            Text(AllWords.saying.text)
                .font(KFont.custom("ArefRuqaa-Bold", 38, .largeTitle))
                .multilineTextAlignment(.center)
                .opacity(rise ? 1 : 0)
                .offset(y: rise ? 0 : 20)
            Text(AllWords.saying.source).font(KFont.small(12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Text(model.lang.isArabic ? "تعلّمت كل كلمات كنف: \(String(Lisan.shared.count)) جذرًا من لسان العرب."
                                     : "You've learned every word in Kanaf: \(String(Lisan.shared.count)) roots from Lisan al-Arab.")
                .font(KFont.text(18, model.lang, bold: true))
                .multilineTextAlignment(.center)
            Spacer()
            Button(model.lang.isArabic ? "الحمد لله" : "Alhamdulillah") { dismiss() }
                .buttonStyle(.borderedProminent).tint(AyahGreen.green).controlSize(.large)
        }
        .padding(28)
        .environment(\.layoutDirection, .rightToLeft)
        .background(Palette.paper.ignoresSafeArea())
        .onAppear { withAnimation(.easeOut(duration: 1.2)) { rise = true } }
    }
}

/// Shows the message once, on the Words page, after the last word.
struct AllWordsDoneModifier: ViewModifier {
    @State private var show = false
    func body(content: Content) -> some View {
        content
            .task {
                guard AllWords.finished, !AllWords.shown else { return }
                AllWords.shown = true
                await AllWords.announce()
                try? await Task.sleep(for: .seconds(0.6))
                show = true
            }
            .fullScreenCover(isPresented: $show) { AllWordsDoneView().kanafDirection() }
    }
}

extension View {
    func allWordsDone() -> some View { modifier(AllWordsDoneModifier()) }
}

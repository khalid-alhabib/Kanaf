import SwiftUI

/// Famous Saudi dates, unlocked one by one as your best streak grows. Each is drawn, not a photo.
struct DateKind: Identifiable, Equatable {
    let id: String
    let ar: String
    let en: String
    let day: Int                 // best streak that unlocks it
    let top: Color               // colour toward the cap
    let bottom: Color            // colour toward the tip
    let split: Bool              // two colours with a clear line between (صقعي)
    let aspect: CGFloat          // width ÷ height
    let size: CGFloat            // 1 = an ordinary date
    let wrinkled: Bool
    let noteAr: String
    let noteEn: String

    static func == (a: DateKind, b: DateKind) -> Bool { a.id == b.id }

    private static func c(_ hex: UInt32) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// Fresh rutab follows the season: yellow in summer, black in winter, half and half between.
    static var rutab: DateKind {
        let month = Calendar.current.component(.month, from: .now)
        let summer = (6...9).contains(month), winter = [12, 1, 2].contains(month)
        let yellow = c(0xE9B93A), black = c(0x24150F)
        return DateKind(id: "rutab", ar: "رطب", en: "Rutab", day: 30,
                        top: winter ? black : yellow, bottom: summer ? c(0xD69A22) : black,
                        split: !summer && !winter, aspect: 0.62, size: 1, wrinkled: false,
                        noteAr: summer ? "رطب الصيف: أصفر." : winter ? "رطب الشتاء: أسود." : "رطب بين الموسمين: نصفه أصفر ونصفه أسود.",
                        noteEn: summer ? "Summer rutab: yellow." : winter ? "Winter rutab: black." : "Between seasons: half yellow, half black.")
    }

    static var all: [DateKind] { [
        rutab,
        DateKind(id: "maknooz", ar: "مكنوز", en: "Maknooz", day: 40, top: c(0x6A3E25), bottom: c(0x3E2216), split: false,
                 aspect: 0.8, size: 1, wrinkled: true, noteAr: "تمر يُكنز ويُرصّ ليبقى طوال العام.", noteEn: "Dates pressed and packed to last the year."),
        DateKind(id: "barhi", ar: "برحي", en: "Barhi", day: 48, top: c(0xF4D35E), bottom: c(0xE0A82E), split: false,
                 aspect: 0.95, size: 0.95, wrinkled: false, noteAr: "مستدير أصفر، يؤكل خلالًا مقرمشًا.", noteEn: "Round and yellow, eaten crunchy."),
        DateKind(id: "khalas", ar: "خلاص", en: "Khalas", day: 56, top: c(0xD08A35), bottom: c(0x9A5A1E), split: false,
                 aspect: 0.68, size: 1, wrinkled: false, noteAr: "ذهبيّ كهرماني، فخر الأحساء والخرج.", noteEn: "Amber-gold, the pride of al-Ahsa and al-Kharj."),
        DateKind(id: "sukkari", ar: "سكري", en: "Sukkari", day: 64, top: c(0xF3D891), bottom: c(0xC98E35), split: false,
                 aspect: 0.8, size: 1, wrinkled: false, noteAr: "حلو كاسمه، من القصيم.", noteEn: "As sweet as its name, from al-Qassim."),
        DateKind(id: "safawi", ar: "صفاوي", en: "Safawi", day: 72, top: c(0x3A2018), bottom: c(0x170B08), split: false,
                 aspect: 0.55, size: 1, wrinkled: true, noteAr: "أسود طويل، من المدينة.", noteEn: "Long and black, from Madinah."),
        DateKind(id: "khudri", ar: "خضري", en: "Khudri", day: 80, top: c(0x7A3524), bottom: c(0x4A1D12), split: false,
                 aspect: 0.55, size: 1, wrinkled: true, noteAr: "بنّيّ محمرّ، تمر كل بيت.", noteEn: "Reddish brown, in every home."),
        DateKind(id: "medjool", ar: "مجدول", en: "Medjool", day: 86, top: c(0x8A4527), bottom: c(0x53261A), split: false,
                 aspect: 0.66, size: 1.25, wrinkled: true, noteAr: "كبير طريّ، ملك التمور حجمًا.", noteEn: "Big and soft, the king of size."),
        DateKind(id: "segai", ar: "صقعي", en: "Segai", day: 93, top: c(0xEBC45A), bottom: c(0x2A1710), split: true,
                 aspect: 0.6, size: 1, wrinkled: false,
                 noteAr: "نصفه أصفر ونصفه أسود، وهو التمر المفضّل عند صانع كنف.",
                 noteEn: "Half yellow, half black: the favourite of Kanaf's maker."),
        DateKind(id: "ajwa", ar: "عجوة", en: "Ajwa", day: 100, top: c(0x2A1A14), bottom: c(0x0E0806), split: false,
                 aspect: 0.88, size: 0.9, wrinkled: true,
                 noteAr: "قال رسول الله ﷺ: «من تصبّح كل يوم سبع تمرات عجوة، لم يضرّه في ذلك اليوم سمّ ولا سحر» — متفق عليه",
                 noteEn: "The Prophet ﷺ said: whoever eats seven Ajwa dates each morning, no poison or magic harms him that day. (al-Bukhari and Muslim)"),
    ] }

    /// The newest kind unlocked by this best streak, or nil before 30 days.
    static func latest(best: Int) -> DateKind? { all.last { best >= $0.day } }
}

/// One date, drawn: a glossy oval with its cap, two-tone or wrinkled as the kind is.
func drawDate(_ ctx: inout GraphicsContext, _ kind: DateKind, centre: CGPoint, height: CGFloat) {
    let h = height * kind.size, w = h * kind.aspect
    let rect = CGRect(x: centre.x - w / 2, y: centre.y - h / 2, width: w, height: h)
    let body = Path(ellipseIn: rect)
    let stops: [Gradient.Stop] = kind.split
        ? [.init(color: kind.top, location: 0), .init(color: kind.top, location: 0.47),
           .init(color: kind.bottom, location: 0.56), .init(color: kind.bottom, location: 1)]
        : [.init(color: kind.top, location: 0), .init(color: kind.bottom, location: 1)]
    ctx.fill(body, with: .linearGradient(Gradient(stops: stops), startPoint: CGPoint(x: rect.midX, y: rect.minY),
                                         endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
    if kind.wrinkled {
        for k in 1...3 {
            let y = rect.minY + h * CGFloat(k) / 4
            var line = Path()
            line.move(to: CGPoint(x: rect.minX + w * 0.22, y: y))
            line.addQuadCurve(to: CGPoint(x: rect.maxX - w * 0.22, y: y + h * 0.03), control: CGPoint(x: rect.midX, y: y - h * 0.07))
            ctx.stroke(line, with: .color(.black.opacity(0.28)), lineWidth: max(0.6, h * 0.025))
        }
    }
    // Shine and cap.
    ctx.fill(Path(ellipseIn: CGRect(x: rect.minX + w * 0.2, y: rect.minY + h * 0.14, width: w * 0.22, height: h * 0.28)),
             with: .color(.white.opacity(0.32)))
    ctx.fill(Path(roundedRect: CGRect(x: rect.midX - w * 0.2, y: rect.minY - h * 0.05, width: w * 0.4, height: h * 0.11),
                  cornerRadius: h * 0.05), with: .color(Color(red: 0.78, green: 0.62, blue: 0.30)))
}

/// A little pile of three dates of one kind, for the list.
struct DatePile: View {
    let kind: DateKind
    var body: some View {
        Canvas { ctx, size in
            let h = size.height * 0.5
            drawDate(&ctx, kind, centre: CGPoint(x: size.width * 0.32, y: size.height * 0.6), height: h)
            drawDate(&ctx, kind, centre: CGPoint(x: size.width * 0.68, y: size.height * 0.6), height: h)
            drawDate(&ctx, kind, centre: CGPoint(x: size.width * 0.5, y: size.height * 0.42), height: h)
        }
        .accessibilityHidden(true)
    }
}

/// Every kind: unlocked ones in colour with a line about them, the rest locked with the day they open.
struct DatesList: View {
    @Environment(AppModel.self) private var model
    let best: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.lang.isArabic ? "التمور" : "Dates").font(KFont.title(24, model.lang))
            Text(model.lang.isArabic ? "كل نوع يُفتح بأطول سلسلة لك." : "Each kind unlocks with your longest streak.")
                .font(KFont.text(14, model.lang)).foregroundStyle(.secondary)
            ForEach(DateKind.all) { kind in
                let open = best >= kind.day
                HStack(spacing: 12) {
                    DatePile(kind: kind)
                        .frame(width: 56, height: 50)
                        .saturation(open ? 1 : 0)
                        .opacity(open ? 1 : 0.35)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.lang.isArabic ? kind.ar : kind.en).font(KFont.title(20, model.lang))
                        Text(open ? (model.lang.isArabic ? kind.noteAr : kind.noteEn)
                                  : (model.lang.isArabic ? "يُفتح عند \(kind.day) يومًا" : "Unlocks at \(kind.day) days"))
                            .font(KFont.text(14, model.lang)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if !open { Image(systemName: "lock.fill").foregroundStyle(.tertiary) }
                }
            }
        }
        .padding(16)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 22))
    }
}

/// The moment a new kind opens.
struct DateUnlockView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let kind: DateKind
    @State private var drop = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            DatePile(kind: kind)
                .frame(width: 180, height: 150)
                .scaleEffect(drop ? 1 : 0.3)
                .offset(y: drop ? 0 : -120)
                .opacity(drop ? 1 : 0)
            Text(model.lang.isArabic ? "فتحتَ تمر \(kind.ar)!" : "You unlocked \(kind.en)!")
                .font(KFont.title(34, model.lang))
            Text(model.lang.isArabic ? kind.noteAr : kind.noteEn)
                .font(kind.id == "ajwa" ? KFont.custom("IBMPlexSansArabic-Medium", 18, .body) : KFont.text(18, model.lang))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(model.lang.isArabic ? "\(kind.day) يومًا متتالية" : "\(kind.day) days in a row")
                .font(KFont.text(15, model.lang, bold: true)).foregroundStyle(.orange)
            Spacer()
            Button(model.lang.isArabic ? "الحمد لله" : "Alhamdulillah") { dismiss() }
                .buttonStyle(.borderedProminent).tint(AyahGreen.green).controlSize(.large)
        }
        .padding(28)
        .background(Palette.paper.ignoresSafeArea())
        .onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.6)) { drop = true } }
    }
}

/// Shows the unlock once for each new kind, as soon as your best streak reaches it.
struct DateUnlockModifier: ViewModifier {
    @Environment(AppModel.self) private var model
    @State private var unlocked: DateKind?
    private let key = "datesUnlockedDay"

    func body(content: Content) -> some View {
        let best = Palm.best(model)
        content
            .task(id: best) {
                guard let kind = DateKind.latest(best: best),
                      kind.day > UserDefaults.standard.integer(forKey: key) else { return }
                UserDefaults.standard.set(kind.day, forKey: key)
                try? await Task.sleep(for: .seconds(0.8))
                unlocked = kind
            }
            .fullScreenCover(item: $unlocked) { DateUnlockView(kind: $0).kanafDirection() }
    }
}

extension View {
    func dateUnlocks() -> some View { modifier(DateUnlockModifier()) }
}

/// Your streak and best, with a debug override for checking the drawings.
@MainActor
enum Palm {
    static func me(_ model: AppModel) -> PlayerSummary? { model.home?.players.first { $0.name == model.home?.me } }
    static func streak(_ model: AppModel) -> Int {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["KANAF_STREAK"].flatMap(Int.init) { return s }
        #endif
        // The palm belongs to the two of you, one per جار: it grows only as fast as the
        // shorter of your two streaks, so it shows how steady you are together.
        let players = model.home?.players ?? []
        guard let mine = me(model) else { return 0 }
        return players.count > 1 ? players.map(\.streak).min() ?? 0 : mine.streak
    }
    static func best(_ model: AppModel) -> Int {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["KANAF_STREAK"].flatMap(Int.init) { return s }
        #endif
        return me(model)?.best ?? 0
    }
}

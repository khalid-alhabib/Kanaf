import SwiftUI

/// «لمسات»: the small decisions behind Kanaf. Every line here must stay true.
enum Touches {
    static let all: [(String, String, String)] = [   // symbol, English, Arabic
        ("lock.shield", "\"Stayed clean\" stays private: your friend never sees what from, or your note.",
      "«صمود» يبقى سرًّا: لا يرى صديقك ممّ صمدت ولا ملاحظتك."),
     ("person.badge.key", "No passwords. A passkey with Face ID, kept only on this iPhone.",
      "لا كلمات سر. مفتاح مرور ببصمة الوجه، محفوظ على هذا الجوال فقط."),
     ("network.badge.shield.half.filled", "TLS 1.3 with fresh keys each time. No ads, no trackers.",
      "TLS 1.3 بمفاتيح جديدة في كل مرة. لا إعلانات ولا متتبّعات."),
     ("textformat.123", "We write 1 2 3, not ١ ٢ ٣: 0–9 are the Arabic numerals, the ones that are ours.",
      "نكتب 1 2 3 لا ١ ٢ ٣: فالأرقام 0–9 هي الأرقام العربية، أرقامنا."),
     ("pencil.and.scribble", "Titles in Ruqaa, reading text in Plex, so it's clear on a small screen.",
      "العناوين بخط الرقعة، والنصوص ببلكس لتبقى واضحة على الشاشة الصغيرة."),
     ("character.book.closed", "Every word comes from Lisan al-Arab, Ibn Manzur's dictionary (d. 1311). Rare and familiar words take turns, one a day.",
      "كل كلمة من لسان العرب لابن منظور (ت 711هـ). تتناوب الكلمات النادرة والمألوفة، كلمة كل يوم."),
     ("leaf", "Each leaf of the tree is a real word from the entry. Its type is read from its pattern (وزن).",
      "كل ورقة في الشجرة كلمة واردة في المادة، ونوعها مأخوذ من وزنها."),
     ("checkmark.shield", "Hadith from al-Bukhari and Muslim, or with a sound chain. Unknown poets say «مجهول», and stories without a sound chain say so.",
      "الأحاديث من البخاري ومسلم أو بإسناد صحيح. وما جُهل قائله كُتب «مجهول»، وما لم يصحّ سنده نُبّه عليه."),
     ("lightbulb", "Tips on habits are ideas from well-known books, retold in our own words and credited.",
      "نصائح العادات أفكار من كتب معروفة، نرويها بكلماتنا وننسبها إلى أصحابها."),
     ("leaf.arrow.triangle.circlepath", "A habit you leave gets a shoot, a dove or a shield, never a ✗: we name what you gain.",
      "العادة التي تتركها رمزها غصن أو حمامة أو درع، لا علامة ✗: نسمّي ما تكسبه."),
     ("paintpalette", "The greens of the Words page, green with white and green with grey, are inspired by Ayah, the Quran app.",
      "ألوان صفحة الكلمات، الأخضر مع الأبيض والأخضر مع الرمادي، مستوحاة من تطبيق آية للقرآن الكريم."),
     ("sun.max", "Kanaf follows your iPhone: light by day, dark by night, and your text size.",
      "كنف يتبع جوالك: فاتح نهارًا وداكن ليلًا، وبحجم الخط الذي تختاره.")
    ]
}

/// «لمسات» on whichever page they landed on this time. Tap the cloud to open them.
struct TouchesSpot: View {
    @Environment(AppModel.self) private var model
    let page: Int
    @State private var open = false
    @Namespace private var space

    var body: some View {
        if model.touchesPage == page {
            Button { open = true } label: { TouchesCloud().zoomSource("touches", space) }
                .buttonStyle(.plain)
                .padding(.top, 12)
                .sheet(isPresented: $open) {
                    NavigationStack { TouchesPage() }.zoomDestination("touches", space)
                }
        }
    }
}

/// A simple cloud that slowly changes shape and glows.
/// Made of soft circles that melt into one ("metaballs"): blurred, then cut at half opacity,
/// so wherever circles overlap they join with smooth edges. Each circle drifts and breathes on its own beat.
struct TouchesCloud: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// x, y (from the centre), radius, and each one's own speed and phase.
    private static let puffs: [(x: CGFloat, y: CGFloat, r: CGFloat, speed: Double, phase: Double)] = [
        (-52, 10, 30, 0.9, 0.0), (-18, -14, 40, 0.7, 1.3), (24, -8, 36, 0.8, 2.1),
        (56, 12, 28, 1.0, 3.4), (0, 18, 34, 0.6, 4.2), (-30, 24, 26, 1.1, 5.0), (32, 24, 26, 0.95, 0.7),
    ]

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let breathe = (sin(t * 0.8) + 1) / 2                     // 0…1, for the glow
            ZStack {
                Canvas { context, size in
                    let centre = CGPoint(x: size.width / 2, y: size.height / 2)
                    context.addFilter(.alphaThreshold(min: 0.5, color: AyahGreen.leaf))
                    context.addFilter(.blur(radius: 9))
                    context.drawLayer { layer in
                        for p in Self.puffs {
                            let dx = CGFloat(sin(t * p.speed + p.phase)) * 6
                            let dy = CGFloat(cos(t * p.speed * 0.8 + p.phase)) * 5
                            let r = p.r * (1 + 0.12 * CGFloat(sin(t * p.speed * 1.3 + p.phase)))
                            let rect = CGRect(x: centre.x + p.x + dx - r, y: centre.y + p.y + dy - r, width: r * 2, height: r * 2)
                            layer.fill(Path(ellipseIn: rect), with: .color(.black))
                        }
                    }
                }
                .shadow(color: AyahGreen.green.opacity(0.18 + 0.32 * breathe), radius: 10 + 14 * breathe)

                VStack(spacing: 2) {
                    Image(systemName: "sparkles").font(.system(size: 15, weight: .semibold))
                    Text(model.lang.isArabic ? "لمسات" : "Little touches").font(KFont.title(18, model.lang))
                }
                .foregroundStyle(AyahGreen.green)
                .offset(y: 6)
            }
        }
        .frame(width: 220, height: 130)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.lang.isArabic ? "لمسات" : "Little touches")
        .accessibilityAddTraits(.isButton)
    }
}

/// The opened cloud: each small decision, one per row.
struct TouchesPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(Touches.all, id: \.0) { item in
                Label {
                    Text(model.lang.isArabic ? item.2 : item.1).font(KFont.text(16, model.lang))
                } icon: {
                    Image(systemName: item.0).foregroundStyle(AyahGreen.green)
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle(model.lang.isArabic ? "لمسات" : "Little touches")
        .navigationBarTitleDisplayMode(.large)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(model.lang.isArabic ? "تم" : "Done") { dismiss() } } }
    }
}

extension View {
    /// iOS 18+: the cloud grows into the page (zoom). Earlier: a normal push.
    @ViewBuilder func zoomSource(_ id: String, _ space: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) { self.matchedTransitionSource(id: id, in: space) } else { self }
    }
    @ViewBuilder func zoomDestination(_ id: String, _ space: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) { self.navigationTransition(.zoom(sourceID: id, in: space)) } else { self }
    }
}

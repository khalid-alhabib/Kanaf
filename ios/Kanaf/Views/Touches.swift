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
     ("checkmark.shield", "Hadith from al-Bukhari and Muslim, or with a sahih chain. Unknown poets say «مجهول», and stories whose chain isn't sahih say so.",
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

extension Touches {
    /// One touch a day, the same all day.
    static var ofToday: (String, String, String) {
        all[(Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0) % all.count]
    }
}

extension View {
    /// On the page «لمسات» landed on this time: a tiny cloud at the bottom left, above the tab bar.
    func touchesSpot(_ page: Int) -> some View { overlay(alignment: .bottom) { TouchesSpot(page: page) } }
}

struct TouchesSpot: View {
    @Environment(AppModel.self) private var model
    let page: Int
    @State private var open = false

    var body: some View {
        if model.touchesPage == page {
            HStack {
                Button { open = true } label: { TouchesCloud() }
                    .buttonStyle(.plain)
                    .popover(isPresented: $open) {
                        TouchOfTheDay().presentationCompactAdaptation(.popover)
                    }
                Spacer()
            }
            .padding(.leading, 20)
            .padding(.bottom, 10)
            .environment(\.layoutDirection, .leftToRight)   // bottom LEFT in both languages
        }
    }
}

/// A tiny cloud, about the size of a tab icon, that slowly changes shape and glows.
/// Soft circles melt into one ("metaballs"): blurred, then cut at half opacity, so overlapping
/// circles join with smooth edges. Each drifts and breathes on its own beat.
struct TouchesCloud: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var model

    /// Drawn on a 220×130 grid, then scaled down to icon size.
    private static let puffs: [(x: CGFloat, y: CGFloat, r: CGFloat, speed: Double, phase: Double)] = [
        (-52, 10, 30, 0.9, 0.0), (-18, -14, 40, 0.7, 1.3), (24, -8, 36, 0.8, 2.1),
        (56, 12, 28, 1.0, 3.4), (0, 18, 34, 0.6, 4.2), (-30, 24, 26, 1.1, 5.0), (32, 24, 26, 0.95, 0.7),
    ]
    private let scale: CGFloat = 0.2

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let breathe = (sin(t * 0.8) + 1) / 2
            Canvas { context, size in
                let centre = CGPoint(x: size.width / 2, y: size.height / 2)
                context.addFilter(.alphaThreshold(min: 0.5, color: AyahGreen.green.opacity(0.85)))
                context.addFilter(.blur(radius: 9 * scale + 0.5))
                context.drawLayer { layer in
                    for p in Self.puffs {
                        let dx = CGFloat(sin(t * p.speed + p.phase)) * 7
                        let dy = CGFloat(cos(t * p.speed * 0.8 + p.phase)) * 6
                        let r = p.r * (1 + 0.14 * CGFloat(sin(t * p.speed * 1.3 + p.phase)))
                        let rect = CGRect(x: centre.x + (p.x + dx - r) * scale, y: centre.y + (p.y + dy - r) * scale,
                                          width: r * 2 * scale, height: r * 2 * scale)
                        layer.fill(Path(ellipseIn: rect), with: .color(.black))
                    }
                }
            }
            .shadow(color: AyahGreen.green.opacity(0.25 + 0.45 * breathe), radius: 3 + 7 * breathe)
        }
        .frame(width: 44, height: 30)
        .padding(8)                                      // a 60pt target, easy to tap
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.lang.isArabic ? "لمسة اليوم" : "Touch of the day")
        .accessibilityAddTraits(.isButton)
    }
}

/// What opens from the cloud: today's one touch.
struct TouchOfTheDay: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let item = Touches.ofToday
        VStack(alignment: .leading, spacing: 10) {
            Label(model.lang.isArabic ? "لمسة اليوم" : "Touch of the day", systemImage: "sparkles")
                .font(KFont.title(18, model.lang))
                .foregroundStyle(AyahGreen.green)
            Label {
                Text(model.lang.isArabic ? item.2 : item.1)
                    .font(KFont.text(16, model.lang))
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: item.0).foregroundStyle(AyahGreen.green)
            }
        }
        .padding(18)
        .frame(width: 300, alignment: .leading)
        .environment(\.layoutDirection, model.lang.isArabic ? .rightToLeft : .leftToRight)
    }
}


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

/// A little cloud that glows softly. Tap it to open the page of لمسات.
struct TouchesCloud: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .semibold))
                .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
            Text(model.lang.isArabic ? "لمسات" : "Little touches")
                .font(KFont.title(20, model.lang))
        }
        .foregroundStyle(AyahGreen.green)
        .offset(y: 10)                                   // sit in the cloud's body, under its bumps
        .frame(width: 210, height: 140)
        .background(
            Image(systemName: "cloud.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(LinearGradient(colors: [AyahGreen.leaf, Palette.surface], startPoint: .top, endPoint: .bottom))
                .shadow(color: AyahGreen.green.opacity(glow ? 0.45 : 0.12), radius: glow ? 22 : 8)
        )
        .padding(.vertical, 8)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { glow = true }
        }
        .accessibilityLabel(model.lang.isArabic ? "لمسات" : "Little touches")
        .accessibilityAddTraits(.isButton)
    }
}

/// The opened cloud: each small decision, one per row.
struct TouchesPage: View {
    @Environment(AppModel.self) private var model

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

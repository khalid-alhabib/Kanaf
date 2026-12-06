import SwiftUI

/// Where everything in Kanaf comes from. Same list as the website's Sources page (sources.py).
/// Old texts in the public domain are quoted; ideas from modern books are retold in our words and credited.
struct SourcesView: View {
    @Environment(AppModel.self) private var model
    private let rows: [(String, String, String, String)] = [
        ("لسان العرب", "Lisan al-Arab", "لابن منظور (ت 711هـ)، ملك عام. النسخة الرقمية من مشروع arabic_lexicons. عدا جذر «جنى»: ليس فيها، فأضفناه بأنفسنا.", "By Ibn Manzur (d. 1311), public domain. Digital text from the arabic_lexicons project. Except the root جنى: it is missing there, so we added it ourselves."),
        ("الشعر", "Poetry", "المتنبي، أبو فراس الحمداني، ما يُنسب إلى الشافعي، أبو القاسم الشابي (ت 1934): كلها ملك عام.", "al-Mutanabbi, Abu Firas, verses attributed to al-Shafi'i, Abu al-Qasim al-Shabbi (d. 1934): all public domain."),
        ("الأحاديث", "Hadith", "من الصحيحين وما صحّ إسناده، مع ذكر المصدر.", "From al-Bukhari, Muslim and other sahih chains, each with its source."),
        ("أفكار العادات", "Habit ideas", "أفكار من «العادات الذرية» لجيمس كلير، و«قوة العادة» لتشارلز دويج، و«العادات الصغيرة» لبي جي فوغ، بكلماتنا لا بكلماتهم.", "Ideas from Atomic Habits (James Clear), The Power of Habit (Charles Duhigg) and Tiny Habits (BJ Fogg), in our words, not theirs."),
        ("الخطوط", "Fonts", "Aref Ruqaa، IBM Plex Sans Arabic، Barlow Condensed، Figtree: رخصة SIL Open Font License 1.1.", "Aref Ruqaa, IBM Plex Sans Arabic, Barlow Condensed, Figtree: SIL Open Font License 1.1."),
        ("البرمجيات", "Code", "Chart.js برخصة MIT.", "Chart.js, MIT License."),
    ]

    var body: some View {
        List(rows, id: \.0) { row in
            VStack(alignment: .leading, spacing: 4) {
                Text(model.lang.isArabic ? row.0 : row.1).font(KFont.text(17, model.lang, bold: true))
                Text(model.lang.isArabic ? row.2 : row.3).font(KFont.text(15, model.lang)).foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
        .navigationTitle(model.lang.isArabic ? "المصادر" : "Sources")
    }
}

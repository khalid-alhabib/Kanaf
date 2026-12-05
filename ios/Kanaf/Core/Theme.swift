import SwiftUI
import UIKit

// MARK: - Colours: the website's palette, light and dark (dark follows the iPhone's setting)

extension Color {
    /// A colour that switches with Light / Dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

enum Palette {
    static let paper = Color(light: 0xF5F2FA, dark: 0x17151F)
    static let surface = Color(light: 0xFFFFFF, dark: 0x211E2B)
    static let ink = Color(light: 0x2E2A3D, dark: 0xECE8F4)
    static let muted = Color(light: 0x6B6680, dark: 0xA7A1B8)
    static let rule = Color(light: 0xE2DCEC, dark: 0x363144)
    static let empty = Color(light: 0xEBE6F2, dark: 0x2A2636)
    static let inverse = Color(light: 0x2E2A3D, dark: 0x0C0B11)
    static let good = Color(light: 0x2D7A3E, dark: 0x6CC77F)
    static let bad = Color(light: 0xA8324A, dark: 0xFF8FA3)
}

/// Each player's two-tone "water bottle" colourway: mint with a lilac lid, peach with a butter lid.
struct Colorway {
    let base: Color, deep: Color, tint: Color, lid: Color, soft: Color, text: Color
    let heat: [Color]   // empty, then 1, 2, 3, 4+ logs a day

    static let all: [Colorway] = [
        Colorway(base: Color(light: 0x0A8C7C, dark: 0x3CC3AD), deep: Color(light: 0x0B6F63, dark: 0x17907E),
                 tint: Color(light: 0xD9F1EA, dark: 0x142B28), lid: Color(light: 0xC9B8EF, dark: 0x6F5FA8),
                 soft: Color(hex: 0xA8E0D1), text: Color(light: 0x0B6F63, dark: 0x3CC3AD),
                 heat: [Palette.empty, Color(light: 0xC6EBE2, dark: 0x1B4640), Color(light: 0x7FD0BE, dark: 0x1F7466),
                        Color(light: 0x2AA592, dark: 0x2AA592), Color(light: 0x0B6F63, dark: 0x7FD0BE)]),
        Colorway(base: Color(hex: 0xEE8F55), deep: Color(light: 0xB9532A, dark: 0xC4622F),
                 tint: Color(light: 0xFDE5D6, dark: 0x31221B), lid: Color(light: 0xF6D77E, dark: 0x9C8236),
                 soft: Color(hex: 0xF9C3A2), text: Color(light: 0xB9532A, dark: 0xEE8F55),
                 heat: [Palette.empty, Color(light: 0xFCDCC8, dark: 0x4D2F20), Color(light: 0xF6B48A, dark: 0x80472A),
                        Color(light: 0xEE8F55, dark: 0xC4622F), Color(light: 0xB9532A, dark: 0xF6B48A)]),
    ]

    static func of(index: Int) -> Colorway { all[max(0, min(index, all.count - 1))] }
}

extension Color {
    init(hex: UInt32) { self.init(UIColor(hex: hex)) }
}

// MARK: - Fonts: the "Kanaf" type system

/// Arabic: Ruqaa for titles and short labels, Plex for sentences and data.
/// English: Barlow Condensed for titles, the iPhone's own font for text.
/// Numbers always use Barlow Condensed; the logo is always Ruqaa.
/// Greens for words and the Quran: green with white, and green with grey text.
/// Inspired by the colours of Ayah, the Quran app (credited in Settings → لمسات).
enum AyahGreen {
    static let green = Color(light: 0x1F7A55, dark: 0x4CC38A)
    static let leaf = Color(light: 0xE7F4EC, dark: 0x16352A)
    static let grey = Color(light: 0x6B7570, dark: 0xA3ADA8)
}

/// The text size chosen in Settings, on top of the iPhone's own. Observable, so every view that
/// draws text redraws the moment the bar moves, without rebuilding the app.
@Observable
final class TextScale {
    static let shared = TextScale()
    static let range: ClosedRange<Double> = 0.85...1.3
    var value: Double {
        didSet { UserDefaults.standard.set(value, forKey: "textScale") }
    }
    private init() {
        let saved = UserDefaults.standard.double(forKey: "textScale")
        value = saved == 0 ? 1 : min(max(saved, Self.range.lowerBound), Self.range.upperBound)
    }
}

enum KFont {
    private static var scale: CGFloat { CGFloat(TextScale.shared.value) }

    static func logo(_ size: CGFloat) -> Font { .custom("ArefRuqaa-Bold", fixedSize: size) }

    /// One size rule for both languages: Kanaf's text-size bar, then the iPhone's own Text Size setting.
    /// (Arabic used to follow the iPhone setting and English didn't, so they drifted apart.)
    private static func sized(_ size: CGFloat, _ style: UIFont.TextStyle) -> CGFloat {
        UIFontMetrics(forTextStyle: style).scaledValue(for: size * scale)
    }

    static func title(_ size: CGFloat, _ lang: Lang) -> Font {
        let size = sized(size, .title1)
        return lang.isArabic ? .custom("ArefRuqaa-Bold", fixedSize: size * 1.05)
                             : .custom("BarlowCondensed-ExtraBold", fixedSize: size)
    }

    static func text(_ size: CGFloat, _ lang: Lang, bold: Bool = false) -> Font {
        let size = sized(size, .body)
        return lang.isArabic ? .custom(bold ? "IBMPlexSansArabic-SemiBold" : "IBMPlexSansArabic-Medium", fixedSize: size)
                             : .system(size: size, weight: bold ? .semibold : .regular)
    }

    static func number(_ size: CGFloat) -> Font { .custom("BarlowCondensed-ExtraBold", fixedSize: size * scale) }

    /// A named font (Ruqaa, Plex) that follows both the iPhone's Text Size and Kanaf's own text size setting.
    /// (`.custom(_:size:relativeTo:)` followed only the iPhone's.)
    static func custom(_ name: String, _ size: CGFloat, _ style: Font.TextStyle = .body) -> Font {
        .custom(name, fixedSize: sized(size, uiStyle(style)))
    }

    /// How much bigger than normal text is now (iPhone Text Size × Kanaf's own), for things drawn to size.
    static var factor: CGFloat { min(sized(1, .body), 1.8) }

    /// Small print (captions, notes) that follows the same settings.
    static func small(_ size: CGFloat = 12, bold: Bool = false) -> Font {
        .system(size: sized(size, .caption1), weight: bold ? .semibold : .regular)
    }

    private static func uiStyle(_ s: Font.TextStyle) -> UIFont.TextStyle {
        switch s {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .callout: return .callout
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        default: return .body
        }
    }
}


extension View {
    /// For Arabic content only (verses, Lisan's text, Arabic words): right-aligned, right-to-left,
    /// in both languages. Everything else follows the chosen language, so English stays left-to-right
    /// and its icons point the English way.
    func arabicBlock(_ alignment: TextAlignment = .leading) -> some View {
        self.multilineTextAlignment(alignment)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
            .environment(\.layoutDirection, .rightToLeft)
    }
}

/// Sheets and full-screen covers don't always carry the app's direction with them: the «دوّن» sheet
/// came up left-to-right, its headings on the left. Every presented screen sets it again.
private struct KanafDirection: ViewModifier {
    @Environment(AppModel.self) private var model
    func body(content: Content) -> some View {
        content.environment(\.layoutDirection, model.lang.isArabic ? .rightToLeft : .leftToRight)
    }
}

extension View {
    func kanafDirection() -> some View { modifier(KanafDirection()) }
}

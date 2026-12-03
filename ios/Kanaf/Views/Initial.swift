import SwiftUI

/// The first letter of a name, centred in its circle. Ruqaa sits its letters low, so Arabic ones are lifted.
struct Initial: View {
    @Environment(AppModel.self) private var model
    let name: String
    let size: CGFloat        // the letter's size
    let circle: CGFloat      // the circle's width

    private var letter: String { String(name.prefix(1)) }
    private var isArabic: Bool { letter.unicodeScalars.first.map { (0x0600...0x06FF).contains($0.value) } ?? false }

    var body: some View {
        Text(letter)
            .font(isArabic ? .custom("ArefRuqaa-Bold", fixedSize: size * 1.05) : KFont.number(size))
            .offset(y: isArabic ? -size * 0.16 : 0)
            .foregroundStyle(.white)
            .frame(width: circle, height: circle)
    }
}

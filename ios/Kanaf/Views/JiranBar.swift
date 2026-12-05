import SwiftUI

/// «جيرانك» as a bar at the top of Today, Proof and Numbers, shown when you have more than one جار.
/// Tap a name: the pill slides to it, a light tick, and that group shows at once (from what this phone
/// last saw of it), then refreshes behind. Swiping the bar sideways scrolls it when names don't fit.
/// On Numbers it also has «الكل»: you against all your جيران at once.
struct JiranBar: View {
    @Environment(AppModel.self) private var model
    @Namespace private var pill
    var offersAll = false

    var body: some View {
        if model.groups.count > 1 {
            // As wide as the names in it; it scrolls only if they don't fit on the screen.
            ViewThatFits(in: .horizontal) {
                names.kanafGlass(in: Capsule())
                ScrollView(.horizontal, showsIndicators: false) { names }.kanafGlass(in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.group)
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.numbersAll)
        }
    }

    private var names: some View {
                HStack(spacing: 6) {
                    if offersAll { allPill }
                    ForEach(Array(model.groups.enumerated()), id: \.element.id) { index, friend in
                        let on = friend.id == model.group && !(offersAll && model.numbersAll)
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                if offersAll { model.numbersAll = false }
                                Task { await model.switchGroup(to: friend.id) }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Initial(name: friend.name, size: 15, circle: 28)
                                    .background(Colorway.of(index: 1).deep, in: Circle())
                                Text(friend.name)
                                    .font(KFont.text(15, model.lang, bold: on))
                                    .foregroundStyle(on ? Palette.ink : Palette.muted)
                                    .lineLimit(1)
                            }
                            .padding(.leading, 5).padding(.trailing, 14).padding(.vertical, 5)
                            .background {
                                if on {
                                    Capsule().fill(Palette.surface)
                                        .overlay(Capsule().stroke(Palette.rule, lineWidth: 1))
                                        .matchedGeometryEffect(id: "pill", in: pill)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(friend.name)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .id(index)
                    }
                }
                .padding(4)
    }

    /// «الكل»: everyone at once, to compare yourself with all your جيران.
    private var allPill: some View {
        let on = model.numbersAll
        return Button {
            guard !on else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { model.numbersAll = true }
            Task { await model.loadAllStats() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "person.3.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Colorway.of(index: 0).deep, in: Circle())
                Text(model.lang.isArabic ? "الكل" : "All")
                    .font(KFont.text(15, model.lang, bold: on))
                    .foregroundStyle(on ? Palette.ink : Palette.muted)
            }
            .padding(.leading, 5).padding(.trailing, 14).padding(.vertical, 5)
            .background {
                if on {
                    Capsule().fill(Palette.surface)
                        .overlay(Capsule().stroke(Palette.rule, lineWidth: 1))
                        .matchedGeometryEffect(id: "pill", in: pill)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.lang.isArabic ? "كل الجيران" : "All جيران")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

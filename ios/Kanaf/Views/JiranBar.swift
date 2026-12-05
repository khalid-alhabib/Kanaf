import SwiftUI

/// «جيرانك» as a bar at the top of Today, Proof and Numbers, shown when you have more than one جار.
/// Tap a name: the pill slides to it, a light tick, and that group shows at once (from what this phone
/// last saw of it), then refreshes behind. Swiping the bar sideways scrolls it when names don't fit.
struct JiranBar: View {
    @Environment(AppModel.self) private var model
    @Namespace private var pill

    var body: some View {
        if model.groups.count > 1 {
            // As wide as the names in it; it scrolls only if they don't fit on the screen.
            ViewThatFits(in: .horizontal) {
                names.kanafGlass(in: Capsule())
                ScrollView(.horizontal, showsIndicators: false) { names }.kanafGlass(in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.group)
        }
    }

    private var names: some View {
                HStack(spacing: 6) {
                    ForEach(Array(model.groups.enumerated()), id: \.element.id) { index, friend in
                        let on = friend.id == model.group
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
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
}

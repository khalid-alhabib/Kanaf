import SwiftUI

/// «جيرانك» as a bar at the top of Today, Proof and Numbers, shown when you have more than one جار.
/// Tap a name: the pill slides to it, a light tick, and that group shows at once (from what this phone
/// last saw of it), then refreshes behind. Or hold the pill and slide along the bar, like the tab bar:
/// the glass follows your finger, ticks on each name, and the one you let go on is chosen.
/// Swiping anywhere else on the bar scrolls it when the names don't fit.
/// On Numbers it also has «الكل»: you against all your جيران at once.
struct JiranBar: View {
    @Environment(AppModel.self) private var model
    var offersAll = false

    private static let allID = "__all__"
    @State private var frames: [String: CGRect] = [:]   // each name, in the bar's own space
    @State private var dragX: CGFloat?                  // the finger, while sliding the pill
    @State private var hovered: String?                 // the name under the finger
    @State private var contentWidth: CGFloat?           // the names' own width, so the bar hugs them

    private var selected: String? { offersAll && model.numbersAll ? Self.allID : model.group }
    private var ids: [String] { (offersAll ? [Self.allID] : []) + model.groups.map(\.id) }
    private var spring: Animation { .spring(response: 0.35, dampingFraction: 0.8) }

    var body: some View {
        if model.groups.count > 1 {
            ScrollViewReader { proxy in
                // One layout always: as wide as the names, and it scrolls only if they don't fit.
                // (Swapping between a fitting and a scrolling layout made the bar twitch.)
                ScrollView(.horizontal, showsIndicators: false) { names(proxy) }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    .frame(maxWidth: contentWidth ?? .infinity)
                    .kanafGlass(in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func names(_ proxy: ScrollViewProxy) -> some View {
        HStack(spacing: 6) {
            if offersAll {
                item(Self.allID, proxy) {
                    Image(systemName: "person.3.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Colorway.of(index: 0).deep, in: Circle())
                } title: { model.lang.isArabic ? "الكل" : "All" }
                .accessibilityLabel(model.lang.isArabic ? "كل الجيران" : "All جيران")
            }
            ForEach(model.groups) { friend in
                item(friend.id, proxy) {
                    Initial(name: friend.name, size: 15, circle: 28)
                        .background(Colorway.of(index: 1).deep, in: Circle())
                } title: { friend.name }
                .accessibilityLabel(friend.name)
            }
        }
        .padding(4)
        // The pill is placed by measured positions, which run left to right even in Arabic; drawn in
        // left-to-right space so its offset isn't mirrored onto the wrong name.
        .background {
            ZStack(alignment: .topLeading) { Color.clear; lens }
                .environment(\.layoutDirection, .leftToRight)
        }
        .coordinateSpace(name: "jiran")
        .onPreferenceChange(FramesKey.self) { frames = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
    }

    /// The glass pill under the chosen name; while sliding, it follows the finger and grows a little.
    @ViewBuilder private var lens: some View {
        if let id = hovered ?? selected, let rect = frames[id] {
            let x = dragX.map { min(max($0, rect.width / 2 + 4), (frames.values.map(\.maxX).max() ?? $0) - rect.width / 2) } ?? rect.midX
            Group {
                if #available(iOS 26.0, *) {
                    Capsule().fill(.clear).glassEffect(.regular.interactive(), in: Capsule())
                } else {
                    Capsule().fill(Palette.surface).overlay(Capsule().stroke(Palette.rule, lineWidth: 1))
                }
            }
            .frame(width: rect.width, height: rect.height)
            .scaleEffect(dragX == nil ? 1 : 1.1)
            .offset(x: x - rect.width / 2, y: rect.minY)
            // One animation for the pill: a spring when it moves to a name, a quicker one under the finger.
            .animation(dragX == nil ? spring : .interactiveSpring(response: 0.2, dampingFraction: 0.85),
                       value: [x, rect.minY, rect.width, rect.height, dragX == nil ? 0 : 1])
            .allowsHitTesting(false)
        }
    }

    private func item<Icon: View>(_ id: String, _ proxy: ScrollViewProxy, @ViewBuilder icon: () -> Icon,
                                  title: () -> String) -> some View {
        let on = (hovered ?? selected) == id
        return Button { choose(id) } label: {
            HStack(spacing: 8) {
                icon()
                Text(title())
                    .font(KFont.text(15, model.lang))   // same weight always, so no name changes width
                    .foregroundStyle(on ? Palette.ink : Palette.muted)
                    .lineLimit(1)
            }
            .padding(.leading, 5).padding(.trailing, 14).padding(.vertical, 5)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == id ? .isSelected : [])
        .background(GeometryReader { Color.clear.preference(key: FramesKey.self, value: [id: $0.frame(in: .named("jiran"))]) })
        // Only the chosen pill can be slid; swiping anywhere else scrolls the bar.
        .gesture(selected == id ? slide(proxy) : nil)
        .id(id)
    }

    private func slide(_ proxy: ScrollViewProxy) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named("jiran"))
            .onChanged { value in
                dragX = value.location.x
                let under = ids.min { abs((frames[$0]?.midX ?? .infinity) - value.location.x) < abs((frames[$1]?.midX ?? .infinity) - value.location.x) }
                if let under, under != hovered {
                    if hovered != nil { model.buzz(.selection) }
                    hovered = under
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(under) }
                }
            }
            .onEnded { _ in
                let pick = hovered
                withAnimation(spring) { dragX = nil; hovered = nil }
                if let pick { choose(pick) }
            }
    }

    private func choose(_ id: String) {
        guard id != selected else { return }
        withAnimation(spring) {
            if id == Self.allID {
                model.numbersAll = true
                Task { await model.loadAllStats() }
            } else {
                if offersAll { model.numbersAll = false }
                Task { await model.switchGroup(to: id) }
            }
        }
    }
}

private struct FramesKey: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

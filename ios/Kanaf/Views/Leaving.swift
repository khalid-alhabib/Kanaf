import SwiftUI

/// After you add a habit to quit: a dry leaf lets go and falls, and a new shoot grows in its place.
/// Different from the Quran moment (rising light): this one is about letting go.
struct LeavingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fallen = false
    @State private var grown = false
    @State private var shown = false     // fades in and out by itself (see close())

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
                .onTapGesture { close() }

            VStack(spacing: 18) {
                ZStack(alignment: .bottom) {
                    // The old habit: a dry leaf that falls away, spinning and fading.
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(Color(red: 0.62, green: 0.45, blue: 0.28))
                        .rotationEffect(.degrees(fallen ? 160 : -20))
                        .offset(x: fallen ? 46 : -18, y: fallen ? 90 : -62)
                        .opacity(fallen ? 0 : 1)
                    // The new: a green shoot rising from the ground.
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 46))
                        .foregroundStyle(AyahGreen.green)
                        .scaleEffect(grown ? 1 : 0.05, anchor: .bottom)
                        .offset(x: 8)
                    Capsule().fill(.secondary.opacity(0.3)).frame(width: 90, height: 4).offset(y: 6)
                }
                .frame(height: 120)

                Text(model.leavingHabit ?? "")
                    .font(KFont.text(17, model.lang, bold: true))
                    .foregroundStyle(.secondary)

                VStack(spacing: 4) {
                    Text(Sayings.leaving.text)
                        .font(KFont.custom("ArefRuqaa-Bold", 23, .title2))
                        .multilineTextAlignment(.center)
                    Text(Sayings.leaving.source).font(KFont.small(12)).foregroundStyle(.secondary)
                }
                .environment(\.layoutDirection, .rightToLeft)

                TipView()

                Button(model.lang.isArabic ? "بإذن الله" : "In sha Allah") { close() }
                    .buttonStyle(.borderedProminent)
                    .tint(AyahGreen.green)
            }
            .padding(24)
            .frame(maxWidth: 420)
            .kanafGlass(in: RoundedRectangle(cornerRadius: 28))
            .padding(24)
        }
        .opacity(shown ? 1 : 0)
        .allowsHitTesting(shown)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.3)) { shown = true }
            if reduceMotion { fallen = true; grown = true; return }
            withAnimation(.easeIn(duration: 1.4).delay(0.3)) { fallen = true }
            withAnimation(.spring(response: 0.7, dampingFraction: 0.55).delay(1.3)) { grown = true }
            model.buzz(.success)
        }
        // No removal transition: an animated removal of this overlay never finished, and its invisible
        // copy stayed on top of the app and took every tap (the freeze after adding a habit to quit).
        .transition(.identity)
    }

    /// Fade out first, then leave: the view is gone only once it's fully invisible.
    private func close() {
        guard shown else { return }
        withAnimation(.easeInOut(duration: 0.3)) { shown = false } completion: { model.leavingHabit = nil }
    }
}

/// Today's tip for leaving a habit, in our own words, with the book the idea comes from.
struct TipView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let tip = Sayings.todayTip
        VStack(alignment: .leading, spacing: 4) {
            Label(model.lang.isArabic ? tip.ar : tip.en, systemImage: "lightbulb")
                .font(KFont.text(15, model.lang))
                .fixedSize(horizontal: false, vertical: true)
            Text((model.lang.isArabic ? "فكرة من " : "Idea from ") + tip.book)
                .font(KFont.small(12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }
}

import SwiftUI

/// Kanaf's mission, shown once, the first time you sign in (before the tour).
struct MissionView: View {
    @Environment(AppModel.self) private var model
    @State private var shown = false

    static var seen: Bool {
        get { UserDefaults.standard.bool(forKey: "missionSeen") }
        set { UserDefaults.standard.set(newValue, forKey: "missionSeen") }
    }

    private var lines: [(icon: String, text: String)] {
        [("arrow.up.forward", model.t("mission_build")),
         ("leaf", model.t("mission_word")),
         ("link", model.t("mission_stack"))]
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Image("KanafMark")
                        .resizable().scaledToFit()
                        .frame(maxWidth: 220)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                        .accessibilityHidden(true)

                    Text(model.t("mission_title"))
                        .font(KFont.title(34, model.lang))
                        .foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity)

                    ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Image(systemName: line.icon)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(AyahGreen.green)
                                .frame(width: 28)
                            Text(line.text)
                                .font(KFont.text(17, model.lang))
                                .foregroundStyle(Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .opacity(shown ? 1 : 0)
                        .offset(y: shown ? 0 : 12)
                        .animation(.easeOut(duration: 0.5).delay(0.25 + Double(i) * 0.2), value: shown)
                    }

                    Text(model.t("mission_close"))
                        .font(KFont.title(22, model.lang))
                        .foregroundStyle(AyahGreen.green)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                        .opacity(shown ? 1 : 0)
                        .animation(.easeOut(duration: 0.5).delay(0.95), value: shown)
                }
                .padding(.horizontal, 28)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            BigButton(title: model.t("mission_start"), colorway: .of(index: 0)) {
                Self.seen = true
                model.celebrate()
                withAnimation(.easeInOut(duration: 0.35)) { model.showMission = false }
            }
            .padding(.horizontal, 24).padding(.bottom, 20)
        }
        .background(Palette.paper.ignoresSafeArea())
        .onAppear { shown = true }
    }
}

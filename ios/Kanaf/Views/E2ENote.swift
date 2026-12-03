import SwiftUI

/// Shown where you add a photo: everything is end-to-end encrypted, and «كيف؟» opens the protocol, in full.
struct E2ENote: View {
    @Environment(AppModel.self) private var model
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy) { open.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                    Text(model.t("photo_e2e")).multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    Text(model.t("e2e_how")).bold()
                    Image(systemName: "chevron.down").rotationEffect(.degrees(open ? 180 : 0))
                }
                .font(KFont.text(13, model.lang))
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: open)

            if open {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(1...6, id: \.self) { i in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(i)").monospacedDigit().foregroundStyle(.tertiary)
                            Text(model.t("e2e_step_\(i)"))
                        }
                    }
                }
                .font(KFont.text(13, model.lang))
                .foregroundStyle(.secondary)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(12)
        .background(Palette.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
    }
}

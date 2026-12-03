import SwiftUI

/// One line where you add a photo, shown only the first time; the full story lives in Settings «التشفير».
struct E2ENote: View {
    @Environment(AppModel.self) private var model
    @AppStorage("e2eNoteSeen") private var seen = false
    @State private var showing = false

    var body: some View {
        Group {
            if showing {
                Label(model.t("photo_e2e"), systemImage: "lock.fill")
                    .font(KFont.text(13, model.lang))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onAppear { if !seen { showing = true; seen = true } }
    }
}

/// Settings «التشفير»: how your notes and photos are kept to the two of you.
struct EncryptionView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                ForEach(1...6, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i)").monospacedDigit().foregroundStyle(.tertiary)
                        Text(model.t("e2e_step_\(i)")).font(KFont.text(15, model.lang))
                    }
                }
            } header: {
                Text(model.t("e2e_header"))
            }
        }
        .navigationTitle(model.t("e2e_title"))
    }
}

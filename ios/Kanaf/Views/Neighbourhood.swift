import SwiftUI

/// «جوارك»: the one person who shares Kanaf with you. Kanaf is for two, so your جوار holds one.
/// Until they join, an invite shares the sign-up page; they need the setup code you give them yourself.
struct NeighbourhoodSection: View {
    @Environment(AppModel.self) private var model
    @State private var renaming = false
    @State private var newName = ""

    var body: some View {
        if let home = model.home, let other = home.players.first(where: { $0.name != home.me }) {
            let name = Strings.player(other.name, model.lang)
            let joined = !["Guest", "ضيف"].contains(name)
            Section {
                HStack(spacing: 14) {
                    Text(String(name.prefix(1)))
                        .font(KFont.title(20, model.lang))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Colorway.of(index: home.players.firstIndex(where: { $0.name == other.name }) ?? 1).deep,
                                    in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).font(KFont.text(17, model.lang, bold: true))
                        Text(joined ? (model.lang.isArabic ? "في جوارك" : "In your Jiwar")
                                    : (model.lang.isArabic ? "لم ينضمّ بعد" : "Hasn't joined yet"))
                            .font(KFont.text(14, model.lang))
                            .foregroundStyle(.secondary)
                    }
                }
                if joined {
                    Button {
                        newName = name; renaming = true
                    } label: {
                        Label(model.t("rename"), systemImage: "pencil")
                    }
                    .alert(model.t("friend_name"), isPresented: $renaming) {
                        TextField(model.t("friend_name"), text: $newName)
                        Button(model.t("rename")) { Task { await model.renameGuest(newName) } }
                        Button(model.lang.isArabic ? "إلغاء" : "Cancel", role: .cancel) {}
                    }
                }
                if !joined {
                    ShareLink(item: Config.baseURL.appending(path: "login"),
                              message: Text(model.lang.isArabic ? "انضمّ إلى جواري في كنف: اضغط «جديد؟» واكتب رمز الإعداد الذي أعطيك إياه."
                                                                : "Join my Jiwar on Kanaf: tap “New here?” and enter the setup code I give you.")) {
                        Label(model.lang.isArabic ? "ادعُ إلى جوارك" : "Invite to your Jiwar", systemImage: "person.badge.plus")
                    }
                }
            } header: {
                Text(model.lang.isArabic ? "جوارك" : "Your Jiwar")
            }
        }
    }
}

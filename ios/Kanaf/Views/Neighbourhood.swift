import SwiftUI

/// «جيرانك»: up to 3 people, each its own group of two. Tap one to look at your group with them.
/// Invite with a code (or link) that works once, for 7 days; or type a code someone gave you.
struct NeighbourhoodSection: View {
    @Environment(AppModel.self) private var model
    @State private var renaming: HomeState.Group?
    @State private var leaving: HomeState.Group?
    @State private var newName = ""
    @State private var invite: (code: String, link: String)?
    @State private var joining = false
    @State private var code = ""

    var body: some View {
        if let home = model.home {
            Section {
                ForEach(home.groups) { friend in
                    Button {
                        Task { await model.switchGroup(to: friend.id) }
                    } label: {
                        HStack(spacing: 14) {
                            Text(String(friend.name.prefix(1)))
                                .font(KFont.title(20, model.lang))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Colorway.of(index: 1).deep, in: Circle())
                            Text(friend.name).font(KFont.text(17, model.lang, bold: true)).foregroundStyle(.primary)
                            Spacer()
                            if friend.id == home.group { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                    }
                    .swipeActions {
                        Button(model.t("partner_leave"), role: .destructive) { leaving = friend }
                        Button(model.t("rename")) { newName = friend.name; renaming = friend }
                    }
                    .contextMenu {
                        Button(model.t("rename"), systemImage: "pencil") { newName = friend.name; renaming = friend }
                        Button(model.t("partner_leave"), systemImage: "person.badge.minus", role: .destructive) { leaving = friend }
                    }
                }

                if home.groups.count < home.maxGroups {
                    if let invite {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(model.t("invite_share")).font(KFont.text(14, model.lang)).foregroundStyle(.secondary)
                            Text(invite.code).font(.system(.title3, design: .monospaced).bold()).textSelection(.enabled)
                            ShareLink(item: invite.link) { Label(model.t("invite_title"), systemImage: "square.and.arrow.up") }
                        }
                    } else {
                        Button {
                            Task { invite = await model.invite() }
                        } label: { Label(model.t("invite_make"), systemImage: "person.badge.plus") }
                    }
                    Button { code = ""; joining = true } label: { Label(model.t("invite_enter"), systemImage: "envelope.open") }
                } else {
                    Text(model.t("invite_have_partner")).font(KFont.text(14, model.lang)).foregroundStyle(.secondary)
                }
            } header: {
                Text(model.lang.isArabic ? "جيرانك" : "Your Jiwar")
            } footer: {
                if !home.groups.isEmpty { Text(model.t("nickname_hint")) }
            }
            .alert(model.t("friend_name"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField(model.t("friend_name"), text: $newName)
                Button(model.t("rename")) { if let r = renaming { Task { await model.renameGuest(newName, partner: r.id) } } }
                Button(model.lang.isArabic ? "إلغاء" : "Cancel", role: .cancel) {}
            }
            .alert(model.t("invite_enter"), isPresented: $joining) {
                TextField("ABCDE-FGHJK", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled()
                Button(model.t("invite_join")) { Task { await model.acceptInvite(code) } }
                Button(model.lang.isArabic ? "إلغاء" : "Cancel", role: .cancel) {}
            }
            .confirmationDialog(model.t("partner_leave_confirm"),
                                isPresented: Binding(get: { leaving != nil }, set: { if !$0 { leaving = nil } }),
                                titleVisibility: .visible) {
                Button(model.t("partner_leave"), role: .destructive) { if let l = leaving { Task { await model.leave(l.id) } } }
            }
        }
    }
}

/// Apple asks that you can delete your account from inside the app. It asks twice, then everything goes.
struct DeleteAccountButton: View {
    @Environment(AppModel.self) private var model
    @State private var asking = false

    var body: some View {
        Button(model.t("delete_account"), role: .destructive) { asking = true }
            .confirmationDialog(model.t("delete_account_confirm"), isPresented: $asking, titleVisibility: .visible) {
                Button(model.t("delete_account"), role: .destructive) { Task { await model.deleteAccount() } }
            }
    }
}

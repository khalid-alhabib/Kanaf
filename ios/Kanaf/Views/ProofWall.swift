import SwiftUI

struct ProofWall: View {
    @Environment(AppModel.self) private var model
    let items: [FeedItem]
    let habits: [Habit]
    var showTitle = true
    @State private var toDelete: FeedItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showTitle {
                Text(model.t("proof_wall"))
                    .font(KFont.title(28, model.lang))
                    .foregroundStyle(Palette.ink)
            }

            if items.isEmpty {
                Text(model.t("empty"))
                    .font(KFont.text(16, model.lang))
                    .foregroundStyle(Palette.muted)
            }
            ForEach(items) { item in
                ProofRow(item: item, emoji: habits.first(where: { $0.name == item.habit })?.emoji ?? "",
                         onDelete: { toDelete = item })
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .confirmationDialog(model.t("delete_confirm"), isPresented: Binding(
            get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }), titleVisibility: .visible) {
            Button(model.t("delete"), role: .destructive) {
                if let item = toDelete { Task { await model.delete(item) } }
            }
            Button(model.t("cancel"), role: .cancel) {}
        }
    }
}

struct ProofRow: View {
    @Environment(AppModel.self) private var model
    let item: FeedItem
    let emoji: String
    let onDelete: () -> Void
    @State private var image: UIImage?
    @State private var tried = false

    private var colorway: Colorway {
        .of(index: model.home?.players.firstIndex(where: { $0.name == item.player }) ?? 0)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(String(Strings.player(item.player, model.lang).prefix(1)))
                .font(model.lang.isArabic ? KFont.title(20, model.lang) : KFont.number(20))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(colorway.deep, in: Circle())
                .overlay(Circle().stroke(colorway.lid, lineWidth: 3))

            VStack(alignment: .leading, spacing: 4) {
                headline
                    .font(KFont.text(16, model.lang))
                    .foregroundStyle(Palette.ink)
                if let note = model.noteText(item), !note.isEmpty {
                    Text(note).font(KFont.text(16, model.lang)).foregroundStyle(Palette.ink)
                    if item.isPrivate {
                        Text(model.t("only_you_note")).font(KFont.text(13, model.lang)).foregroundStyle(Palette.muted)
                    }
                }
                HStack(spacing: 14) {
                    Text(Dates.when(item.createdAt, model.lang))
                        .font(KFont.text(13, model.lang)).foregroundStyle(Palette.muted)
                    if item.mine {
                        Button(model.t("delete"), action: onDelete)
                            .font(KFont.text(13, model.lang))
                            .foregroundStyle(Palette.muted)
                            .underline()
                            .frame(minHeight: 32)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if item.hasPhoto {
                Group {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else if item.sealed == true && tried {
                        // Sealed for other phones (sent before this phone joined): it stays locked here.
                        Palette.empty.overlay(Image(systemName: "lock.fill").foregroundStyle(.secondary))
                            .accessibilityLabel(model.t("photo_locked"))
                    } else {
                        Palette.empty
                    }
                }
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .task(id: model.groupKeys.count) { if image == nil { image = await model.photo(for: item) }; tried = !model.groupKeys.isEmpty }
            }
        }
        .padding(12)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 14)
                .fill(colorway.base).frame(width: 5)
        }
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Palette.rule, lineWidth: 1))
        .contextMenu {
            if item.mine { Button(model.t("delete"), systemImage: "trash", role: .destructive, action: onDelete) }
        }
    }

    private var headline: Text {
        let who = Text(Strings.player(item.player, model.lang)).bold()
        if item.isPrivate {
            return who + Text(" \(model.t("stayed_clean")) \(emoji)")
        }
        return who + Text(" \(model.t("did")) ") + Text(Strings.habit(item.habit, model.lang)).bold() + Text(" \(emoji)")
    }
}

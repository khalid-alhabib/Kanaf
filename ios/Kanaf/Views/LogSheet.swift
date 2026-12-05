import PhotosUI
import SwiftUI

struct LogSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let home: HomeState

    @State private var habit: Habit?
    @State private var note = ""
    @State private var pickedItem: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var choosingSource = false
    @State private var showCamera = false
    @State private var showLibrary = false
    @State private var cameraDenied = false
    @State private var photosDenied = false
    @State private var saving = false

    private var colorway: Colorway {
        .of(index: home.players.firstIndex(where: { $0.name == home.me }) ?? 0)
    }
    private var isPrivate: Bool { habit?.isPrivate ?? false }
    private var otherName: String {
        Strings.player(home.players.first(where: { $0.name != home.me })?.name ?? "", model.lang)
    }

    private func send(toAll: Bool) {
        guard let habit else { return }
        saving = true
        Task {
            let ok = await model.log(habit: habit, note: note, photo: isPrivate ? nil : photo, toAll: toAll)
            saving = false
            if ok { dismiss() }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    label(model.t("what_did"))
                    chips

                    label(model.t("proof"))
                    TextField(isPrivate ? model.t("private_placeholder") : model.t("proof_placeholder"),
                              text: $note, axis: .vertical)
                        .font(KFont.text(17, model.lang))
                        .lineLimit(3...6)
                        .padding(12)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.rule, lineWidth: 1.5))
                        .onChange(of: note) { _, new in if new.count > 280 { note = String(new.prefix(280)) } }

                    if isPrivate {
                        Label(model.t("leaving_log_hint"), systemImage: "leaf.fill")
                            .font(KFont.text(15, model.lang, bold: true))
                            .foregroundStyle(Palette.good)
                        Text(model.t("private_hint", otherName))
                            .font(KFont.text(14, model.lang))
                            .foregroundStyle(Palette.muted)
                        TipView()
                    } else {
                        photoPicker
                    }

                    // Who sees this log: only the جار of this group, unless you log for everyone.
                    if model.groups.count > 1 {
                        Label(model.t("log_for_one", otherName), systemImage: "lock.fill")
                            .font(KFont.text(14, model.lang))
                            .foregroundStyle(Palette.muted)
                    }
                    BigButton(title: model.t("log_it"), colorway: colorway, busy: saving) { send(toAll: false) }
                        .padding(.top, 4)
                    if model.groups.count > 1 {
                        // Update all: the same log for every جار, each sealed only for that group's phones.
                        Button { send(toAll: true) } label: {
                            Label(model.t("log_for_all", model.groups.count), systemImage: "person.3.fill")
                                .font(KFont.text(16, model.lang, bold: true))
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
                                .overlay(RoundedRectangle(cornerRadius: 16).stroke(colorway.base, lineWidth: 1.5))
                        }
                        .buttonStyle(PressDown())
                        .foregroundStyle(colorway.text)
                        .disabled(saving)
                    }
                }
                .padding(20)
            }
            .background(colorway.tint.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(model.t("cancel")) { dismiss() }
                        .font(KFont.text(16, model.lang))
                }
            }
        }
        .presentationDetents([.large])
        .onAppear { if habit == nil { habit = home.habits.first } }
        .sensoryFeedback(.selection, trigger: habit)
        .sensoryFeedback(.impact(weight: .light), trigger: photo != nil) { _, new in new }
        // Camera or Photos. The camera asks permission; Photos uses Apple's private picker, which needs none:
        // Kanaf only ever gets the one photo you choose, never your library.
        .kanafAsk($choosingSource, title: model.t("add_photo"), actions: (CameraPicker.available ? [
            AskAction(title: model.t("photo_camera")) {
                Task {
                    try? await Task.sleep(for: .milliseconds(450))     // let the question close first
                    if await CameraPicker.permission() { showCamera = true } else { cameraDenied = true; model.buzz(.warning) }
                }
            },
        ] : []) + [
            AskAction(title: model.t("photo_library")) {
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    if await PhotoAccess.permission() { showLibrary = true } else { photosDenied = true; model.buzz(.warning) }
                }
            },
        ])
        .photosPicker(isPresented: $showLibrary, selection: $pickedItem, matching: .images)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(image: $photo).ignoresSafeArea()
        }
        .alert(model.t("photos_off"), isPresented: $photosDenied) {
            Button(model.t("open_settings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button(model.lang.isArabic ? "إلغاء" : "Cancel", role: .cancel) {}
        } message: {
            Text(model.t("photos_off_body"))
        }
        .alert(model.t("camera_off"), isPresented: $cameraDenied) {
            Button(model.t("open_settings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button(model.lang.isArabic ? "إلغاء" : "Cancel", role: .cancel) {}
        } message: {
            Text(model.t("camera_off_body"))
        }
        .onChange(of: pickedItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self) { photo = UIImage(data: data) }
            }
        }
        .onChange(of: habit) { _, new in
            if new?.isPrivate == true { photo = nil; pickedItem = nil }   // never keep a photo on a private log
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(model.lang.isArabic ? KFont.title(20, model.lang) : KFont.text(15, model.lang, bold: true))
            .foregroundStyle(Palette.ink)
    }

    private var chips: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(home.habits) { item in
                let on = item == habit
                Button { habit = item } label: {
                    Text("\(item.emoji) \(Strings.habit(item.name, model.lang))")
                        .font(KFont.text(15, model.lang, bold: on))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(on ? .white : Palette.ink)
                        .background(on ? colorway.deep : Palette.surface, in: Capsule())
                        .overlay(Capsule().stroke(on ? colorway.deep : Palette.rule, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private var photoPicker: some View {
        HStack(spacing: 12) {
            Button { choosingSource = true } label: {
                HStack {
                    Image(systemName: "camera")
                    Text(photo == nil ? model.t("add_photo") : model.t("change_photo"))
                        .font(KFont.text(15, model.lang))
                }
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Palette.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.rule, style: StrokeStyle(lineWidth: 1.5, dash: [5])))
            }
            E2ENote()
            if let photo {
                Image(uiImage: photo)
                    .resizable().scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(alignment: .topTrailing) {
                        Button { self.photo = nil; pickedItem = nil } label: {
                            Image(systemName: "xmark.circle.fill").font(.system(size: 20))
                                .foregroundStyle(.white, Palette.inverse)
                        }
                        .accessibilityLabel(model.t("remove_photo"))
                        .offset(x: 8, y: -8)
                    }
            }
        }
    }
}

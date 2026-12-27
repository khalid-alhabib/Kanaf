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

    private func send(toAll: Bool) {
        guard let habit else { return }
        saving = true
        Task {
            let ok = await model.log(habit: habit, note: note, photo: isPrivate ? nil : photo, toAll: toAll)
            saving = false
            if ok { dismiss() }
        }
    }

    @State private var forAll = false
    @FocusState private var writing: Bool

    /// Simple: what you did, an optional note (with a camera button inside it), and «دوّن».
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    label(model.t("what_did"))
                    chips
                    noteField
                    if isPrivate {
                        Label(model.t("leaving_log_hint"), systemImage: "leaf.fill")
                            .font(KFont.text(14, model.lang))
                            .foregroundStyle(Palette.good)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if model.groups.count > 1 {     // the same log for every جار, each sealed for that group only
                        Button { forAll.toggle() } label: {
                            Label(model.t("log_for_all", model.groups.count), systemImage: forAll ? "checkmark.circle.fill" : "circle")
                                .font(KFont.text(15, model.lang, bold: forAll))
                                .foregroundStyle(forAll ? colorway.text : Palette.muted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(forAll ? .isSelected : [])
                    }
                    BigButton(title: model.t("log_it"), colorway: colorway, busy: saving) { send(toAll: forAll) }
                }
                .padding(20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(colorway.tint.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(model.t("cancel")) { dismiss() }
                        .font(KFont.text(16, model.lang))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .sensoryFeedback(.selection, trigger: forAll)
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

    /// One box: the note, and the camera inside it (not for a habit you're leaving: those stay private).
    private var noteField: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(isPrivate ? model.t("private_placeholder") : model.t("proof_placeholder"), text: $note, axis: .vertical)
                .font(KFont.text(17, model.lang))
                .lineLimit(1...5)
                .focused($writing)
                .frame(minHeight: 36)
                .onChange(of: note) { _, new in if new.count > 280 { note = String(new.prefix(280)) } }
            if !isPrivate {
                if let photo {
                    Image(uiImage: photo)
                        .resizable().scaledToFill()
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(alignment: .topTrailing) {
                            Button { self.photo = nil; pickedItem = nil } label: {
                                Image(systemName: "xmark.circle.fill").font(.system(size: 16))
                                    .foregroundStyle(.white, Palette.inverse)
                            }
                            .accessibilityLabel(model.t("remove_photo"))
                            .offset(x: 6, y: -6)
                        }
                } else {
                    Button { choosingSource = true } label: {
                        Image(systemName: "camera.fill").font(.system(size: 18))
                            .foregroundStyle(Palette.muted)
                            .frame(width: 36, height: 36)
                    }
                    .accessibilityLabel(model.t("add_photo"))
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .onTapGesture { writing = true }        // anywhere in the box starts writing
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.rule, lineWidth: 1))
    }
}

import SwiftUI

// MARK: - Today: the score, both players, log or nudge

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showLog = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                PageHeader(title: model.lang.isArabic ? "اليوم" : "Today")
                Text(Dates.longToday(model.lang))
                    .font(KFont.text(15, model.lang))
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let nudge = model.nudge {
                    NudgeCard(nudge: nudge) { withAnimation { model.nudge = nil } }
                }
                if let review = model.home?.review, review.show {
                    ReviewCard(review: review)
                }
                if let home = model.home {
                    Scoreboard(score: home.score)
                        .clipShape(Capsule())
                        .kanafGlass(in: Capsule())
                    // Side by side on a wide screen (an unfolded phone or iPad), stacked on a phone.
                    let layout = sizeClass == .regular
                        ? AnyLayout(HStackLayout(alignment: .top, spacing: 14))
                        : AnyLayout(VStackLayout(spacing: 14))
                    layout {
                        ForEach(Array(home.players.enumerated()), id: \.element.id) { index, player in
                            PlayerCard(player: player, colorway: .of(index: index), isMe: home.me == player.name,
                                       otherSignedIn: home.me != nil) { showLog = true }
                                .clipShape(RoundedRectangle(cornerRadius: 22))
                        }
                    }
                } else if model.isLoading {
                    ProgressView().padding(.top, 80)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.reload() }
        .sheet(isPresented: $showLog) {
            if let home = model.home { LogSheet(home: home) }
        }
    }
}

// MARK: - Proof: everything you've both logged

struct ProofPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PageHeader(title: model.t("proof_wall"))
                if let home = model.home {
                    ProofWall(items: home.feed, habits: home.habits, showTitle: false)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.reload() }
    }
}

// MARK: - Words: a word a day from لسان العرب, its challenge, and a note on eloquence

struct WordsPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if Learned.reviewDue {
                        NavigationLink {
                            QuizView(questions: Question.make(from: Learned.entries))
                        } label: {
                            Label(model.lang.isArabic ? "مراجعة الأسبوع جاهزة" : "Your weekly review is ready",
                                  systemImage: "sparkles")
                                .font(KFont.text(17, model.lang, bold: true))
                                .frame(maxWidth: .infinity, minHeight: 50)
                        }
                        .buttonStyle(.borderedProminent).tint(AyahGreen.green)
                    }
                    if let entry = Lisan.shared.today {
                        WordOfDayCard(entry: entry)
                            .onAppear { Learned.markToday() }
                    }
                    ChallengeCard()
                    SayingCard(saying: Sayings.ofToday)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle(model.lang.isArabic ? "كلمات" : "Words")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    NavigationLink { MyWordsView() } label: {
                        Label(model.lang.isArabic ? "كلماتي" : "My words", systemImage: "bookmark")
                    }
                    NavigationLink { AllRootsView() } label: {
                        Label(model.lang.isArabic ? "كل الجذور" : "Every root", systemImage: "character.book.closed")
                    }
                }
            }
        }
    }
}

/// One thing to do, or to stop, today.
struct ChallengeCard: View {
    @Environment(AppModel.self) private var model
    @State private var done = Sayings.challengeDone
    private let challenge = Sayings.challengeOfToday

    var body: some View {
        VStack(spacing: 10) {
            Text(challenge.doIt ? (model.lang.isArabic ? "افعلها اليوم" : "Do it today")
                                : (model.lang.isArabic ? "اتركها اليوم" : "Stop it today"))
                .font(KFont.title(20, model.lang)).foregroundStyle(.secondary)
            Text(model.lang.isArabic ? challenge.ar : challenge.en)
                .font(KFont.text(18, model.lang, bold: true))
                .multilineTextAlignment(.center)
            Toggle(isOn: $done) {
                Text(model.lang.isArabic ? "فعلتها" : "Done")
            }
            .toggleStyle(.button)
            .buttonStyle(.borderedProminent)
            .tint(done ? AyahGreen.green : .accentColor)
            .sensoryFeedback(.success, trigger: done) { _, new in new }
            .onChange(of: done) { _, new in
                Sayings.challengeDone = new
                if new { model.confetti += 1 }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(18)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 24))
    }
}

/// A note on eloquence, with its source.
struct SayingCard: View {
    @Environment(AppModel.self) private var model
    let saying: Saying

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.lang.isArabic ? "لمسة بيانية" : "On eloquence").font(KFont.title(20, model.lang)).foregroundStyle(.secondary)
            Text(saying.text).font(.custom("IBMPlexSansArabic-Medium", size: 17, relativeTo: .body)).arabicBlock()
            Text("— " + saying.source).font(.caption).foregroundStyle(.secondary).arabicBlock()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 24))
    }
}

// MARK: - Settings: language, reminders, how Kanaf is made, sign out

struct SettingsPage: View {
    @Environment(AppModel.self) private var model
    @State private var confirmSignOut = false

    @State private var addingHabit = false
    @State private var linkCode: String?

    /// «لمسات» — the small decisions behind Kanaf. Every line here must stay true.
    private var made: [(String, String, String)] {   // symbol, English, Arabic
        [("lock.shield", "\"Stayed clean\" stays private: your friend never sees what from, or your note.",
          "«صمود» يبقى سرًّا: لا يرى صديقك ممّ صمدت ولا ملاحظتك."),
         ("person.badge.key", "No passwords. A passkey with Face ID, kept only on this iPhone.",
          "لا كلمات سر. مفتاح مرور ببصمة الوجه، محفوظ على هذا الجوال فقط."),
         ("network.badge.shield.half.filled", "TLS 1.3 with fresh keys each time. No ads, no trackers.",
          "TLS 1.3 بمفاتيح جديدة في كل مرة. لا إعلانات ولا متتبّعات."),
         ("textformat.123", "We write 1 2 3, not ١ ٢ ٣: 0–9 are the Arabic numerals, the ones that are ours.",
          "نكتب 1 2 3 لا ١ ٢ ٣: فالأرقام 0–9 هي الأرقام العربية، أرقامنا."),
         ("pencil.and.scribble", "Titles in Ruqaa, reading text in Plex, so it's clear on a small screen.",
          "العناوين بخط الرقعة، والنصوص ببلكس لتبقى واضحة على الشاشة الصغيرة."),
         ("character.book.closed", "Every word comes from Lisan al-Arab, Ibn Manzur's dictionary (d. 1311). Rare and familiar words take turns, one a day.",
          "كل كلمة من لسان العرب لابن منظور (ت 711هـ). تتناوب الكلمات النادرة والمألوفة، كلمة كل يوم."),
         ("leaf", "Each leaf of the tree is a real word from the entry. Its type is read from its pattern (وزن).",
          "كل ورقة في الشجرة كلمة واردة في المادة، ونوعها مأخوذ من وزنها."),
         ("checkmark.shield", "Hadith only from al-Bukhari and Muslim. Unknown poets say «مجهول», and stories without a sound chain say so.",
          "الأحاديث من البخاري ومسلم فقط. وما جُهل قائله كُتب «مجهول»، وما لم يصحّ سنده نُبّه عليه."),
         ("paintpalette", "The greens of the Words page, green with white and green with grey, are inspired by Ayah, the Quran app.",
          "ألوان صفحة الكلمات، الأخضر مع الأبيض والأخضر مع الرمادي، مستوحاة من تطبيق آية للقرآن الكريم."),
         ("sun.max", "Kanaf follows your iPhone: light by day, dark by night, and your text size.",
          "كنف يتبع جوالك: فاتح نهارًا وداكن ليلًا، وبحجم الخط الذي تختاره.")]
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button(model.t("language")) { model.lang = model.lang.isArabic ? .en : .ar }
                    Button(model.t("reminders_on")) {
                        Task {
                            if await Reminders.requestPermission() { await model.reload() }
                            else if let url = URL(string: UIApplication.openSettingsURLString) {
                                await UIApplication.shared.open(url)
                            }
                        }
                    }
                }
                .font(KFont.text(17, model.lang))
                .foregroundStyle(Palette.ink)

                Section {
                    ForEach(model.home?.habits ?? []) { habit in
                        Text("\(habit.emoji)  \(Strings.habit(habit.name, model.lang))")
                            .font(KFont.text(17, model.lang))
                    }
                    .onDelete { offsets in
                        let names = offsets.compactMap { model.home?.habits[$0].name }
                        Task { for name in names { await model.changeHabit("remove", name: name) } }
                    }
                    Button { addingHabit = true } label: {
                        Label(model.lang.isArabic ? "إضافة فئة" : "Add a category", systemImage: "plus")
                    }
                } header: {
                    Text(model.lang.isArabic ? "الفئات" : "Categories")
                } footer: {
                    Text(model.lang.isArabic ? "اسحب لليسار للحذف. السجلات القديمة تبقى." : "Swipe to remove. Old logs stay.")
                }

                Section(model.lang.isArabic ? "لمسات" : "Little touches") {
                    ForEach(made, id: \.0) { item in
                        Label {
                            Text(model.lang.isArabic ? item.2 : item.1).font(KFont.text(15, model.lang))
                        } icon: {
                            Image(systemName: item.0).foregroundStyle(Colorway.of(index: 0).deep)
                        }
                    }
                }

                Section {
                    Button {
                        Task { linkCode = await model.makeLinkCode() }
                    } label: {
                        Label(model.t("link_device"), systemImage: "laptopcomputer.and.iphone")
                    }
                    .font(KFont.text(17, model.lang))
                }

                Section {
                    Button(model.t("sign_out"), role: .destructive) { confirmSignOut = true }
                        .font(KFont.text(17, model.lang))
                }
            }
            .navigationTitle(model.lang.isArabic ? "الإعدادات" : "Settings")
            .sheet(isPresented: $addingHabit) { AddHabitSheet() }
            .alert(model.t("link_title"), isPresented: Binding(get: { linkCode != nil }, set: { if !$0 { linkCode = nil } })) {
                Button("OK") { linkCode = nil }
            } message: {
                Text((linkCode ?? "") + "\n\n" + model.t("link_hint"))
            }
            .confirmationDialog(model.t("sign_out_confirm"), isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button(model.t("sign_out"), role: .destructive) { Task { await model.signOut() } }
                Button(model.t("cancel"), role: .cancel) {}
            }
        }
    }
}

struct AddHabitSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var emoji = "⭐️"
    @State private var isPrivate = false   // a habit to quit is private: the other person sees only "stayed clean"
    private let emojis = ["⭐️", "📖", "🕌", "🏋️", "🏃", "💻", "🥗", "💧", "😴", "✍️", "🧠", "🛡️"]
    /// For a habit you're leaving: what you gain, never a ✗ or 🚫.
    private let quitEmojis = ["🌱", "🕊️", "🛡️", "💪", "🌿", "☀️", "🏔️", "🔓", "✨", "🧘"]

    var body: some View {
        NavigationStack {
            Form {
                LanguageTextField(placeholder: isPrivate ? (model.lang.isArabic ? "الاسم" : "Name")   // no example for a habit to quit
                                             : (model.lang.isArabic ? "الاسم، مثل: حفظ قرآن" : "Name, e.g. Quran memorisation"),
                                  text: $name, language: model.lang.isArabic ? "ar" : "en")
                Picker(model.lang.isArabic ? "الرمز" : "Symbol", selection: $emoji) {
                    ForEach(isPrivate ? quitEmojis : emojis, id: \.self) { Text($0).tag($0) }
                }
                Picker("", selection: $isPrivate) {
                    Text(model.lang.isArabic ? "عادة أبنيها" : "Build").tag(false)
                    Text(model.lang.isArabic ? "عادة أتركها" : "Quit").tag(true)
                }
                .pickerStyle(.segmented)
                .onChange(of: isPrivate) { _, quit in emoji = quit ? "🌱" : "⭐️" }
            }
            .navigationTitle(model.lang.isArabic ? "فئة جديدة" : "New category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(model.t("cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(model.lang.isArabic ? "إضافة" : "Add") {
                        Task {
                            await model.changeHabit("add", name: name, emoji: emoji, isPrivate: isPrivate)
                            dismiss()
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// After logging Quran or hadith memorisation: a soft light, a verse and a hadith.
struct CelebrationView: View {
    @Environment(AppModel.self) private var model
    let words: (verse: Saying, hadith: Saying)
    @State private var glow = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
                .onTapGesture { model.celebration = nil }
            // Light rising from the centre.
            RadialGradient(colors: [.yellow.opacity(glow ? 0.55 : 0.1), .clear], center: .center,
                           startRadius: 10, endRadius: glow ? 420 : 120)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            VStack(spacing: 18) {
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.yellow)
                    .symbolEffect(.pulse, options: .repeating)
                ForEach([words.hadith, words.verse], id: \.self) { s in
                    VStack(spacing: 4) {
                        Text(s.text)
                            .font(.custom("ArefRuqaa-Bold", size: 24, relativeTo: .title2))
                            .multilineTextAlignment(.center)
                        Text(s.source).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Button(model.lang.isArabic ? "الحمد لله" : "Alhamdulillah") { model.celebration = nil }
                    .buttonStyle(.borderedProminent)
                    .tint(.yellow.opacity(0.9))
                    .foregroundStyle(.black)
            }
            .padding(24)
            .frame(maxWidth: 420)
            .kanafGlass(in: RoundedRectangle(cornerRadius: 28))
            .padding(24)
            .environment(\.layoutDirection, .rightToLeft)
        }
        .onAppear { withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { glow = true } }
        .transition(.opacity)
    }
}

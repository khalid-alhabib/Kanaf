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
                    PalmCard()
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
                    NavigationLink { MyWordsView() } label: {
                        HStack {
                            Label(model.lang.isArabic ? "الكلمات المتعلَّمة" : "Learned words", systemImage: "bookmark.fill")
                                .font(KFont.text(17, model.lang, bold: true))
                            Spacer()
                            Text("\(Learned.days.count)").font(.title3.bold()).contentTransition(.numericText())
                            Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundStyle(.tertiary)
                        }
                        .foregroundStyle(AyahGreen.green)
                        .padding(18)
                        .background(AyahGreen.leaf, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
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

    /// Name it for what it is: a hadith is called a hadith, a proverb a proverb.
    private var title: String {
        if saying.text.hasPrefix("قال رسول الله") { return model.lang.isArabic ? "حديث" : "Hadith" }
        if saying.source.hasPrefix("مثل") { return model.lang.isArabic ? "مثل" : "Proverb" }
        return model.lang.isArabic ? "لمسة بيانية" : "On eloquence"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(KFont.title(20, model.lang)).foregroundStyle(.secondary)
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


    @AppStorage("mathFacts") private var mathFacts = false   // for math lovers; off for everyone else

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button(model.t("language")) { model.lang = model.lang.isArabic ? .en : .ar }
                    Button(model.lang.isArabic ? "عرض الجولة مرة أخرى" : "Show the tour again") { Intro.reset() }
                    NavigationLink { SourcesView() } label: {
                        Label(model.lang.isArabic ? "المصادر" : "Sources", systemImage: "books.vertical")
                    }
                    Toggle(isOn: $mathFacts) {
                        Label(model.lang.isArabic ? "حقائق رياضية" : "Math facts", systemImage: "function")
                    }
                    .tint(AyahGreen.green)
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

                NeighbourhoodSection()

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
            #if DEBUG
            .task {
                guard ProcessInfo.processInfo.environment["KANAF_ADD"] != nil else { return }
                try? await Task.sleep(for: .seconds(1.5))
                addingHabit = true
            }
            #endif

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
    #if DEBUG
    @State private var name = ProcessInfo.processInfo.environment["KANAF_ADD"] ?? ""
    #else
    @State private var name = ""
    #endif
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

                if !isPrivate {
                    // Make it realistic: a goal small enough to keep every day.
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(Sayings.lasting.text)
                                .font(.custom("IBMPlexSansArabic-Medium", size: 16, relativeTo: .body))
                                .foregroundStyle(AyahGreen.green)
                                .environment(\.layoutDirection, .rightToLeft)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .multilineTextAlignment(.trailing)
                            Text("— " + Sayings.lasting.source)
                                .font(.caption).foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                            Label(model.lang.isArabic ? "اجعلها صغيرة تقدر عليها كل يوم، حتى في أتعب أيامك: صفحة لا جزء، ودقيقتان لا ساعة."
                                                      : "Make it small enough to do every day, even on your hardest day: a page, not a chapter; two minutes, not an hour.",
                                  systemImage: "lightbulb")
                                .font(KFont.text(15, model.lang))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)     // drag down to put the keyboard away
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
        .presentationDetents([.large])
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

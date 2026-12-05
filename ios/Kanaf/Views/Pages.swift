import SwiftUI

// MARK: - Today: the score, both players, log or nudge

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                PageHeader(title: model.lang.isArabic ? "اليوم" : "Today")
                JiranBar()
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
                    Scoreboard(score: home.players.map { $0.wins ?? 0 }, first: home.firstToday ?? Scoreboard.firstToday(home))   // the race to log first   // the streak race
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
                                       otherSignedIn: home.me != nil) { model.showLog = true }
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
        .refreshable { await model.refreshAll() }
        .sheet(isPresented: Binding(get: { model.showLog }, set: { model.showLog = $0 })) {
            if let home = model.home { LogSheet(home: home).kanafDirection() }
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
                JiranBar()
                if let home = model.home {
                    ProofWall(items: home.feed, habits: home.habits, showTitle: false)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.refreshAll() }
    }
}

// MARK: - Words: a word a day from لسان العرب, its challenge, and a note on eloquence

struct WordsPage: View {
    @Environment(AppModel.self) private var model
    @State private var testing = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 16) {
                    if Learned.reviewDue {
                        NavigationLink {
                            QuizView(questions: Question.make(from: Learned.entries))
                        } label: {
                            // Skipped: it waits, and says so, until you do it.
                            let waiting = Learned.reviewPendingDays
                            let ar = model.lang.isArabic
                            Label(waiting == 0 ? (ar ? "مراجعة الأسبوع جاهزة" : "Your weekly review is ready")
                                               : (ar ? "مراجعة معلّقة منذ \(waiting) \(waiting == 1 ? "يوم" : waiting <= 10 ? "أيام" : "يومًا")"
                                                     : "Review pending for \(waiting) day\(waiting == 1 ? "" : "s")"),
                                  systemImage: waiting == 0 ? "sparkles" : "clock.badge.exclamationmark")
                                .font(KFont.text(17, model.lang, bold: true))
                                .frame(maxWidth: .infinity, minHeight: 50)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Learned.reviewPendingDays == 0 ? AyahGreen.green : .orange)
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
                            Text("\(Learned.days.count)").font(KFont.small(20, bold: true)).contentTransition(.numericText())
                            Image(systemName: "chevron.forward").font(KFont.small(13, bold: true)).foregroundStyle(.tertiary)
                        }
                        .foregroundStyle(AyahGreen.green)
                        .padding(18)
                        .background(AyahGreen.leaf, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                    ChallengeCard()
                    SayingCard(saying: Sayings.ofToday)
                    // اختبار: the words you've learned so far, any time.
                    BigButton(title: model.lang.isArabic ? "اختبار" : "Test", colorway: .of(index: 0)) {
                        if Learned.entries.isEmpty {
                            model.message = model.lang.isArabic ? "افتح كلمة اليوم أولًا، ثم اختبر نفسك." : "Open today's word first, then test yourself."
                            model.buzz(.warning)
                        } else {
                            testing = true
                        }
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            #if DEBUG
            .task {   // testing only: KANAF_SCROLL jumps to the explanation
                if ProcessInfo.processInfo.environment["KANAF_SCROLL"] != nil {
                    try? await Task.sleep(for: .seconds(2)); withAnimation { reader.scrollTo("meaning", anchor: .top) }
                }
            }
            #endif
            }
            .navigationTitle(model.lang.isArabic ? "كلمات" : "Words")
            .navigationDestination(isPresented: $testing) { QuizView(questions: Question.make(from: Learned.entries)) }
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
            .onChange(of: done) { _, new in
                if new { model.buzz(.success) }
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
            HStack {
                Text(title).font(KFont.title(20, model.lang)).foregroundStyle(.secondary)
                Spacer()
                // Share the text as it is, with its source, from Kanaf.
                ShareLink(item: "\(saying.text)\n— \(saying.source)\n\n" + (model.lang.isArabic ? "من تطبيق كنف" : "From Kanaf")) {
                    Label(model.lang.isArabic ? "مشاركة" : "Share", systemImage: "square.and.arrow.up")
                        .font(KFont.text(14, model.lang, bold: true))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(AyahGreen.leaf, in: Capsule())
                }
                .tint(AyahGreen.green)
                .simultaneousGesture(TapGesture().onEnded { model.buzz(.selection) })
            }
            Text(saying.text).font(KFont.custom("IBMPlexSansArabic-Medium", 17, .body)).arabicBlock()
            Text("— " + saying.source).font(KFont.small(12)).foregroundStyle(.secondary).arabicBlock()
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



    /// حجم الخط: a small A, a bar, a large A. Text everywhere follows as you slide.
    private struct TextSizeBar: View {
        @Environment(AppModel.self) private var model
        @Bindable private var scale = TextScale.shared
        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                Text(model.lang.isArabic ? "حجم الخط" : "Text size").font(KFont.text(15, model.lang))
                HStack(spacing: 12) {
                    Image(systemName: "textformat.size.smaller").foregroundStyle(.secondary)
                    Slider(value: $scale.value, in: TextScale.range, step: 0.05).tint(AyahGreen.green)
                        .sensoryFeedback(.selection, trigger: scale.value)
                    Image(systemName: "textformat.size.larger").foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(model.lang.isArabic ? "حجم الخط" : "Text size")
            }
            .padding(.vertical, 4)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button(model.t("language")) { model.lang = model.lang.isArabic ? .en : .ar }
                    Button(model.lang.isArabic ? "عرض الجولة مرة أخرى" : "Show the tour again") { Intro.reset(); model.showTour = true }
                    NavigationLink { EncryptionView() } label: {
                        Label(model.t("e2e_title"), systemImage: "lock.shield")
                    }
                    NavigationLink { SourcesView() } label: {
                        Label(model.lang.isArabic ? "المصادر" : "Sources", systemImage: "books.vertical")
                    }
                    TextSizeBar()
                    Picker(selection: Binding(get: { model.theme }, set: { model.theme = $0 })) {
                        ForEach(AppModel.Theme.allCases, id: \.self) { mode in
                            Text(model.t("theme_\(mode.rawValue)")).tag(mode)
                        }
                    } label: {
                        Label(model.t("theme"), systemImage: "circle.lefthalf.filled")
                    }
                    Button(model.t("reminders_on")) {
                        Task {
                            if await Reminders.requestPermission() { await model.reload(); model.message = model.t("reminders_set") }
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
                        // Take the rows out right away, as the list expects (waiting for the server crashed it),
                        // then tell the server. If it refuses, the next reload puts them back.
                        let names = offsets.compactMap { model.home?.habits[$0].name }
                        model.home?.habits.remove(atOffsets: offsets)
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
                    DeleteAccountButton().font(KFont.text(17, model.lang))
                }
            }
            .refreshable { await model.refreshAll() }
            .navigationTitle(model.lang.isArabic ? "الإعدادات" : "Settings")
            .sheet(isPresented: $addingHabit) { AddHabitSheet().kanafDirection() }
            .sheet(item: Binding(get: { model.checkingSafety }, set: { model.checkingSafety = $0 })) { friend in
                SafetyNumberView(partner: friend).kanafDirection()
            }
            #if DEBUG
            .task {
                if ProcessInfo.processInfo.environment["KANAF_ASK"] != nil { try? await Task.sleep(for: .seconds(1.5)); confirmSignOut = true }
                if ProcessInfo.processInfo.environment["KANAF_TOAST"] != nil { try? await Task.sleep(for: .seconds(1.5)); model.message = model.t("deleted"); model.buzz(.success) }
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
            .kanafAsk($confirmSignOut, title: model.t("sign_out_confirm"), actions: [
                AskAction(title: model.t("sign_out"), destructive: true) { Task { await model.signOut() } },
            ])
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
    private var sacredQuit: Bool { Sayings.leavesFaith(name, leaving: isPrivate) }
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

                if sacredQuit {
                    // The Quran and hadith can't be a habit to leave.
                    Label(model.t("habit_sacred"), systemImage: "book.closed")
                        .font(KFont.text(15, model.lang, bold: true))
                        .foregroundStyle(AyahGreen.green)
                }

                if !isPrivate {
                    // Make it realistic: a goal small enough to keep every day.
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(Sayings.lasting.text)
                                .font(KFont.custom("IBMPlexSansArabic-Medium", 16, .body))
                                .foregroundStyle(AyahGreen.green)
                                .environment(\.layoutDirection, .rightToLeft)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .multilineTextAlignment(.trailing)
                            Text("— " + Sayings.lasting.source)
                                .font(KFont.small(12)).foregroundStyle(.secondary)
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
                        // Close straight away; the habit saves in the background (no waiting on the network).
                        let (n, e, p) = (name, emoji, isPrivate)
                        dismiss()
                        Task { await model.changeHabit("add", name: n, emoji: e, isPrivate: p) }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || sacredQuit)
                }
            }
        }
        .presentationDetents([.large])
    }
}

/// After adding or logging Quran or hadith: a light moment. A soft glow rises, the verse and hadith
/// fade in, and it all fades away by itself. No dark screen, no button; a tap closes it sooner.
struct CelebrationView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let words: (verse: Saying, hadith: Saying)
    @State private var shown = false
    @State private var twinkle = false
    private var light: Sayings.Light { Sayings.light(of: words) }
    private static let dawn = Color(red: 0.98, green: 0.62, blue: 0.32)
    private static let night = Color(red: 0.10, green: 0.12, blue: 0.32)

    private var glow: Color {
        switch light { case .quran: .yellow; case .prayer: Self.dawn; case .fasting: .indigo }
    }

    /// The light behind the card.
    @ViewBuilder private var sky: some View {
        switch light {
        case .quran:     // warm light from above
            RadialGradient(colors: [Color.yellow.opacity(shown ? 0.32 : 0), .clear], center: .top,
                           startRadius: 0, endRadius: shown ? 520 : 80)
        case .prayer:    // dawn rising from the horizon
            LinearGradient(colors: [.clear, Self.dawn.opacity(shown ? 0.30 : 0), Color.yellow.opacity(shown ? 0.22 : 0)],
                           startPoint: .top, endPoint: .bottom)
        case .fasting:   // night falls, the crescent appears
            LinearGradient(colors: [Self.night.opacity(shown ? 0.55 : 0), .clear], startPoint: .top, endPoint: .bottom)
        }
    }

    /// The small picture at the top of the card.
    @ViewBuilder private var mark: some View {
        switch light {
        case .quran:
            Image(systemName: "sun.max.fill")
                .font(.system(size: 34))
                .foregroundStyle(.yellow.gradient)
                .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
        case .prayer:    // the sun at the horizon, then five lights, one for each prayer
            VStack(spacing: 8) {
                Image(systemName: "sun.horizon.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(Self.dawn.gradient)
                    .offset(y: shown ? 0 : 14)
                    .animation(.easeOut(duration: 1.4), value: shown)
                HStack(spacing: 9) {
                    ForEach(0..<5) { i in
                        Circle().fill(Self.dawn.gradient).frame(width: 7, height: 7)
                            .opacity(shown ? 1 : 0.15)
                            .scaleEffect(shown ? 1 : 0.5)
                            .animation(.easeOut(duration: 0.5).delay(0.5 + Double(i) * 0.35), value: shown)
                    }
                }
            }
        case .fasting:   // a crescent with stars that twinkle
            ZStack {
                Image(systemName: "moon.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(Color.yellow.gradient)
                    .rotationEffect(.degrees(-20))
                    .opacity(shown ? 1 : 0)
                    .scaleEffect(shown ? 1 : 0.7)
                ForEach(Array([(-34.0, -10.0, 0.0), (30.0, -16.0, 0.5), (38.0, 14.0, 1.0), (-28.0, 18.0, 0.8)].enumerated()), id: \.offset) { _, star in
                    Image(systemName: "sparkle")
                        .font(.system(size: 9))
                        .foregroundStyle(.yellow)
                        .offset(x: star.0, y: star.1)
                        .opacity(shown ? (twinkle ? 1 : 0.25) : 0)
                        .animation(.easeInOut(duration: 1.6).repeatForever().delay(star.2), value: twinkle)
                }
            }
            .frame(height: 44)
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            sky.ignoresSafeArea()
            VStack(spacing: 14) {
                mark
                ForEach(Array([words.verse, words.hadith].enumerated()), id: \.offset) { i, s in
                    VStack(spacing: 3) {
                        Text(s.text)
                            .font(KFont.custom("ArefRuqaa-Bold", 21, .title3))
                            .multilineTextAlignment(.center)
                        Text(s.source).font(KFont.small(11)).foregroundStyle(.secondary)
                    }
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown ? 0 : 12)
                    .animation(.easeOut(duration: 0.9).delay(0.3 + Double(i) * 0.5), value: shown)
                }
            }
            .padding(22)
            .frame(maxWidth: 400)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 26))
            .shadow(color: glow.opacity(0.25), radius: 20)
            .padding(.horizontal, 20)
            .padding(.top, 70)
            .environment(\.layoutDirection, .rightToLeft)
        }
        .contentShape(Rectangle())
        .onTapGesture { model.celebration = nil }
        .accessibilityAddTraits(.isButton)
        .task {
            withAnimation(.easeOut(duration: 1.2)) { shown = true }
            if !reduceMotion { withAnimation(.easeInOut(duration: 1.6).repeatForever()) { twinkle = true } }
            try? await Task.sleep(for: .seconds(6))
            model.celebration = nil                       // fades away by itself
        }
        .transition(.opacity)
    }
}

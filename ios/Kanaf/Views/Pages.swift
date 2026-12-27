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
                    // Focused: who's winning, the streak you share (tap it for the palm), one big button.
                    RaceHero(home: home)
                    StreakHero(home: home)
                    let mine = home.players.firstIndex { $0.name == home.me }
                    if let mine {
                        BigButton(title: model.t("log_it"), colorway: .of(index: mine)) { model.showLog = true }
                    }
                    if let mine, let i = home.players.indices.first(where: { $0 != mine }), !home.players[i].doneToday {
                        NudgeButton(partner: home.players[i], colorway: .of(index: i))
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
        .refreshable { await Task { await model.refreshAll() }.value }   // its own task: a redraw can't cancel it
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
        .refreshable { await Task { await model.refreshAll() }.value }   // its own task: a redraw can't cancel it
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
    @State private var confirmReset = false

    @State private var addingHabit = false
    @State private var newHabit: NewHabit?      // filled by the sheet, saved once it has closed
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

                if model.group != nil {
                    Section {
                        Button(role: .destructive) { confirmReset = true } label: {
                            Label(model.lang.isArabic ? "تصفير عداد «ضد»" : "Reset the vs counter",
                                  systemImage: "arrow.counterclockwise")
                        }
                        .font(KFont.text(17, model.lang))
                    } footer: {
                        Text(model.lang.isArabic ? "يرجع السباق صفر لصفر لكما الاثنين، ويصل جارك تنبيه. السلسلة لا تتأثر."
                                                 : "The race goes back to 0 – 0 for you both, and your جار is told. The streak stays.")
                    }
                }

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
            .refreshable { await Task { await model.refreshAll() }.value }   // its own task: a redraw can't cancel it
            .navigationTitle(model.lang.isArabic ? "الإعدادات" : "Settings")
            // The habit is saved only once the sheet has fully closed. Adding one to quit opens the
            // "leaving" moment over the whole app; opening it while this sheet was still sliding away
            // left the app sure a sheet was open, so nothing else would open (the "freeze").
            .sheet(isPresented: $addingHabit, onDismiss: {
                guard let new = newHabit else { return }
                newHabit = nil
                model.finishAddingHabit(new)        // shows at once; it has been saving since Add was tapped
            }) { AddHabitSheet(added: $newHabit).kanafDirection() }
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
            .kanafAsk($confirmReset, title: model.lang.isArabic ? "تصفير العداد؟ يرجع صفر لصفر لكما الاثنين." : "Reset the counter to 0 – 0 for you both?", actions: [
                AskAction(title: model.lang.isArabic ? "تصفير" : "Reset", destructive: true) { Task { await model.resetRace() } },
            ])
            .kanafAsk($confirmSignOut, title: model.t("sign_out_confirm"), actions: [
                AskAction(title: model.t("sign_out"), destructive: true) { Task { await model.signOut() } },
            ])
        }
    }
}

/// A habit typed in the add sheet, waiting for the sheet to close before it's saved.
struct NewHabit { let name: String; let emoji: String; let isPrivate: Bool }

struct AddHabitSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Binding var added: NewHabit?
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
                        // Close straight away; the habit saves once the sheet has closed (see SettingsPage).
                        let new = NewHabit(name: name.trimmingCharacters(in: .whitespaces), emoji: emoji, isPrivate: isPrivate)
                        model.startAddingHabit(new)        // the save starts now, while the sheet closes
                        added = new
                        dismiss()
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
    private static let sand = Color(red: 0.80, green: 0.62, blue: 0.40)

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

/// Tapping one of a few roots (see Sayings.moment): a light moment in the same
/// style as `CelebrationView`, each with its own picture and light. It fades away by itself; a tap closes it sooner.
struct RootMomentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let moment: RootMoment
    @State private var shown = false
    @State private var pulse = false          // drives the repeating part of each picture
    @State private var blink = false

    private static let gold = Color(red: 0.96, green: 0.76, blue: 0.30)
    private static let rose = Color(red: 0.93, green: 0.42, blue: 0.52)
    private static let sky = Color(red: 0.35, green: 0.62, blue: 0.90)
    private static let night = Color(red: 0.10, green: 0.12, blue: 0.32)
    private static let sand = Color(red: 0.80, green: 0.62, blue: 0.40)

    private var glow: Color {
        switch moment.look {
        case .prophet, .harvest: AyahGreen.green
        case .eternity, .height: Self.sky
        case .tenderness: Self.rose
        case .glory, .generosity, .fullMoon: Self.gold
        case .mercy: Self.sky
        case .gaze: Color.orange
        case .victory, .last: Self.gold
        case .building: Self.sand
        case .peace, .mending, .footsteps: AyahGreen.green
        case .dividing: Self.gold
        case .erasing, .gathering, .repentance: Self.gold
        case .sending, .prophethood, .lamp, .seal, .calling: Self.gold
        case .witness, .servant, .reminder, .unlettered: AyahGreen.green
        case .gladTidings: Color.orange
        case .warning: Self.rose
        case .wrapped, .cloaked: Self.night
        case .compassion: Self.rose
        }
    }

    /// The light behind the card.
    @ViewBuilder private var backdrop: some View {
        switch moment.look {
        case .prophet:       // green and gold light rising from below
            LinearGradient(colors: [.clear, Self.gold.opacity(shown ? 0.22 : 0), AyahGreen.green.opacity(shown ? 0.32 : 0)],
                           startPoint: .top, endPoint: .bottom)
        case .eternity:      // a calm light that has no edge
            RadialGradient(colors: [Self.sky.opacity(shown ? 0.28 : 0), .clear], center: .center,
                           startRadius: 0, endRadius: shown ? 700 : 60)
        case .tenderness:    // warmth gathering around the card
            RadialGradient(colors: [Self.rose.opacity(shown ? 0.26 : 0), .clear], center: .top,
                           startRadius: 0, endRadius: shown ? 480 : 60)
        case .height:        // light from the top, where things rise to
            LinearGradient(colors: [Self.sky.opacity(shown ? 0.32 : 0), .clear], startPoint: .top, endPoint: .bottom)
        case .harvest:       // a garden's green
            LinearGradient(colors: [AyahGreen.green.opacity(shown ? 0.25 : 0), .clear], startPoint: .bottom, endPoint: .top)
        case .glory:         // gold radiating from above
            RadialGradient(colors: [Self.gold.opacity(shown ? 0.38 : 0), .clear], center: .top,
                           startRadius: 0, endRadius: shown ? 600 : 60)
        case .mercy:         // rain light first, then the earth turns green
            LinearGradient(colors: [Self.sky.opacity(shown ? 0.28 : 0), .clear,
                                    AyahGreen.green.opacity(pulse ? 0.30 : 0)],
                           startPoint: .top, endPoint: .bottom)
        case .generosity:    // light spreading down over everything, like a cover
            LinearGradient(colors: [Self.gold.opacity(0.36), Self.gold.opacity(0.14)], startPoint: .top, endPoint: .bottom)
                .scaleEffect(x: 1, y: shown ? 1 : 0, anchor: .top)
        case .gaze:          // a horizon glowing far away
            LinearGradient(colors: [.clear, .orange.opacity(shown ? 0.18 : 0), Self.gold.opacity(shown ? 0.30 : 0)],
                           startPoint: .top, endPoint: .bottom)
        case .fullMoon:      // night falls for the moon
            LinearGradient(colors: [Self.night.opacity(shown ? 0.55 : 0), .clear], startPoint: .top, endPoint: .bottom)
        case .victory:       // gold rising from below, like a win
            RadialGradient(colors: [Self.gold.opacity(shown ? 0.34 : 0), .clear], center: .bottom,
                           startRadius: 0, endRadius: shown ? 650 : 60)
        case .building:      // warm earth, built up from the ground
            LinearGradient(colors: [.clear, Self.sand.opacity(shown ? 0.30 : 0)], startPoint: .top, endPoint: .bottom)
        case .peace:         // a calm sky over green
            LinearGradient(colors: [Self.sky.opacity(shown ? 0.22 : 0), .clear, AyahGreen.green.opacity(shown ? 0.18 : 0)],
                           startPoint: .top, endPoint: .bottom)
        case .mending:       // green spreading from the middle, where the halves meet
            RadialGradient(colors: [AyahGreen.green.opacity(shown ? 0.26 : 0), .clear], center: .top,
                           startRadius: 0, endRadius: shown ? 520 : 40)
        case .erasing:       // the dark clears away and light is left
            ZStack {
                LinearGradient(colors: [Self.night.opacity(shown ? 0 : 0.6), Self.night.opacity(shown ? 0 : 0.3)],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Self.gold.opacity(shown ? 0.30 : 0), .clear], center: .top,
                               startRadius: 0, endRadius: shown ? 600 : 40)
            }
        case .gathering:     // light drawn in toward one place
            RadialGradient(colors: [.clear, Self.gold.opacity(shown ? 0.24 : 0)], center: .top,
                           startRadius: shown ? 40 : 500, endRadius: 700)
        case .last:          // a long line of light, brightest at its end
            LinearGradient(colors: [Self.gold.opacity(shown ? 0.32 : 0), .clear], startPoint: .leading, endPoint: .trailing)
        case .footsteps:     // a path of green
            LinearGradient(colors: [AyahGreen.green.opacity(shown ? 0.22 : 0), .clear], startPoint: .bottom, endPoint: .top)
        case .repentance:    // light coming in through an open door
            LinearGradient(colors: [Self.gold.opacity(shown ? 0.34 : 0), .clear], startPoint: .topTrailing, endPoint: .bottomLeading)
        case .dividing:      // dark on one side, light on the other: truth set apart from falsehood
            LinearGradient(stops: [.init(color: Self.night.opacity(shown ? 0.45 : 0), location: 0),
                                   .init(color: Self.night.opacity(shown ? 0.30 : 0), location: 0.5),
                                   .init(color: Self.gold.opacity(shown ? 0.30 : 0), location: 0.5),
                                   .init(color: Self.gold.opacity(shown ? 0.20 : 0), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        case .sending:       // light going out from the middle to every side: the message reaching people
            RadialGradient(colors: [.clear, Self.gold.opacity(shown ? 0.28 : 0), .clear], center: .top,
                           startRadius: shown ? 160 : 0, endRadius: shown ? 720 : 80)
        case .prophethood:   // a high light from above
            LinearGradient(colors: [Self.gold.opacity(shown ? 0.34 : 0), AyahGreen.green.opacity(shown ? 0.12 : 0), .clear],
                           startPoint: .top, endPoint: .bottom)
        case .witness:       // a steady, even light
            RadialGradient(colors: [AyahGreen.green.opacity(shown ? 0.24 : 0), .clear], center: .center,
                           startRadius: 0, endRadius: shown ? 620 : 60)
        case .gladTidings:   // a warm sunrise, for good news
            LinearGradient(colors: [.clear, Color.orange.opacity(shown ? 0.20 : 0), Self.gold.opacity(shown ? 0.30 : 0)],
                           startPoint: .top, endPoint: .bottom)
        case .warning:       // a soft, slow pulse of red
            RadialGradient(colors: [Self.rose.opacity(pulse ? 0.26 : 0.10), .clear], center: .top,
                           startRadius: 0, endRadius: shown ? 560 : 60)
        case .calling:       // light reaching outward, again and again
            RadialGradient(colors: [Self.gold.opacity(pulse ? 0.30 : 0.12), .clear], center: .top,
                           startRadius: 0, endRadius: pulse ? 700 : 260)
        case .lamp:          // the room lit by a lamp
            RadialGradient(colors: [Self.gold.opacity(shown ? 0.40 : 0), .orange.opacity(shown ? 0.10 : 0), .clear], center: .top,
                           startRadius: 0, endRadius: shown ? 640 : 30)
        case .servant:       // a quiet, humble light from the ground
            LinearGradient(colors: [.clear, AyahGreen.green.opacity(shown ? 0.24 : 0)], startPoint: .top, endPoint: .bottom)
        case .wrapped:       // the night, for «قم الليل»
            LinearGradient(colors: [Self.night.opacity(shown ? 0.60 : 0), Self.night.opacity(shown ? 0.20 : 0)],
                           startPoint: .top, endPoint: .bottom)
        case .cloaked:       // night lifting: «قم فأنذر»
            LinearGradient(colors: [Self.night.opacity(shown ? 0.10 : 0.6), Self.gold.opacity(shown ? 0.22 : 0)],
                           startPoint: .top, endPoint: .bottom)
        case .seal:          // gold, sealing the line of prophets
            RadialGradient(colors: [Self.gold.opacity(shown ? 0.32 : 0), .clear], center: .top,
                           startRadius: 0, endRadius: shown ? 560 : 40)
        case .unlettered, .reminder:
            LinearGradient(colors: [AyahGreen.green.opacity(shown ? 0.24 : 0), .clear], startPoint: .top, endPoint: .bottom)
        case .compassion:    // warmth all round
            RadialGradient(colors: [Self.rose.opacity(shown ? 0.22 : 0), Self.gold.opacity(shown ? 0.10 : 0), .clear],
                           center: .center, startRadius: 0, endRadius: shown ? 640 : 60)
        }
    }

    /// The small picture at the top of the card.
    @ViewBuilder private var mark: some View {
        switch moment.look {
        case .eternity:      // ∞, with rings going out without end
            ZStack {
                ForEach(0..<3) { i in
                    Circle().stroke(Self.sky.opacity(0.6), lineWidth: 1.5).frame(width: 44, height: 44)
                        .scaleEffect(pulse ? 2.2 : 0.6).opacity(pulse ? 0 : 0.9)
                        .animation(reduceMotion ? nil : .easeOut(duration: 2.4).repeatForever(autoreverses: false)
                                    .delay(Double(i) * 0.8), value: pulse)
                }
                Image(systemName: "infinity")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Self.sky.gradient)
                    .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
            }
            .frame(height: 64)
        case .tenderness:    // a heart beating softly
            Image(systemName: "heart.fill")
                .font(.system(size: 34))
                .foregroundStyle(Self.rose.gradient)
                .scaleEffect(pulse ? 1.12 : 0.94)
                .shadow(color: Self.rose.opacity(0.5), radius: pulse ? 14 : 4)
                .frame(height: 48)
        case .height:        // lights drifting up to a high peak
            ZStack {
                Image(systemName: "mountain.2.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(Self.sky.gradient)
                ForEach(Array([-30.0, -12.0, 8.0, 26.0].enumerated()), id: \.offset) { i, x in
                    Circle().fill(Self.sky).frame(width: 5, height: 5)
                        .offset(x: x, y: pulse ? -38 : 22)
                        .opacity(pulse ? 0 : 0.9)
                        .animation(reduceMotion ? nil : .easeOut(duration: 2).repeatForever(autoreverses: false)
                                    .delay(Double(i) * 0.45), value: pulse)
                }
            }
            .frame(height: 64)
        case .harvest:       // fruit coming down gently from a branch
            ZStack(alignment: .top) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(AyahGreen.green.gradient)
                    .rotationEffect(.degrees(-30))
                ForEach(Array([-22.0, 0.0, 22.0].enumerated()), id: \.offset) { i, x in
                    Circle().fill(Color.orange.gradient).frame(width: 10, height: 10)
                        .offset(x: x, y: pulse ? 44 : 14)
                        .opacity(pulse ? 0 : 1)
                        .animation(reduceMotion ? nil : .easeIn(duration: 1.8).repeatForever(autoreverses: false)
                                    .delay(0.4 + Double(i) * 0.5), value: pulse)
                }
            }
            .frame(height: 64)
        case .mercy:         // rain falling softly
            ZStack {
                Image(systemName: "cloud.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(Self.sky.gradient)
                    .offset(y: -12)
                ForEach(Array([-20.0, -6.0, 8.0, 22.0].enumerated()), id: \.offset) { i, x in
                    Image(systemName: "drop.fill").font(.system(size: 8)).foregroundStyle(Self.sky)
                        .offset(x: x, y: pulse ? 34 : 6)
                        .opacity(pulse ? 0 : 1)
                        .animation(reduceMotion ? nil : .easeIn(duration: 1.1).repeatForever(autoreverses: false)
                                    .delay(Double(i) * 0.28), value: pulse)
                }
            }
            .frame(height: 64)
        case .gaze:          // an eye looking long at a far light, blinking slowly
            VStack(spacing: 6) {
                Image(systemName: "eye.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Color.orange.gradient)
                    .scaleEffect(x: 1, y: blink ? 0.12 : 1)
                Capsule().fill(LinearGradient(colors: [.clear, Self.gold, .clear], startPoint: .leading, endPoint: .trailing))
                    .frame(width: shown ? 120 : 10, height: 3)
            }
            .frame(height: 54)
        case .fullMoon:      // a crescent that fills into a full moon
            ZStack {
                Circle().fill(Self.gold.opacity(0.35)).frame(width: 54, height: 54).blur(radius: 10)
                    .opacity(shown ? 1 : 0)
                Circle().fill(Color.yellow.gradient).frame(width: 40, height: 40)
                    .mask {
                        Rectangle().overlay {
                            Circle().frame(width: 40, height: 40).offset(x: shown ? 46 : 12)
                                .blendMode(.destinationOut)
                        }
                        .compositingGroup()
                    }
            }
            .frame(height: 60)
        case .building:      // bricks laid row on row, from the ground up
            VStack(spacing: 3) {
                ForEach(0..<4) { row in
                    HStack(spacing: 3) {
                        ForEach(0..<(row + 1), id: \.self) { _ in     // widest row on the ground
                            RoundedRectangle(cornerRadius: 2).fill(Self.sand.gradient).frame(width: 16, height: 9)
                        }
                    }
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown ? 0 : -10)
                    .animation(.spring(response: 0.4, dampingFraction: 0.6).delay(0.2 + Double(3 - row) * 0.3), value: shown)
                }
            }
            .frame(height: 52)
        case .mending:       // two halves come together and make one heart
            ZStack {
                Image(systemName: "heart.fill")
                    .mask(HStack(spacing: 0) { Rectangle(); Color.clear })
                    .offset(x: shown ? 0 : -14).rotationEffect(.degrees(shown ? 0 : -12))
                Image(systemName: "heart.fill")
                    .mask(HStack(spacing: 0) { Color.clear; Rectangle() })
                    .offset(x: shown ? 0 : 14).rotationEffect(.degrees(shown ? 0 : 12))
            }
            .font(.system(size: 36))
            .foregroundStyle(AyahGreen.green.gradient)
            .shadow(color: AyahGreen.green.opacity(shown ? 0.5 : 0), radius: 10)
            .environment(\.layoutDirection, .leftToRight)
            .frame(width: 60, height: 48)
        case .erasing:       // a dark blot wiped away, light left in its place
            ZStack {
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(Self.gold.gradient)
                    .opacity(shown ? 1 : 0)
                Circle().fill(Self.night).frame(width: 46, height: 46)
                    .scaleEffect(shown ? 0.01 : 1)
                    .opacity(shown ? 0 : 1)
            }
            .frame(height: 52)
        case .gathering:     // lights from every side drawn to one place
            ZStack {
                ForEach(0..<10) { i in
                    let angle = Double(i) / 10 * 2 * .pi
                    let r: CGFloat = shown ? 8 : 40
                    Circle().fill(Self.gold).frame(width: 6, height: 6)
                        .offset(x: cos(angle) * r, y: sin(angle) * r)
                        .opacity(shown ? 0.9 : 0.4)
                        .animation(.easeInOut(duration: 1.6).delay(Double(i) * 0.06), value: shown)
                }
                Circle().fill(Self.gold.gradient).frame(width: 14, height: 14)
                    .shadow(color: Self.gold, radius: pulse ? 12 : 3)
            }
            .frame(height: 90)
        case .last:          // a line of lights; the last one shines brightest
            HStack(spacing: 9) {
                ForEach(0..<6) { i in
                    let isLast = i == 5
                    Circle().fill(Self.gold.gradient)
                        .frame(width: isLast ? 18 : 8, height: isLast ? 18 : 8)
                        .shadow(color: isLast ? Self.gold : .clear, radius: pulse ? 12 : 4)
                        .opacity(shown ? (isLast ? 1 : 0.5) : 0)
                        .animation(.easeOut(duration: 0.4).delay(0.2 + Double(i) * 0.25), value: shown)
                }
            }
            .frame(height: 40)
        case .footsteps:     // footsteps appearing one after another, along the way of those before
            HStack(spacing: 10) {
                ForEach(0..<4) { i in
                    Image(systemName: "shoeprints.fill")
                        .font(.system(size: 18))
                        .rotationEffect(.degrees(-90))
                        .offset(y: i % 2 == 0 ? -5 : 5)
                        .opacity(shown ? 1 : 0)
                        .animation(.easeOut(duration: 0.4).delay(0.3 + Double(i) * 0.4), value: shown)
                }
            }
            .foregroundStyle(AyahGreen.green.gradient)
            .frame(height: 44)
        case .dividing:      // a line of light cuts down the middle and the two sides part
            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 6).fill(Self.night.gradient).frame(width: 26, height: 40)
                    .offset(x: shown ? -10 : 0)
                Capsule().fill(Self.gold.gradient).frame(width: 4, height: shown ? 52 : 0)
                    .shadow(color: Self.gold, radius: pulse ? 10 : 4)
                RoundedRectangle(cornerRadius: 6).fill(Self.gold.gradient).frame(width: 26, height: 40)
                    .offset(x: shown ? 10 : 0)
            }
            .environment(\.layoutDirection, .leftToRight)
            .frame(height: 56)
        case .lamp:          // السراج: a flame that glows and sends out light
            ZStack {
                Circle().fill(Self.gold.opacity(0.35)).frame(width: 60, height: 60)
                    .scaleEffect(pulse ? 1.2 : 0.85).blur(radius: 10)
                Image(systemName: "flame.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom))
                    .scaleEffect(x: 1, y: pulse ? 1.06 : 0.96, anchor: .bottom)
                    .opacity(shown ? 1 : 0)
            }
            .frame(height: 64)
        case .seal:          // الخاتم: a seal pressed down once, at the end
            Image(systemName: "seal.fill")
                .font(.system(size: 36))
                .foregroundStyle(Self.gold.gradient)
                .scaleEffect(shown ? 1 : 1.8)
                .opacity(shown ? 1 : 0)
                .animation(.spring(response: 0.35, dampingFraction: 0.55).delay(0.3), value: shown)
                .shadow(color: Self.gold.opacity(0.6), radius: pulse ? 10 : 3)
                .frame(height: 48)
        case .prophet, .glory, .generosity, .victory, .peace,
             .sending, .prophethood, .witness, .gladTidings, .warning, .calling, .servant,
             .wrapped, .cloaked, .unlettered, .reminder, .compassion:
            EmptyView()                                   // no picture: see RootMoment.Look.hasPicture
        case .repentance:    // a door opens, and light comes through
            ZStack {
                Image(systemName: shown ? "door.left.hand.open" : "door.left.hand.closed")
                    .font(.system(size: 34))
                    .foregroundStyle(Self.gold.gradient)
                    .contentTransition(.symbolEffect(.replace))
                    .shadow(color: Self.gold.opacity(shown ? 0.8 : 0), radius: pulse ? 14 : 6)
            }
            .frame(height: 48)
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            backdrop.ignoresSafeArea()
            VStack(spacing: 14) {
                // A name of Allah goes above everything: the picture, the verses and every explanation.
                if let name = moment.name {
                    VStack(spacing: 2) {
                        Text(name)
                            .font(KFont.custom("ArefRuqaa-Bold", 30, .title))
                            .foregroundStyle(glow.gradient)
                        Text("من أسماء الله الحسنى")
                            .font(.custom("IBMPlexSansArabic-SemiBold", size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .opacity(shown ? 1 : 0)
                    .animation(.easeOut(duration: 0.9).delay(0.1), value: shown)
                }
                if moment.look.hasPicture { mark }
                // The Quran first: no line, title or name goes above the words of Allah.
                ForEach(Array(moment.ordered.enumerated()), id: \.offset) { i, s in
                    VStack(spacing: 3) {
                        Text(s.text)
                            .font(KFont.custom("ArefRuqaa-Bold", 21, .title3))
                            .multilineTextAlignment(.center)
                        Text(s.source).font(KFont.small(11)).foregroundStyle(.secondary)
                    }
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown ? 0 : 12)
                    .animation(.easeOut(duration: 0.9).delay(0.5 + Double(i) * 0.6), value: shown)
                }
                if let title = moment.title {
                    Text(title)
                        .font(.custom("IBMPlexSansArabic-SemiBold", size: 14))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .opacity(shown ? 1 : 0)
                        .animation(.easeOut(duration: 0.9).delay(0.5 + Double(moment.lines.count) * 0.6), value: shown)
                }
                if let note = moment.note {
                    Text(note)
                        .font(KFont.small(12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .opacity(shown ? 1 : 0)
                        .animation(.easeOut(duration: 0.9).delay(0.5 + Double(moment.lines.count) * 0.6), value: shown)
                }
            }
            .padding(22)
            .frame(maxWidth: 400)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 26))
            .shadow(color: glow.opacity(0.3), radius: 20)
            .padding(.horizontal, 20)
            .padding(.top, 70)
            .environment(\.layoutDirection, .rightToLeft)
        }
        .contentShape(Rectangle())
        .onTapGesture { model.rootMoment = nil }
        .accessibilityAddTraits(.isButton)
        .task {
            withAnimation(.easeOut(duration: moment.look == .fullMoon ? 2.2 : 1.2)) { shown = true }
            if !reduceMotion {
                switch moment.look {
                case .eternity, .height, .harvest, .mercy:
                    pulse = true                                  // each piece carries its own repeating animation
                case .glory:
                    withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) { pulse = true }
                case .gaze: break                                 // blinks below, while it waits
                default:
                    withAnimation(.easeInOut(duration: 0.9).repeatForever()) { pulse = true }
                }
            } else if moment.look == .mercy {
                pulse = true                                      // the earth green, without moving
            }
            if moment.look == .gaze && !reduceMotion {            // a long look, with a slow blink now and then
                for _ in 0..<3 {
                    try? await Task.sleep(for: .seconds(2))
                    withAnimation(.easeInOut(duration: 0.18)) { blink = true }
                    try? await Task.sleep(for: .seconds(0.2))
                    withAnimation(.easeInOut(duration: 0.25)) { blink = false }
                }
                try? await Task.sleep(for: .seconds(0.4))
            } else {
                try? await Task.sleep(for: .seconds(7))
            }
            guard !Task.isCancelled else { return }
            model.rootMoment = nil                                // fades away by itself
        }
        .transition(.opacity)
    }
}

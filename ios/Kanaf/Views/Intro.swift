import SwiftUI

/// First-time help: a short tour when the app first opens, then one card the first time you visit each page.
enum Intro {
    struct Page { let symbol: String; let ar: String; let en: String; let bodyAr: String; let bodyEn: String }

    static let tour: [Page] = [
        Page(symbol: "person.2.fill", ar: "كنف", en: "Kanaf",
             bodyAr: "عادات لاثنين: أنت وصاحبك، وكلمة عربية كل يوم.",
             bodyEn: "Habits for two, you and a partner, and an Arabic word every day."),
        Page(symbol: "square.and.pencil", ar: "دوّن", en: "Write it",
             bodyAr: "اختر العادة، واكتب إثباتًا قصيرًا أو أضف صورة.",
             bodyEn: "Pick the habit, then add a short proof or a photo."),
        Page(symbol: "flame.fill", ar: "تسابقا", en: "Race",
             bodyAr: "انظر من المتقدّم، ونبّه صاحبك ببيت شعر إن تأخّر.",
             bodyEn: "See who's ahead, and nudge your partner with a line of poetry."),
        Page(symbol: "leaf.fill", ar: "كلمة كل يوم", en: "A word a day",
             bodyAr: "جذر من لسان العرب على هيئة شجرة، ومراجعة قصيرة كل أسبوع.",
             bodyEn: "A root from Lisan al-Arab drawn as a tree, and a short review each week."),
        Page(symbol: "lock.shield.fill", ar: "اترك عادة", en: "Leave a habit",
             bodyAr: "العادة التي تتركها تبقى سرًّا لك، ويرى صاحبك «صمود» فقط.",
             bodyEn: "A habit you're leaving stays private; your partner sees only “stayed clean”."),
    ]

    /// One card per tab, shown the first time you open it.
    static let pages: [Int: Page] = [
        0: Page(symbol: "flame", ar: "اليوم", en: "Today",
                bodyAr: "سلسلتك وسلسلة صاحبك، ونتيجة الأسبوع. اضغط «دوّن» لتسجيل عادة اليوم.",
                bodyEn: "Your streak, your partner's, and this week's score. Tap Log it to write today's habit."),
        1: Page(symbol: "checkmark.seal", ar: "جدار الإثبات", en: "Proof wall",
                bodyAr: "كل ما دوّنتماه بالملاحظات والصور. العادات الخاصة تظهر «صمود» فقط.",
                bodyEn: "Everything you've both written, with notes and photos. Private habits show only “stayed clean”."),
        2: Page(symbol: "text.quote", ar: "كلمات", en: "Words",
                bodyAr: "كلمة اليوم: جذرها في الأعلى وكلماتها أوراق. المس ورقة لتعرف متى تُستعمل.",
                bodyEn: "Today's word: the root on top, its words as leaves. Touch a leaf to see when to use it."),
        3: Page(symbol: "chart.xyaxis.line", ar: "الأرقام", en: "Numbers",
                bodyAr: "من المتقدّم، وأي العادات أكثر. ولمحبّي الرياضيات: فعّل «حقائق رياضية» من الإعدادات.",
                bodyEn: "Who's ahead and which habits lead. Love math? Turn on Math facts in Settings."),
        4: Page(symbol: "gearshape", ar: "الإعدادات", en: "Settings",
                bodyAr: "اللغة والتذكير والفئات: أضف عادة تبنيها أو عادة تتركها.",
                bodyEn: "Language, reminders and categories: add a habit to build or one to leave."),
    ]

    static var toured: Bool {
        get { UserDefaults.standard.bool(forKey: "toured") }
        set { UserDefaults.standard.set(newValue, forKey: "toured") }
    }
    static func seen(_ page: Int) -> Bool { UserDefaults.standard.bool(forKey: "intro-\(page)") }
    static func markSeen(_ page: Int) { UserDefaults.standard.set(true, forKey: "intro-\(page)") }
    static func reset() {
        toured = false
        for page in pages.keys { UserDefaults.standard.removeObject(forKey: "intro-\(page)") }
    }
}

/// The first-time tour: swipe through, then Start.
struct TourView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    private var mirrored: Bool { model.lang.isArabic }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(model.lang.isArabic ? "تخطَّ" : "Skip") { finish() }
                    .font(KFont.text(16, model.lang))
                    .foregroundStyle(.secondary)
            }
            .padding()

            TabView(selection: $index) {
                ForEach(Array(Intro.tour.enumerated()), id: \.offset) { i, page in
                    IntroCard(page: page, big: true, active: index == i)
                        .scaleEffect(x: mirrored ? -1 : 1)      // turn each page's text back the right way
                        .tag(i)
                }
            }
            .sensoryFeedback(.selection, trigger: index)
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            // The paged view always runs left to right; mirror it in Arabic so the next page
            // comes from the left and the first dot sits on the right, like turning a book's pages.
            .scaleEffect(x: mirrored ? -1 : 1)

            Button {
                if index < Intro.tour.count - 1 { withAnimation { index += 1 } } else { finish() }
            } label: {
                Text(index < Intro.tour.count - 1 ? (model.lang.isArabic ? "التالي" : "Next")
                                                   : (model.lang.isArabic ? "ابدأ" : "Start"))
                    .font(KFont.title(20, model.lang))
                    .frame(maxWidth: .infinity, minHeight: 54)
            }
            .buttonStyle(.borderedProminent)
            .tint(AyahGreen.green)
            .padding(24)
        }
        .background(Palette.paper.ignoresSafeArea())
    }

    private func finish() {
        Intro.toured = true
        Intro.markSeen(0)          // the tour already covered Today
        model.showTour = false
    }
}

/// One explanation: a symbol that bounces in, a title, one or two lines.
struct IntroCard: View {
    @Environment(AppModel.self) private var model
    let page: Intro.Page
    var big = false
    var active = true

    var body: some View {
        VStack(spacing: big ? 22 : 14) {
            Image(systemName: page.symbol)
                .font(.system(size: big ? 72 : 44, weight: .semibold))
                .foregroundStyle(AyahGreen.green)
                .symbolEffect(.bounce, value: active)
                .frame(height: big ? 110 : 60)
            Text(model.lang.isArabic ? page.ar : page.en)
                .font(KFont.title(big ? 34 : 26, model.lang))
            Text(model.lang.isArabic ? page.bodyAr : page.bodyEn)
                .font(KFont.text(big ? 19 : 17, model.lang))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: 460)
    }
}

/// Shows a page's card the first time you open that page (after the tour).
struct PageIntroModifier: ViewModifier {
    @Environment(AppModel.self) private var model
    let page: Int
    @State private var show = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard Intro.toured, !Intro.seen(page), Intro.pages[page] != nil else { return }
                Intro.markSeen(page)
                show = true
            }
            .sheet(isPresented: $show) {
                if let info = Intro.pages[page] {
                    VStack(spacing: 20) {
                        IntroCard(page: info)
                        Button(model.lang.isArabic ? "فهمت" : "Got it") { show = false }
                            .buttonStyle(.borderedProminent)
                            .tint(AyahGreen.green)
                            .font(KFont.text(17, model.lang, bold: true))
                    }
                    .padding(.top, 28)
                    .presentationDetents([.height(340)])
                    .presentationDragIndicator(.visible)
                }
            }
    }
}

extension View {
    func pageIntro(_ page: Int) -> some View { modifier(PageIntroModifier(page: page)) }
}

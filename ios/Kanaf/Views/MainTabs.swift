import SwiftUI

/// Five pages, each doing one thing. On iOS 26 and later the tab bar is Liquid Glass
/// and shrinks out of the way while you scroll.
struct MainTabs: View {
    @Environment(AppModel.self) private var model
    #if DEBUG
    @State private var tab = Int(ProcessInfo.processInfo.environment["KANAF_TAB"] ?? "") ?? 0
    #else
    @State private var tab = 0
    #endif

    #if DEBUG
    @State private var showTour = (!Intro.toured || ProcessInfo.processInfo.environment["KANAF_TOUR"] != nil)
        && ProcessInfo.processInfo.environment["KANAF_NOTOUR"] == nil
    #else
    @State private var showTour = !Intro.toured
    #endif

    var body: some View {
        TabView(selection: $tab) {
            TodayView().touchesSpot(0).pageIntro(0).dateUnlocks()
                .tabItem { Label(model.lang.isArabic ? "اليوم" : "Today", systemImage: "flame") }.tag(0)
            ProofPage().touchesSpot(1).pageIntro(1)
                .tabItem { Label(model.lang.isArabic ? "الإثبات" : "Proof", systemImage: "checkmark.seal") }.tag(1)
            WordsPage().touchesSpot(2).pageIntro(2).allWordsDone()
                .tabItem { Label(model.lang.isArabic ? "كلمات" : "Words", systemImage: "text.quote") }.tag(2)
            NumbersPage().touchesSpot(3).pageIntro(3)
                .tabItem { Label(model.lang.isArabic ? "الأرقام" : "Numbers", systemImage: "chart.xyaxis.line") }.tag(3)
            SettingsPage().pageIntro(4)
                .tabItem { Label(model.lang.isArabic ? "الإعدادات" : "Settings", systemImage: "gearshape") }.tag(4)
        }
        .modifier(AdaptiveTabs())
        .fullScreenCover(isPresented: $showTour) { TourView() }
        #if DEBUG
        .overlay {   // every palm stage at once, for checking the drawing
            if ProcessInfo.processInfo.environment["KANAF_PALMS"] != nil {
                if let s = ProcessInfo.processInfo.environment["KANAF_TIMELINE"].flatMap(Int.init) {
                    PalmTimeline(streak: s).padding().frame(maxHeight: .infinity).background(Palette.paper.ignoresSafeArea())
                } else {
                LazyVGrid(columns: [GridItem(), GridItem()]) {
                    ForEach(DateKind.all) { k in
                        VStack { DatePile(kind: k).frame(height: 90); Text(k.ar) }
                    }
                }
                .padding().background(Color.white.ignoresSafeArea())
                }
            }
        }
        #endif
        .task {
            await model.reload()          // always: the saved copy on screen is only for a fast start
            // Ask once for the nightly reminder, then schedule it.
            if !UserDefaults.standard.bool(forKey: "askedReminders") {
                UserDefaults.standard.set(true, forKey: "askedReminders")
                if await Reminders.requestPermission() { await model.reload() }
            }
        }
    }
}

/// iOS 26+: Liquid Glass tab bar that shrinks on scroll. iOS 18+: becomes a sidebar on wide screens.
private struct AdaptiveTabs: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabViewStyle(.sidebarAdaptable).tabBarMinimizeBehavior(.onScrollDown)
        } else if #available(iOS 18.0, *) {
            content.tabViewStyle(.sidebarAdaptable)
        } else {
            content
        }
    }
}

// MARK: - Liquid Glass, with a plain fallback for older iOS

extension View {
    /// Glass on iOS 26+, a soft material before that.
    @ViewBuilder func kanafGlass<S: Shape>(in shape: S, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(tint.map { Glass.regular.tint($0) } ?? .regular, in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
    }
}

/// A page's title row: the كنف logo in Ruqaa and the page name.
struct PageHeader: View {
    @Environment(AppModel.self) private var model
    let title: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(KFont.title(34, model.lang))
                .foregroundStyle(Palette.ink)
            Spacer()
            Text("كنف")
                .font(KFont.logo(30))
                .foregroundStyle(Palette.ink)
                .accessibilityLabel("Kanaf")
        }
        .padding(.top, 8)
    }
}

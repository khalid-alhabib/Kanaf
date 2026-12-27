import SwiftUI

@main
struct KanafApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                // Rebuild every screen when the language changes: lists keep their old
                // direction otherwise, and English came out right-aligned and reversed.
                .id(model.lang)
                .environment(model)
                // Arabic flips the whole app to right-to-left, like the website.
                .environment(\.layoutDirection, model.lang.isArabic ? .rightToLeft : .leftToRight)
                .environment(\.locale, model.lang.locale)
                .tint(Palette.ink)
                .preferredColorScheme(model.theme.scheme)
                .onOpenURL { model.open($0) }          // the widget: straight to «دوّن»
                // The tour is a layer above the app, outside the rebuild above: a language switch
                // must neither show it nor stop it opening (a full-screen cover did both).
                .overlay {
                    if model.showTour && model.isSignedIn {
                        TourView()
                            .environment(model)
                            .environment(\.layoutDirection, model.lang.isArabic ? .rightToLeft : .leftToRight)
                            .environment(\.locale, model.lang.locale)
                            .tint(Palette.ink)
                            .background(Color(.systemBackground).ignoresSafeArea())
                            .preferredColorScheme(model.theme.scheme)
                            .transition(.move(edge: .bottom))
                    }
                }
                .animation(.easeInOut(duration: 0.35), value: model.showTour)
                // Above the tour: the mission comes first, once.
                .overlay {
                    if model.showMission && model.isSignedIn {
                        MissionView()
                            .environment(model)
                            .environment(\.layoutDirection, model.lang.isArabic ? .rightToLeft : .leftToRight)
                            .environment(\.locale, model.lang.locale)
                            .preferredColorScheme(model.theme.scheme)
                            .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.35), value: model.showMission)
                // Every haptic the app asks for plays here, once.
                .sensoryFeedback(trigger: model.haptic) { _, new in new?.kind }
                .sensoryFeedback(.selection, trigger: model.lang)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var textSize   // the iPhone's Text Size: redraw when it changes

    var body: some View {
        Group {
            if model.isSignedIn, ProcessInfo.processInfo.environment["KANAF_QUIZ"] != nil {
                // Testing only: open the weekly quiz at launch, for screenshots.
                NavigationStack { QuizView(questions: Question.make(from: Learned.entries)) }
            } else if model.isSignedIn {
                MainTabs()
            } else {
                SignInView()
            }
        }
        .id(textSize)          // both languages resize together
        .background(Palette.paper.ignoresSafeArea())
        .onAppear { IslandWindow.install(model) }      // messages come from the Dynamic Island, above everything
        .overlay(alignment: .bottom) { Confetti(trigger: model.confetti).padding(.bottom, 120) }
        .overlay {
            if let words = model.celebration { CelebrationView(words: words) }
        }
        .overlay {
            if let moment = model.rootMoment { RootMomentView(moment: moment) }
        }
        .overlay {
            if model.leavingHabit != nil { LeavingView() }
        }
        .animation(.easeInOut, value: model.leavingHabit)
        .animation(.easeInOut(duration: 0.8), value: model.celebration?.hadith)
        .animation(.easeInOut(duration: 0.8), value: model.rootMoment)
        .animation(.easeInOut(duration: 0.25), value: model.isSignedIn)
    }
}

/// Messages live in a window of their own above every other, so they show in front of sheets (the log
/// screen, questions) too. Only the open pill takes taps; everything around it reaches the app below.
@MainActor enum IslandWindow {
    private static var window: PassthroughWindow?
    private static var host: IslandHost?
    static var pillFrame: CGRect = .zero

    static func install(_ model: AppModel) {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let w = PassthroughWindow(windowScene: scene)
        w.windowLevel = .alert + 1
        let h = IslandHost(rootView: AnyView(IslandLayer().environment(model)))
        h.view.backgroundColor = .clear
        w.rootViewController = h
        w.isHidden = false
        window = w; host = h
        #if DEBUG
        if ProcessInfo.processInfo.environment["KANAF_ISLAND_DEMO"] != nil {   // tests: a message over the log screen
            Task { try? await Task.sleep(for: .seconds(4)); model.messageKind = .success; model.message = model.lang.isArabic ? "سجّلت أولًا 🥇" : "You logged first 🥇" }
        }
        #endif
    }

    /// The status bar steps aside while the pill is open, like the real island expanding.
    static func hideStatusBar(_ hide: Bool) { host?.hideStatusBar = hide }
}

final class PassthroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        IslandWindow.pillFrame.contains(point) ? super.hitTest(point, with: event) : nil
    }
}

final class IslandHost: UIHostingController<AnyView> {
    var hideStatusBar = false { didSet { setNeedsStatusBarAppearanceUpdate() } }
    override var prefersStatusBarHidden: Bool { hideStatusBar }
    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation { .fade }
}

/// The island window's content: the same language, direction and look as the app.
private struct IslandLayer: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        IslandToast()
            .environment(\.layoutDirection, model.lang.isArabic ? .rightToLeft : .leftToRight)
            .environment(\.locale, model.lang.locale)
            .preferredColorScheme(model.theme.scheme)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// A message from the Dynamic Island: the island swells into a big black bubble, says it, and shrinks back.
/// On an iPhone without the island it drops from the top the same way. Tap to close sooner.
///
/// Lined up exactly: closed, the black shape sits right on the island (measured from this iPhone's safe area).
/// It grows from the island's centre, and the words are laid out once at their final size, so nothing
/// re-wraps or jumps while the shape moves. Nothing is removed by a transition (an overlay whose removal
/// never finished once froze the app): the bubble stays and animates its own size.
struct IslandToast: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var text: String?
    @State private var kind: SensoryFeedback?
    @State private var open = false         // the shape
    @State private var showing = false      // the words, once the shape is open
    @State private var contentHeight: CGFloat = 110
    @State private var drag: CGFloat = 0          // a swipe up sends it back into the island
    #if DEBUG
    private static let pace: Double = ProcessInfo.processInfo.environment["KANAF_ISLAND_SLOW"] != nil ? 8 : 1   // tests: watch it frame by frame
    private static let closedRed = ProcessInfo.processInfo.environment["KANAF_ISLAND_RED"] != nil      // tests: see it over the real island
    #else
    private static let closedRed = false
    private static let pace: Double = 1
    #endif

    /// Where the island is: 126 × 37 points, centred, 48 points above the bottom of the safe area
    /// (11 points from the top on most island iPhones, 14 on the 16 Pro). Read once, before the status bar hides.
    private static let geometry: (hasIsland: Bool, top: CGFloat, size: CGSize, width: CGFloat) = {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first
        let safeTop = window?.safeAreaInsets.top ?? 0
        let screen = window?.bounds.width ?? 393
        let island = UIDevice.current.userInterfaceIdiom == .phone && safeTop >= 51
        return (island, island ? safeTop - 48 : 10, CGSize(width: 126, height: 37), min(screen - 24, 380))
    }()

    private var style: (color: Color, icon: String) {
        switch kind {
        case .success: return (Color(red: 1.0, green: 0.80, blue: 0.25), "sparkles")
        case .warning: return (.orange, "exclamationmark.circle.fill")
        case .error: return (Color(red: 1.0, green: 0.38, blue: 0.38), "xmark.circle.fill")
        default: return (.white, "info.circle.fill")
        }
    }

    var body: some View {
        let g = Self.geometry
        let shine = kind == .success
        let size = open ? CGSize(width: g.width, height: contentHeight) : g.size
        let radius: CGFloat = open ? 44 : g.size.height / 2
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        ZStack(alignment: .top) {
            shape.fill(Self.closedRed && !open ? Color.red : .black)
                .overlay {     // scoring: a gold rim
                    shape.strokeBorder(LinearGradient(colors: [style.color, style.color.opacity(0.1)], startPoint: .top, endPoint: .bottom),
                                       lineWidth: 1.5)
                        .opacity(open && shine ? 1 : 0)
                }
                .frame(width: size.width, height: size.height)
                .shadow(color: open && shine ? style.color.opacity(0.6) : .black.opacity(open ? 0.25 : 0), radius: open ? 22 : 0, y: open ? 6 : 0)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    IslandWindow.pillFrame = open ? frame : .zero
                }
                .onTapGesture { close() }
                .gesture(DragGesture(minimumDistance: 6)
                    .onChanged { v in
                        let y = v.translation.height
                        drag = y < 0 ? y : y / 6          // up follows the finger; down only gives a little
                    }
                    .onEnded { v in
                        if v.translation.height < -24 || v.predictedEndTranslation.height < -70 {
                            close()
                        } else {
                            withAnimation(.spring(duration: 0.35, bounce: 0.3)) { drag = 0 }
                        }
                    })

            // The words: always laid out at the open size, only faded. They never move or re-wrap.
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: style.icon)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(style.color)
                    .frame(width: 46, height: 46)
                    .background(style.color.opacity(0.16), in: Circle())
                    .shadow(color: shine ? style.color.opacity(0.8) : .clear, radius: 8)
                Text(text ?? " ")
                    .font(KFont.text(17, model.lang, bold: true))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 22).padding(.bottom, 18)
            .padding(.top, g.hasIsland ? g.size.height + 12 : 18)      // below the island's cutout
            .frame(width: g.width)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            .opacity(showing ? 1 : 0)
            .allowsHitTesting(false)
        }
        .frame(width: g.width, alignment: .top)        // the shape grows from the top centre: the island
        .offset(y: drag)
        .scaleEffect(1 + max(drag, -60) / 600, anchor: .top)     // shrinks a little as it is pushed up
        .padding(.top, g.top)
        .opacity(open || g.hasIsland ? 1 : 0)          // closed: it is the island (or nothing, without one)
        .offset(y: !open && !g.hasIsland ? -80 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text ?? "")
        .accessibilityHidden(!open)
        .accessibilityAction(.escape) { close() }          // VoiceOver: the two-finger scrub closes it
        .accessibilityAction { close() }
        .onChange(of: model.message) { _, new in
            guard let new else { return }
            text = new; kind = model.messageKind
            IslandWindow.hideStatusBar(true)
            if reduceMotion {
                withAnimation(.easeOut(duration: 0.2)) { open = true; showing = true }
            } else {
                withAnimation(.spring(duration: 0.5 * Self.pace, bounce: 0.25)) { open = true }
                withAnimation(.easeOut(duration: 0.2 * Self.pace).delay(0.22 * Self.pace)) { showing = true }
            }
        }
        .task(id: text) {
            guard text != nil else { return }
            try? await Task.sleep(for: .seconds(3.5 * Self.pace))
            close()
        }
    }

    private func close() {
        guard open else { return }
        IslandWindow.pillFrame = .zero
        withAnimation(.easeIn(duration: 0.12 * Self.pace)) { showing = false }
        withAnimation(.spring(duration: 0.35 * Self.pace, bounce: 0)) { drag = 0 }
        withAnimation((reduceMotion ? Animation.easeIn(duration: 0.2) : .spring(duration: 0.4 * Self.pace, bounce: 0)).delay(0.1 * Self.pace)) {
            open = false
        } completion: {
            IslandWindow.hideStatusBar(false)
            model.message = nil
            model.messageKind = nil
            text = nil
        }
    }
}

/// A question, Duolingo style: a short sheet that rises from the bottom, with big chunky buttons.
struct AskAction: Identifiable {
    let id = UUID()
    let title: String
    var destructive = false
    let run: () -> Void
}

struct AskSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let title: String
    var message: String?
    let actions: [AskAction]
    @State private var height: CGFloat = 300

    /// "Delete this log? It can't be undone." → the question as the title, the rest under it, smaller.
    private var parts: (title: String, detail: String?) {
        for mark in ["؟ ", "? "] {
            if let r = title.range(of: mark) {
                let detail = String(title[r.upperBound...]).trimmingCharacters(in: .whitespaces)
                let extra = [detail, message].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
                return (String(title[..<r.upperBound]).trimmingCharacters(in: .whitespaces), extra.isEmpty ? nil : extra)
            }
        }
        return (title, message)
    }

    var body: some View {
        VStack(spacing: 14) {
            Text(parts.title)
                .font(KFont.title(26, model.lang))
                .multilineTextAlignment(.center)
                .lineSpacing(6)
                .lineLimit(3)
                .minimumScaleFactor(0.5)            // shrinks rather than cut off, however big the text
                .fixedSize(horizontal: false, vertical: true)
            if let detail = parts.detail {
                Text(detail).font(KFont.text(16, model.lang)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(actions) { action in
                Button {
                    action.run()        // first: closing the sheet clears what it was asked about
                    dismiss()
                } label: {
                    Text(action.title)
                        .font(KFont.title(20, model.lang))
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)    // fits the button at any text size
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(.white)
                        .background(action.destructive ? Color.red : AyahGreen.green, in: RoundedRectangle(cornerRadius: 16))
                        .background((action.destructive ? Color.red : AyahGreen.green).opacity(0.55),
                                    in: RoundedRectangle(cornerRadius: 16).offset(y: 5))
                        .padding(.bottom, 5)
                }
                .buttonStyle(PressDown())
            }
            Button(model.t("cancel")) { dismiss() }
                .font(KFont.text(17, model.lang, bold: true))
                .lineLimit(1).minimumScaleFactor(0.5)
                .foregroundStyle(.secondary)
                .padding(.top, 2)
        }
        .padding(.horizontal, 22).padding(.top, 30).padding(.bottom, 8)
        // The sheet is exactly as tall as what's in it, so nothing is ever cut off.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 + 20 }
        .presentationDetents([.height(min(height, UIScreen.main.bounds.height * 0.8))])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.impact(weight: .light), trigger: true)
    }
}

extension View {
    /// Ask with a bottom sheet instead of a box in the middle of the screen.
    func kanafAsk(_ isPresented: Binding<Bool>, title: String, message: String? = nil, actions: [AskAction]) -> some View {
        sheet(isPresented: isPresented) { AskSheet(title: title, message: message, actions: actions).kanafDirection() }
    }

    /// Ask about one thing (a log, a جار): the sheet is handed that thing when it opens,
    /// so its buttons never have to look it up later (that lookup came back empty on a real phone).
    func kanafAsk<T: Identifiable>(about item: Binding<T?>, title: String, actions: @escaping (T) -> [AskAction]) -> some View {
        sheet(item: item) { thing in AskSheet(title: title, actions: actions(thing)).kanafDirection() }
    }
}

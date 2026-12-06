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
        .overlay(alignment: .bottom) { Toast() }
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

/// A message, Duolingo style: a coloured banner that slides up from the bottom, just above the tab bar.
/// Green for done, amber for "not yet", red for something wrong; plain otherwise. Tap to close.
struct Toast: View {
    @Environment(AppModel.self) private var model

    private var style: (color: Color, icon: String) {
        switch model.messageKind {
        case .success: return (AyahGreen.green, "checkmark.circle.fill")
        case .warning: return (Color.orange, "exclamationmark.circle.fill")
        case .error: return (Color.red, "xmark.circle.fill")
        default: return (Palette.inverse, "info.circle.fill")
        }
    }

    var body: some View {
        if let text = model.message {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: style.icon).font(.title2)
                Text(text)
                    .font(KFont.text(16, model.lang, bold: true))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 16)
            .background(style.color, in: RoundedRectangle(cornerRadius: 20))
            .background(style.color.opacity(0.55), in: RoundedRectangle(cornerRadius: 20).offset(y: 5))   // the chunky lid
            .padding(.horizontal, 14)
            .padding(.bottom, model.isSignedIn ? 76 : 16)       // sits just above the tab bar
            .onTapGesture { withAnimation(.spring(response: 0.35)) { model.message = nil } }
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityAddTraits(.isStaticText)
            .task(id: text) {
                try? await Task.sleep(for: .seconds(3.5))
                withAnimation(.spring(response: 0.35)) { model.message = nil }
            }
            .onDisappear { model.messageKind = nil }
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

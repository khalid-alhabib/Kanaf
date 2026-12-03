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
                // Every haptic the app asks for plays here, once.
                .sensoryFeedback(trigger: model.haptic) { _, new in new?.kind }
                .sensoryFeedback(.selection, trigger: model.lang)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if model.isSignedIn {
                MainTabs()
            } else {
                SignInView()
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .overlay(alignment: .bottom) { Toast() }
        .overlay(alignment: .bottom) { Confetti(trigger: model.confetti).padding(.bottom, 120) }
        .overlay {
            if let words = model.celebration { CelebrationView(words: words) }
        }
        .overlay {
            if model.leavingHabit != nil { LeavingView() }
        }
        .animation(.easeInOut, value: model.leavingHabit)
        .animation(.easeInOut(duration: 0.8), value: model.celebration?.hadith)
        .animation(.easeInOut(duration: 0.25), value: model.isSignedIn)
    }
}

/// A short message that fades away, like the website's toasts.
struct Toast: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let text = model.message {
            Text(text)
                .font(KFont.text(15, model.lang, bold: true))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(Palette.inverse, in: RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 20).padding(.bottom, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: text) {
                    try? await Task.sleep(for: .seconds(3))
                    withAnimation { model.message = nil }
                }
        }
    }
}

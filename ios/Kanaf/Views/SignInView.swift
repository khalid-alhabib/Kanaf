import AuthenticationServices
import SwiftUI

struct SignInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                LanguageButton()
            }
            Spacer()

            // The lid: mint-and-peach band, like the website's sign-in card.
            HStack(spacing: 0) {
                Colorway.of(index: 0).lid
                Colorway.of(index: 1).lid
            }
            .frame(height: 16)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16))

            Text("كنف")
                .font(KFont.logo(64))
                .foregroundStyle(Palette.ink)
                .accessibilityLabel("Kanaf")
                .padding(.top, 18)

            Text(model.t("signin_sub"))
                .font(KFont.text(16, model.lang))
                .foregroundStyle(Palette.muted)
                .padding(.top, 4)

            if let error = model.signInError {
                Text(error)
                    .font(KFont.text(15, model.lang, bold: true))
                    .foregroundStyle(Palette.bad)
                    .padding(.top, 14)
            }

            BigButton(title: model.t("signin_button"), colorway: .of(index: 0), busy: model.isSigningIn) {
                Task { await model.signIn(using: webAuthenticationSession) }
            }
            .padding(.top, 22)

            Text(model.t("signin_first_time"))
                .font(KFont.text(14, model.lang))
                .foregroundStyle(Palette.muted)
                .padding(.top, 16)

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }
}

/// The big chunky button with a coloured "lid" underneath, from the website.
struct BigButton: View {
    @Environment(AppModel.self) private var model
    let title: String
    let colorway: Colorway
    var busy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if busy {
                    ProgressView().tint(.white)
                } else {
                    Text(title)
                        .font(KFont.title(model.lang.isArabic ? 32 : 30, model.lang))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 66)
            .foregroundStyle(.white)
            .background(colorway.deep, in: RoundedRectangle(cornerRadius: 16))
            .background(colorway.lid, in: RoundedRectangle(cornerRadius: 16).offset(y: 6))
            .padding(.bottom, 6)
        }
        .buttonStyle(PressDown())
        .disabled(busy)
    }
}

/// Pressing the button pushes it down onto its lid.
struct PressDown: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 4 : 0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct LanguageButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Button {
            model.lang = model.lang.isArabic ? .en : .ar
        } label: {
            Text(model.t("language"))
                .font(model.lang.isArabic ? .system(size: 15, weight: .bold) : .custom("ArefRuqaa-Bold", size: 18))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .overlay(Capsule().stroke(Palette.rule, lineWidth: 1.5))
                .frame(minHeight: 44)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(model.lang.isArabic ? "Switch to English" : "التبديل إلى العربية")
    }
}

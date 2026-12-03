import SwiftUI
import UIKit

/// A text field whose keyboard opens in the app's language (Arabic when the app is in Arabic),
/// if that keyboard is added on the phone. The globe key still switches as usual.
struct LanguageTextField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    let language: String

    func makeUIView(context: Context) -> Field {
        let field = Field()
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        // Never grow with the text: a growing field widened the whole sheet past the screen,
        // which stopped it scrolling and pushed Cancel and Add out of reach.
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.returnKeyType = .done
        field.delegate = context.coordinator
        return field
    }

    func updateUIView(_ field: Field, context: Context) {
        field.placeholder = placeholder
        field.language = language
        field.textAlignment = language == "ar" ? .right : .natural
        if field.text != text { field.text = text }
    }

    /// Take the width we're offered, whatever is typed.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Field, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 200, height: max(uiView.intrinsicContentSize.height, 34))
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var text: Binding<String>
        init(text: Binding<String>) { self.text = text }
        @objc func changed(_ field: UITextField) { text.wrappedValue = field.text ?? "" }
        func textFieldShouldReturn(_ field: UITextField) -> Bool { field.resignFirstResponder(); return true }
    }

    final class Field: UITextField {
        var language = "en"
        override var textInputMode: UITextInputMode? {
            UITextInputMode.activeInputModes.first { $0.primaryLanguage?.hasPrefix(language) == true }
                ?? super.textInputMode
        }
    }
}

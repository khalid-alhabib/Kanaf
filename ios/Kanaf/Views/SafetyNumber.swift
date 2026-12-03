import CoreImage.CIFilterBuiltins
import SwiftUI
import VisionKit

/// «رقم الأمان»: the same 60 digits on both phones, made from every phone key of the two of you.
/// Compare them in person or on a call, or scan each other's code. If they match, no one is in between.
/// Built on Apple's own tools: CryptoKit for the number, Core Image for the code, VisionKit to scan it.
struct SafetyNumberView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let partner: HomeState.Group
    @State private var scanning = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    let _ = model.safetyTick
                    if let number = model.safetyNumber {
                        status
                        Text(model.t("safety_explain", partner.name))
                            .font(KFont.text(15, model.lang)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        digits(number)
                        if let code = Self.qr("kanaf-safety:" + number) {
                            Image(uiImage: code).interpolation(.none).resizable().scaledToFit()
                                .frame(width: 200, height: 200)
                                .accessibilityLabel(model.t("safety_title"))
                        }
                        if DataScannerViewController.isSupported {
                            Button { scanning = true } label: {
                                Label(model.t("safety_scan"), systemImage: "qrcode.viewfinder").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        if model.safety != .verified {
                            Button(model.t("safety_mark")) { model.markVerified() }.buttonStyle(.bordered)
                        }
                    } else {
                        Text(model.t("safety_no_keys")).font(KFont.text(16, model.lang)).foregroundStyle(.secondary)
                    }
                }
                .padding(24)
            }
            #if DEBUG
            .task {   // KANAF_SAFETY_MARK=1: mark verified at once, for testing a later change
                if ProcessInfo.processInfo.environment["KANAF_SAFETY_MARK"] == "1", model.safety == .unverified { model.markVerified() }
            }
            #endif
            .navigationTitle(model.t("safety_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(model.lang.isArabic ? "تم" : "Done") { dismiss() } } }
            .sheet(isPresented: $scanning) {
                QRScanner { text in
                    scanning = false
                    if text == "kanaf-safety:" + (model.safetyNumber ?? "-") { model.markVerified() }
                    else { model.message = model.t("safety_nomatch") }
                }
                .ignoresSafeArea()
            }
        }
    }

    @ViewBuilder private var status: some View {
        switch model.safety {
        case .verified:
            Label(model.t("safety_verified"), systemImage: "checkmark.shield.fill").foregroundStyle(.green)
        case .changed:
            Label(model.t("safety_changed", partner.name), systemImage: "exclamationmark.shield.fill")
                .foregroundStyle(.orange).multilineTextAlignment(.center)
        default:
            Label(model.t("safety_unverified"), systemImage: "shield").foregroundStyle(.secondary)
        }
    }

    /// 12 groups of 5, in 3 rows: easy to read aloud. Always left to right, like any number.
    private func digits(_ number: String) -> some View {
        let groups = stride(from: 0, to: number.count, by: 5).map { i -> String in
            let start = number.index(number.startIndex, offsetBy: i)
            return String(number[start..<number.index(start, offsetBy: 5)])
        }
        return Grid(horizontalSpacing: 18, verticalSpacing: 10) {
            ForEach(0..<3, id: \.self) { row in
                GridRow { ForEach(0..<4, id: \.self) { col in Text(groups[row * 4 + col]) } }
            }
        }
        .font(.system(.title3, design: .monospaced))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .combine)
    }

    static func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let image = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(image, from: image.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// Apple's camera scanner (VisionKit), looking only for QR codes.
struct QRScanner: UIViewControllerRepresentable {
    let found: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                                qualityLevel: .accurate, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(found: found) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let found: (String) -> Void
        private var done = false
        init(found: @escaping (String) -> Void) { self.found = found }
        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let code) in items {
                guard !done, let text = code.payloadStringValue, text.hasPrefix("kanaf-safety:") else { continue }
                done = true
                found(text)
            }
        }
    }
}

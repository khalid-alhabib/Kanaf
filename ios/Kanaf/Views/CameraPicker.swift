import AVFoundation
import SwiftUI
import Photos
import UIKit

/// Photos: Apple's own question, with its choice of all photos or only selected ones.
enum PhotoAccess {
    /// Asks the first time; true if Kanaf may open Photos (all, or the ones chosen).
    static func permission() async -> Bool {
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized, .limited: return true
        case .notDetermined:
            let answer = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            return answer == .authorized || answer == .limited
        default: return false
        }
    }
}

/// The iPhone's own camera screen, for a proof photo taken now.
struct CameraPicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.image = info[.originalImage] as? UIImage
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }

    static var available: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    /// Asks the first time; true if the camera may be used.
    static func permission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)
        default: return false
        }
    }
}

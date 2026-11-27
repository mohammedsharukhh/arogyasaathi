import SwiftUI
import VisionKit

/// Apple's document scanner: finds the paper's edges, flattens and crops it, so Gemini gets a clean page.
struct DocumentScanner: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ vc: VNDocumentCameraViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: DocumentScanner
        init(_ parent: DocumentScanner) { self.parent = parent }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            if scan.pageCount > 0 { parent.onImage(scan.imageOfPage(at: 0)) }   // one prescription page
            parent.dismiss()
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { parent.dismiss() }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            parent.dismiss()
        }
    }
}

/// Document scanner where the device supports it, plain camera otherwise.
struct PrescriptionCamera: View {
    var onImage: (UIImage) -> Void

    var body: some View {
        if VNDocumentCameraViewController.isSupported {
            DocumentScanner(onImage: onImage).ignoresSafeArea()
        } else {
            CameraPicker(onImage: onImage).ignoresSafeArea()
        }
    }
}

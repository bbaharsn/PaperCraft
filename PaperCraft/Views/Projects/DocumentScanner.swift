//
//  DocumentScanner.swift
//  PaperCraft
//

#if os(iOS)
import SwiftUI
import VisionKit

/// Kamerayla bir tasarımı (kâğıt, ekran) tarar; taramanın yalnızca ilk sayfasını verir.
/// Gerçek iPhone ister: simülatörde `VNDocumentCameraViewController.isSupported` false.
struct DocumentScanner: UIViewControllerRepresentable {
    let onScan: (CGImage) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onScan: onScan, onCancel: onCancel)
    }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onScan: (CGImage) -> Void
        let onCancel: () -> Void

        init(onScan: @escaping (CGImage) -> Void, onCancel: @escaping () -> Void) {
            self.onScan = onScan
            self.onCancel = onCancel
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            guard scan.pageCount > 0, let image = ScannedPage.uprightImage(scan.imageOfPage(at: 0)) else {
                onCancel()
                return
            }
            onScan(image)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onCancel()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFailWithError error: Error) {
            onCancel()
        }
    }
}
#endif

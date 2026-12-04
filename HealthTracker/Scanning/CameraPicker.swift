#if os(iOS)
import SwiftUI
import UIKit

/// The system camera, through UIKit because SwiftUI has no camera view.
/// Returns an upright image, or nil when cancelled.
struct CameraPicker: UIViewControllerRepresentable {
    let onFinish: (CGImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (CGImage?) -> Void

        init(onFinish: @escaping (CGImage?) -> Void) {
            self.onFinish = onFinish
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            let image = info[.originalImage] as? UIImage
            onFinish(image?.uprightCGImage(maxPixelSize: CGFloat(ImageImport.maxPixelSize)))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}

/// Stands in for the camera in stub mode (`-stub-label-scanner`), so UI
/// tests run the capture through the same presentation as the real camera.
struct StubCamera: View {
    let photo: CGImage?
    let onFinish: (CGImage?) -> Void

    var body: some View {
        NavigationStack {
            VStack {
                if let photo {
                    Image(decorative: photo, scale: 1)
                        .resizable()
                        .scaledToFit()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Camera")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onFinish(nil) }
                        .accessibilityIdentifier("camera-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use Photo") { onFinish(photo) }
                        .accessibilityIdentifier("camera-use-photo")
                }
            }
        }
    }
}

private extension UIImage {
    /// Camera photos are stored sideways with an orientation flag; `CGImage`
    /// has no flag, so redraw upright, at most `maxPixelSize` on a side.
    func uprightCGImage(maxPixelSize: CGFloat) -> CGImage? {
        let pixelSize = CGSize(width: size.width * scale, height: size.height * scale)
        let factor = min(1, maxPixelSize / max(pixelSize.width, pixelSize.height))
        let target = CGSize(width: pixelSize.width * factor, height: pixelSize.height * factor)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }.cgImage
    }
}
#endif

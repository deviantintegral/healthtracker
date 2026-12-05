import SwiftUI

/// Why a camera can't show a preview.
enum CameraUnavailableReason: String {
    /// No camera is connected (and, on a Mac, no iPhone nearby).
    case none
    /// Camera access is denied or restricted in Privacy & Security.
    case denied
}

/// The message a camera shows instead of a preview, shared by the Mac
/// camera and the stub camera so screenshots show the real copy.
struct CameraUnavailableView: View {
    let reason: CameraUnavailableReason
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch reason {
        case .none:
            ContentUnavailableView {
                Label("No Camera Found", systemImage: "video.slash")
            } description: {
                Text("Connect a USB camera, or bring your iPhone close to this Mac to use it as a camera with Continuity Camera. You can also choose a file or a photo from Photos instead.")
            }
            .accessibilityIdentifier("camera-none")
        case .denied:
            ContentUnavailableView {
                Label("Camera Access Is Off", systemImage: "video.slash")
            } description: {
                Text("To take photos of labels, allow HealthTracker to use the camera in System Settings > Privacy & Security > Camera.")
            } actions: {
                #if os(macOS)
                Button("Open System Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                        openURL(url)
                    }
                }
                .accessibilityIdentifier("camera-open-settings")
                #endif
            }
            .accessibilityIdentifier("camera-denied")
        }
    }
}

/// Stands in for the camera in stub mode (`-stub-label-scanner`), so UI
/// tests run the capture through the same presentation as the real camera,
/// on CI machines and simulators without one. No capture session starts.
///
/// `-stub-camera-state none` or `denied` shows that state instead of a
/// photo, for screenshots. It is ignored outside stub mode.
struct StubCamera: View {
    let photo: CGImage?
    let onFinish: (CGImage?) -> Void

    static let stateKey = "stub-camera-state"

    private var unavailable: CameraUnavailableReason? {
        UserDefaults.standard.string(forKey: Self.stateKey).flatMap(CameraUnavailableReason.init(rawValue:))
    }

    var body: some View {
        NavigationStack {
            VStack {
                if let unavailable {
                    CameraUnavailableView(reason: unavailable)
                } else if let photo {
                    Image(decorative: photo, scale: 1)
                        .resizable()
                        .scaledToFit()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Camera")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onFinish(nil) }
                        .accessibilityIdentifier("camera-cancel")
                }
                if unavailable == nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Use Photo") { onFinish(photo) }
                            .keyboardShortcut(.defaultAction)
                            .accessibilityIdentifier("camera-use-photo")
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 460)
        #endif
    }
}

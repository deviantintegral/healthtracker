import HealthCore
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
                Text("To scan barcodes and take photos of labels, allow HealthTracker to use the camera in System Settings > Privacy & Security > Camera.")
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
/// Photo mode (`init(photo:onFinish:)`) shows `photo` and returns it on Use
/// Photo. Barcode mode (`init(barcodePhoto:onBarcode:)`) shows the photo as
/// its "preview" and, about a second after it appears, reports
/// `UITestSeed.sampleBarcode` with that photo, as the real camera does when
/// it reads a barcode.
///
/// Launch arguments, ignored outside stub mode:
/// - `-stub-camera-state none` or `denied` shows that state instead of a
///   photo, for screenshots; `absent` makes `hasCamera` false, so a sheet
///   shows no camera buttons.
/// - `-stub-camera-barcode none` keeps barcode mode scanning without a
///   result, so that state can be screenshotted and cancelled.
struct StubCamera: View {
    private enum Mode {
        case photo((CGImage?) -> Void)
        case barcode((ScannedBarcode?) -> Void)
    }

    private let photo: CGImage?
    private let mode: Mode

    static let stateKey = "stub-camera-state"
    static let barcodeKey = "stub-camera-barcode"

    /// Photo mode.
    init(photo: CGImage?, onFinish: @escaping (CGImage?) -> Void) {
        self.photo = photo
        mode = .photo(onFinish)
    }

    /// Barcode mode: reports the sample barcode with `barcodePhoto` once
    /// (nothing if it is nil), or nil on Cancel.
    init(barcodePhoto: CGImage?, onBarcode: @escaping (ScannedBarcode?) -> Void) {
        photo = barcodePhoto
        mode = .barcode(onBarcode)
    }

    /// Whether a sheet offers the stub camera: false with
    /// `-stub-camera-state absent`.
    static var hasCamera: Bool {
        UserDefaults.standard.string(forKey: stateKey) != "absent"
    }

    private var unavailable: CameraUnavailableReason? {
        UserDefaults.standard.string(forKey: Self.stateKey).flatMap(CameraUnavailableReason.init(rawValue:))
    }

    private var readsBarcodes: Bool {
        if case .barcode = mode { true } else { false }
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
                        .overlay(alignment: .bottom) {
                            if readsBarcodes {
                                Text("Point the camera at the barcode.")
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(.regularMaterial, in: Capsule())
                                    .padding()
                                    .accessibilityIdentifier("camera-barcode-scanning")
                            }
                        }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(readsBarcodes ? "Scan Barcode" : "Camera")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { cancel() }
                        .accessibilityIdentifier("camera-cancel")
                }
                if unavailable == nil, case .photo(let onFinish) = mode {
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
        .task { await simulateDetection() }
    }

    private func cancel() {
        switch mode {
        case .photo(let onFinish): onFinish(nil)
        case .barcode(let onBarcode): onBarcode(nil)
        }
    }

    /// Barcode mode: "reads" the sample barcode once the sheet has finished
    /// presenting.
    private func simulateDetection() async {
        guard case .barcode(let onBarcode) = mode, unavailable == nil, let photo,
              UserDefaults.standard.string(forKey: Self.barcodeKey) != "none"
        else { return }
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled else { return }
        onBarcode(ScannedBarcode(gtin: UITestSeed.sampleBarcode, photo: photo))
    }
}

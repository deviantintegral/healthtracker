#if os(macOS)
@preconcurrency import AVFoundation
import SwiftUI

/// Takes a photo with any camera the Mac can see: the built-in FaceTime
/// camera, a USB webcam, or an iPhone used as a webcam (Continuity
/// Camera). Starts on the system's preferred camera, which macOS sets to a
/// nearby iPhone when there is one; the toolbar's menu switches cameras.
///
/// Returns the photo upright and never mirrored (the preview may be, as in
/// Photo Booth, so label text reads correctly), or nil when cancelled.
/// Present it once, outside any form, and add the photo in the
/// presentation's `onDismiss` (issue #56).
struct MacCamera: View {
    let onFinish: (CGImage?) -> Void

    @State private var camera = MacCameraModel()

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Take Photo")
                .toolbar { toolbar }
        }
        .frame(minWidth: 640, minHeight: 520)
        .task { await camera.start() }
        // Stops the session when the sheet closes, so the camera light
        // goes off.
        .onDisappear { camera.stop() }
    }

    @ViewBuilder
    private var content: some View {
        switch camera.state {
        case .starting:
            ProgressView()
        case .unavailable(let reason):
            CameraUnavailableView(reason: reason)
        case .previewing, .capturing:
            CameraPreview(session: camera.session)
                .accessibilityLabel("Camera preview")
                .accessibilityIdentifier("camera-preview")
        case .captured(let photo):
            Image(decorative: photo, scale: 1)
                .resizable()
                .scaledToFit()
                .accessibilityIdentifier("camera-photo")
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { onFinish(nil) }
                .accessibilityIdentifier("camera-cancel")
        }
        if camera.devices.count > 1, !camera.state.isCaptured {
            ToolbarItem(placement: .automatic) {
                Picker("Camera", selection: Binding(get: { camera.selectedID }, set: { camera.select($0) })) {
                    ForEach(camera.devices, id: \.uniqueID) { device in
                        Text(device.localizedName).tag(Optional(device.uniqueID))
                    }
                }
                .accessibilityIdentifier("camera-menu")
            }
        }
        if camera.state.isLive {
            ToolbarItem(placement: .confirmationAction) {
                Button("Take Photo") { camera.capture() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(camera.state.isCapturing)
                    .accessibilityIdentifier("camera-take")
            }
        }
        if let photo = camera.state.photo {
            ToolbarItem(placement: .automatic) {
                Button("Retake") { camera.retake() }
                    .accessibilityIdentifier("camera-retake")
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Use Photo") { onFinish(photo) }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("camera-use-photo")
            }
        }
    }

    /// Whether to offer Take Photo…: a camera is connected, or an iPhone
    /// can be used with Continuity Camera. Doesn't ask for access.
    static var hasCamera: Bool {
        !MacCameraModel.discovery().devices.isEmpty
    }
}

/// The camera's state and its capture session.
@MainActor
@Observable
final class MacCameraModel {
    enum State {
        case starting
        case unavailable(CameraUnavailableReason)
        case previewing
        case capturing
        case captured(CGImage)

        var photo: CGImage? { if case .captured(let photo) = self { photo } else { nil } }
        var isCaptured: Bool { photo != nil }
        var isCapturing: Bool { if case .capturing = self { true } else { false } }
        /// Showing the live preview.
        var isLive: Bool {
            switch self {
            case .previewing, .capturing: true
            default: false
            }
        }
    }

    private(set) var state = State.starting
    private(set) var devices: [AVCaptureDevice] = []
    private(set) var selectedID: String?

    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let controller: CaptureController
    @ObservationIgnored private lazy var discoverySession = MacCameraModel.discovery()
    @ObservationIgnored private var devicesObservation: NSKeyValueObservation?
    /// Set when the sheet closes, so a permission prompt or device change
    /// that finishes afterwards doesn't turn the camera back on.
    @ObservationIgnored private var stopped = false

    init() {
        controller = CaptureController(session: session)
    }

    /// Built-in, external (USB) and Continuity Camera devices.
    nonisolated static func discovery() -> AVCaptureDevice.DiscoverySession {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
            mediaType: .video,
            position: .unspecified
        )
    }

    func start() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            // The system prompt appears here, on first use.
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                state = .unavailable(.denied)
                return
            }
        default:
            state = .unavailable(.denied)
            return
        }
        guard !stopped else { return }
        // Cameras come and go (a USB camera unplugged, an iPhone moved
        // away), so keep the menu current.
        devicesObservation = discoverySession.observe(\.devices) { [weak self] _, _ in
            let model = self
            Task { @MainActor in model?.devicesChanged() }
        }
        devicesChanged()
    }

    func stop() {
        stopped = true
        devicesObservation = nil
        controller.stop()
    }

    func select(_ id: String?) {
        guard let id, id != selectedID, let device = devices.first(where: { $0.uniqueID == id }) else { return }
        // Remembered by macOS as the user's choice, and reflected in
        // `systemPreferredCamera` next time.
        AVCaptureDevice.userPreferredCamera = device
        use(device)
    }

    func capture() {
        guard case .previewing = state else { return }
        state = .capturing
        controller.capture { [weak self] data in
            let model = self
            Task { @MainActor in model?.finishCapture(data) }
        }
    }

    func retake() {
        guard state.isCaptured else { return }
        state = .previewing
        // Cameras may have come or gone while the photo was shown.
        devicesChanged()
        controller.resume()
    }

    private func finishCapture(_ data: Data?) {
        guard case .capturing = state else { return }
        if let data, let photo = ImageImport.image(from: data) {
            controller.pause()
            state = .captured(photo)
        } else {
            state = .previewing
        }
    }

    private func devicesChanged() {
        guard !stopped else { return }
        devices = discoverySession.devices
        // Keep the photo being reviewed, and the camera off, until Retake.
        guard !state.isCaptured else { return }
        guard !devices.isEmpty else {
            selectedID = nil
            controller.stop()
            state = .unavailable(.none)
            return
        }
        if let selectedID, devices.contains(where: { $0.uniqueID == selectedID }) {
            if case .unavailable = state { state = .previewing }
            return
        }
        let preferred = AVCaptureDevice.systemPreferredCamera.flatMap { preferred in
            devices.first { $0.uniqueID == preferred.uniqueID }
        }
        use(preferred ?? devices[0])
    }

    private func use(_ device: AVCaptureDevice) {
        selectedID = device.uniqueID
        controller.use(device)
        state = .previewing
    }
}

/// Owns the capture session's configuration and runs it on its own queue,
/// since starting and stopping a session blocks.
private final class CaptureController: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let session: AVCaptureSession
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "ca.furrypaws.healthtracker.camera")
    // Touched only on `queue`.
    private var input: AVCaptureDeviceInput?
    private var completion: (@Sendable (Data?) -> Void)?

    init(session: AVCaptureSession) {
        self.session = session
        super.init()
    }

    func use(_ device: AVCaptureDevice) {
        queue.async { [self] in
            session.beginConfiguration()
            session.sessionPreset = .photo
            if let input { session.removeInput(input) }
            input = nil
            if let newInput = try? AVCaptureDeviceInput(device: device), session.canAddInput(newInput) {
                session.addInput(newInput)
                input = newInput
            }
            if !session.outputs.contains(output), session.canAddOutput(output) {
                session.addOutput(output)
            }
            // Label text must read the right way round, whatever the
            // preview does.
            if let connection = output.connection(with: .video), connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
            session.commitConfiguration()
            // The largest photo the camera can take: webcams are low
            // resolution, so every pixel helps the label reading. Read after
            // the commit, since the preset can change the active format.
            output.maxPhotoDimensions = device.activeFormat.supportedMaxPhotoDimensions
                .max { $0.width * $0.height < $1.width * $1.height } ?? CMVideoDimensions()
            if !session.isRunning { session.startRunning() }
        }
    }

    func capture(_ completion: @escaping @Sendable (Data?) -> Void) {
        queue.async { [self] in
            guard session.isRunning, output.connection(with: .video) != nil else {
                completion(nil)
                return
            }
            self.completion = completion
            let settings = AVCapturePhotoSettings()
            settings.maxPhotoDimensions = output.maxPhotoDimensions
            output.capturePhoto(with: settings, delegate: self)
        }
    }

    /// Called last for every capture, so one that ends without a photo
    /// still re-enables Take Photo.
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        queue.async { [self] in
            completion?(nil)
            completion = nil
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        queue.async { [self] in
            completion?(data)
            completion = nil
        }
    }

    /// Freezes the preview on the taken photo's moment and turns the
    /// camera off while the photo is reviewed.
    func pause() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    func resume() {
        queue.async { [self] in
            if !session.isRunning, input != nil { session.startRunning() }
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
            if let input { session.removeInput(input) }
            input = nil
        }
    }
}

/// The live preview, through AppKit because SwiftUI has no camera view.
private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        return view
    }

    func updateNSView(_ view: PreviewView, context: Context) {}

    final class PreviewView: NSView {
        let previewLayer = AVCaptureVideoPreviewLayer()

        override init(frame: NSRect) {
            super.init(frame: frame)
            previewLayer.videoGravity = .resizeAspect
            layer = previewLayer
            wantsLayer = true
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    }
}
#endif

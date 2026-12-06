#if os(macOS)
@preconcurrency import AVFoundation
import CoreImage
import HealthCore
import SwiftUI
import Vision

/// The Mac's camera sheet, with any camera the Mac can see: the built-in
/// FaceTime camera, a USB webcam, or an iPhone used as a webcam (Continuity
/// Camera). Starts on the system's preferred camera, which macOS sets to a
/// nearby iPhone when there is one; the toolbar's menu switches cameras.
///
/// It has two modes:
/// - Photo (`init(onFinish:)`): takes a photo, which the user reviews.
///   Returns it upright and never mirrored (the preview may be, as in Photo
///   Booth, so label text reads correctly), or nil when cancelled.
/// - Barcode (`init(onBarcode:)`): reads EAN-13, EAN-8 and UPC-E barcodes
///   live from the preview, as iOS does. On the first valid one it takes a
///   still (the front photo; the detection frame if the still fails) and
///   returns both, or nil when cancelled.
///
/// Present it once, outside any form, and use the result in the
/// presentation's `onDismiss` (issue #56).
struct MacCamera: View {
    private enum Mode {
        case photo((CGImage?) -> Void)
        case barcode((ScannedBarcode?) -> Void)
    }

    private let mode: Mode

    @State private var camera: MacCameraModel

    /// Photo mode.
    init(onFinish: @escaping (CGImage?) -> Void) {
        mode = .photo(onFinish)
        _camera = State(initialValue: MacCameraModel(readsBarcodes: false))
    }

    /// Barcode mode: reports the barcode and front photo once, or nil on
    /// Cancel.
    init(onBarcode: @escaping (ScannedBarcode?) -> Void) {
        mode = .barcode(onBarcode)
        _camera = State(initialValue: MacCameraModel(readsBarcodes: true))
    }

    private var readsBarcodes: Bool {
        if case .barcode = mode { true } else { false }
    }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle(readsBarcodes ? "Scan Barcode" : "Take Photo")
                .toolbar { toolbar }
        }
        .frame(minWidth: 640, minHeight: 520)
        .task { await camera.start() }
        // Stops the session when the sheet closes, so the camera light
        // goes off.
        .onDisappear { camera.stop() }
        .onChange(of: camera.scanned?.gtin) {
            if case .barcode(let onBarcode) = mode, let scanned = camera.scanned {
                onBarcode(scanned)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch camera.state {
        case .starting:
            ProgressView()
        case .unavailable(let reason):
            CameraUnavailableView(reason: reason)
        case .previewing, .capturing:
            preview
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
        case .found:
            preview
                .overlay {
                    ProgressView("Barcode found")
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityIdentifier("camera-barcode-found")
                }
        case .captured(let photo):
            Image(decorative: photo, scale: 1)
                .resizable()
                .scaledToFit()
                .accessibilityIdentifier("camera-photo")
        }
    }

    private var preview: some View {
        CameraPreview(session: camera.session)
            .accessibilityLabel("Camera preview")
            .accessibilityIdentifier("camera-preview")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { cancel() }
                .accessibilityIdentifier("camera-cancel")
        }
        if camera.devices.count > 1, !camera.state.holdsCamera {
            ToolbarItem(placement: .automatic) {
                Picker("Camera", selection: Binding(get: { camera.selectedID }, set: { camera.select($0) })) {
                    ForEach(camera.devices, id: \.uniqueID) { device in
                        Text(device.localizedName).tag(Optional(device.uniqueID))
                    }
                }
                .accessibilityIdentifier("camera-menu")
            }
        }
        if case .photo(let onFinish) = mode {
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
    }

    private func cancel() {
        switch mode {
        case .photo(let onFinish):
            onFinish(nil)
        case .barcode(let onBarcode):
            // Stops reading now, not when the sheet has closed, so a barcode
            // found meanwhile can't override Cancel.
            camera.stop()
            onBarcode(nil)
        }
    }

    /// Whether to offer the camera: a camera is connected, or an iPhone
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
        /// Barcode mode: a barcode was read and the still is being taken.
        case found
        case captured(CGImage)

        var photo: CGImage? { if case .captured(let photo) = self { photo } else { nil } }
        var isCaptured: Bool { photo != nil }
        var isCapturing: Bool { if case .capturing = self { true } else { false } }
        var isFound: Bool { if case .found = self { true } else { false } }
        /// Showing the live preview.
        var isLive: Bool {
            switch self {
            case .previewing, .capturing: true
            default: false
            }
        }
        /// A photo is being reviewed or a found barcode's still is being
        /// taken: the session and the selected camera are left alone.
        var holdsCamera: Bool { isCaptured || isFound }
    }

    private(set) var state = State.starting
    private(set) var devices: [AVCaptureDevice] = []
    private(set) var selectedID: String?
    /// Barcode mode: the barcode read and its front photo, set once.
    private(set) var scanned: ScannedBarcode?

    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let controller: CaptureController
    @ObservationIgnored private lazy var discoverySession = MacCameraModel.discovery()
    @ObservationIgnored private var devicesObservation: NSKeyValueObservation?
    /// Set when the sheet closes, so a permission prompt or device change
    /// that finishes afterwards doesn't turn the camera back on.
    @ObservationIgnored private var stopped = false

    init(readsBarcodes: Bool = false) {
        controller = CaptureController(session: session, readsBarcodes: readsBarcodes)
        if readsBarcodes {
            startReading()
        }
    }

    /// Barcode mode: reads frames until the first valid barcode.
    private func startReading() {
        controller.readBarcodes { [weak self] gtin, frame in
            let model = self
            Task { @MainActor in model?.barcodeFound(gtin, frame: frame) }
        }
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
        controller.stopReading()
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

    /// Barcode mode: the live reader found `gtin` in `frame`. Takes a
    /// full-resolution still for the front photo.
    private func barcodeFound(_ gtin: GTIN, frame: CGImage) {
        guard !stopped, scanned == nil else { return }
        guard state.isLive else {
            // Found while the camera was briefly unavailable (for example
            // switching cameras): keep reading.
            if !state.isFound { startReading() }
            return
        }
        state = .found
        controller.capture { [weak self] data in
            let model = self
            Task { @MainActor in model?.finishBarcode(gtin, frame: frame, data: data) }
        }
    }

    /// Uses the still, or the frame the barcode was found in if the still
    /// failed, so a found barcode always has a front photo.
    private func finishBarcode(_ gtin: GTIN, frame: CGImage, data: Data?) {
        guard !stopped, case .found = state, scanned == nil else { return }
        controller.pause()
        scanned = ScannedBarcode(gtin: gtin, photo: data.flatMap(ImageImport.image(from:)) ?? frame)
    }

    private func devicesChanged() {
        guard !stopped else { return }
        devices = discoverySession.devices
        // Keep the photo being reviewed, or the found barcode's still, and
        // the camera as it is.
        guard !state.holdsCamera else { return }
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
/// since starting and stopping a session blocks. In barcode mode it also
/// reads the video frames, on a second queue.
private final class CaptureController: NSObject, AVCapturePhotoCaptureDelegate,
    AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let session: AVCaptureSession
    private let readsBarcodes: Bool
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "ca.furrypaws.healthtracker.camera")
    // Touched only on `queue`.
    private var input: AVCaptureDeviceInput?
    private var completion: (@Sendable (Data?) -> Void)?

    /// Barcode mode only: frames for the live reader.
    private let videoOutput = AVCaptureVideoDataOutput()
    private let videoQueue = DispatchQueue(label: "ca.furrypaws.healthtracker.camera.video")
    private lazy var imageContext = CIContext()
    // Touched only on `videoQueue`. A nil handler means not reading:
    // before reading starts, after a barcode is found, and once stopped.
    private var onBarcode: (@Sendable (GTIN, CGImage) -> Void)?
    private var lastRead: ContinuousClock.Instant?

    /// How often a frame is read: a few a second, so a slow Mac isn't kept
    /// busy.
    private static let readInterval = Duration.milliseconds(250)

    init(session: AVCaptureSession, readsBarcodes: Bool) {
        self.session = session
        self.readsBarcodes = readsBarcodes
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
            if readsBarcodes {
                addVideoOutput()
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

    /// Barcode mode: adds the frames output (once; it stays when cameras
    /// are switched) and unmirrors it, since a mirrored barcode doesn't
    /// read. Runs on `queue`, inside the session's configuration.
    private func addVideoOutput() {
        if !session.outputs.contains(videoOutput), session.canAddOutput(videoOutput) {
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
            session.addOutput(videoOutput)
        }
        if let connection = videoOutput.connection(with: .video), connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = false
        }
    }

    /// Starts reading frames: `handler` gets the first valid barcode and
    /// the frame it was in, once.
    func readBarcodes(_ handler: @escaping @Sendable (GTIN, CGImage) -> Void) {
        videoQueue.async { [self] in
            onBarcode = handler
        }
    }

    func stopReading() {
        videoQueue.async { [self] in
            onBarcode = nil
        }
    }

    /// Reads one frame at a time (the queue is serial and reading is
    /// synchronous) and at most every `readInterval`.
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let handler = onBarcode else { return }
        let now = ContinuousClock.now
        if let lastRead, lastRead.duration(to: now) < Self.readInterval { return }
        lastRead = now
        guard let pixelBuffer = sampleBuffer.imageBuffer else { return }
        let request = VNDetectBarcodesRequest()
        request.symbologies = BarcodeReader.visionSymbologies
        let requestHandler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        guard (try? requestHandler.perform([request])) != nil,
              let gtin = BarcodeReader.gtin(in: request.results ?? [])
        else { return }
        let image = CIImage(cvPixelBuffer: pixelBuffer)
        guard let frame = imageContext.createCGImage(image, from: image.extent) else { return }
        // Stop reading: the first barcode wins.
        onBarcode = nil
        handler(gtin, frame)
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
            // The output may hold its delegate (this controller), which
            // holds the session: remove it so neither leaks. `use(_:)` adds
            // it again.
            if session.outputs.contains(videoOutput) { session.removeOutput(videoOutput) }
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

import HealthCore
import HealthStore
import LabelScanning
import PhotosUI
import SwiftData
import SwiftUI
#if os(iOS)
import AVFoundation
import VisionKit
#endif

/// The fast path for a packaged food: scan its barcode, and when the user
/// already has the food, or the bundled barcode data has the product, the
/// food is ready at once. The label scan that checks it runs in the
/// background, from a photo of the Nutrition Facts panel, and any
/// differences wait in To Review. When the barcode is unknown, the user
/// takes the front and panel photos and goes back to what they were doing;
/// the draft waits in To Review.
///
/// iOS scans the barcode with the live camera scanner. The Mac reads it
/// from a photo of the product (opened, dropped, pasted or taken with an
/// iPhone through Continuity Camera), which is also the scan's front photo.
struct BarcodeCaptureSheet: View {
    /// The presenting window's undo manager, which records the save.
    var undoManager: UndoManager?
    /// Opens the file picker straight away (File > New Food from Barcode
    /// Photo…).
    var choosesFiles = false
    /// Called with the food a barcode found, or that a hit saved.
    var onChoose: ((Food) -> Void)?

    private enum Step: Equatable {
        /// Waiting for a barcode.
        case barcode
        /// A bundled product: its panel photo checks it.
        case found(BarcodeProduct)
        /// An unknown barcode (or none): both photos, read in the background.
        case photos(GTIN?)
    }

    private enum Slot { case front, panel }

    @State private var step = Step.barcode
    @State private var photos = ScanPhotos()
    /// The Mac's photo read for a barcode that had none.
    @State private var noBarcodeFound = false
    @State private var fileImporterShown = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var pickerSlot: Slot?
    @State private var scannedGTIN: GTIN?
    /// The barcode file a found product came from.
    @State private var foundSource: BarcodeSourceInfo?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    #if os(iOS)
    @State private var cameraSlot: Slot?
    /// The camera's photo, held until the camera has finished closing.
    @State private var capturedPhoto: CGImage?
    #endif

    var body: some View {
        NavigationStack {
            Form {
                switch step {
                case .barcode:
                    barcodeStep
                case .found(let product):
                    foundStep(product)
                case .photos:
                    photosStep
                }
            }
            .formStyle(.grouped)
            #if os(macOS)
            .importsImages { images in Task { await add(images) } }
            #endif
            .navigationTitle(title)
            .toolbar { toolbar }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            pickerItem = nil
            let slot = pickerSlot
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = ImageImport.image(from: data) {
                    await add([image], to: slot)
                }
            }
        }
        .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            let images = urls.compactMap { ImageImport.image(contentsOf: $0) }
            Task { await add(images) }
        }
        .task {
            if choosesFiles {
                fileImporterShown = true
            }
        }
        #if os(iOS)
        // One presenter outside the form, as in `CaptureSheet` (issue #56).
        .fullScreenCover(isPresented: cameraShown, onDismiss: addCapturedPhoto) {
            camera
        }
        #endif
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 480)
        #endif
    }

    private var title: LocalizedStringKey {
        switch step {
        case .barcode: "Scan Barcode"
        case .found: "Check the Label"
        case .photos: "New Food from Photos"
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        switch step {
        case .barcode:
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                // No barcode on the package: photograph the label instead.
                Button("No Barcode") { step = .photos(nil) }
                    .accessibilityIdentifier("barcode-none")
            }
        case .found(let product):
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            // Saves the food, and with a panel photo also queues its check.
            ToolbarItem(placement: .confirmationAction) {
                if photos.panel == nil {
                    Button("Save") { save(product, checking: false) }
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("barcode-save")
                } else {
                    Button("Check Label") { save(product, checking: true) }
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("barcode-check-label")
                }
            }
        case .photos(let gtin):
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Read Later") { queueDraft(barcode: gtin) }
                    .disabled(photos.isEmpty)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("barcode-read-later")
            }
        }
    }

    // MARK: Steps

    @ViewBuilder
    private var barcodeStep: some View {
        if LabelScanService.isStubbed {
            // UI tests can't point a camera at a package.
            Section {
                Button("Use Sample Barcode") { Task { await found(UITestSeed.sampleBarcode, front: nil) } }
                    .accessibilityIdentifier("barcode-use-sample")
                Button("Use Unknown Barcode") { Task { await found(UITestSeed.unknownBarcode, front: nil) } }
                    .accessibilityIdentifier("barcode-use-unknown")
            }
        }
        #if os(iOS)
        BarcodeScannerSection(onFound: { gtin in Task { await found(gtin, front: nil) } })
        Section {
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label("Choose Photo of Barcode", systemImage: "photo.on.rectangle")
            }
            .simultaneousGesture(TapGesture().onEnded { pickerSlot = .front })
            .accessibilityIdentifier("barcode-library")
        } footer: {
            Text("Packages without a known barcode can still be added from photos of the label. They're read in the background.")
        }
        #else
        Section {
            Text("Add a photo of the product that shows its barcode. Drop or paste it here, choose it from a folder, or take it with your iPhone using File > Import from iPhone.")
                .foregroundStyle(.secondary)
            HStack {
                Button("Choose File…") { fileImporterShown = true }
                    .accessibilityIdentifier("barcode-choose")
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Text("Choose from Photos…")
                }
            }
        }
        if noBarcodeFound {
            Section {
                Label("No barcode was found in that photo.", systemImage: "barcode.viewfinder")
                    .accessibilityIdentifier("barcode-not-found")
                Button("Add from Photos Instead") { step = .photos(nil) }
            }
        }
        #endif
    }

    @ViewBuilder
    private func foundStep(_ product: BarcodeProduct) -> some View {
        Section {
            LabeledContent("Name", value: product.name)
                .accessibilityIdentifier("barcode-found-name")
            if let brand = product.brand {
                LabeledContent("Brand", value: brand)
            }
            LabeledContent("Barcode") {
                Text(verbatim: product.gtin.displayCode).monospacedDigit()
            }
            if let foundSource {
                LabeledContent("Source") {
                    Text(verbatim: foundSource.name)
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityIdentifier("barcode-found-source")
            }
        } header: {
            Text("Found")
        } footer: {
            Text("Save adds this food from a product database. Add a photo of the Nutrition Facts panel to check it: the label is read in the background, and anything that differs waits in To Review.")
        }
        intelligenceNotice
        samplePhotosButton
        photoSection(.panel, title: "Nutrition Panel")
    }

    /// UI tests can't use the camera on the Mac or the file panel: this
    /// fills the empty photo slots with the drawn samples.
    @ViewBuilder
    private var samplePhotosButton: some View {
        if LabelScanService.isStubbed {
            Section {
                Button("Use Sample Photos") {
                    let sample = LabelScanService.samplePhotos()
                    if case .photos = step, photos.front == nil { photos.front = sample.front }
                    if photos.panel == nil { photos.panel = sample.panel }
                }
                .accessibilityIdentifier("barcode-use-sample-photos")
            }
        }
    }

    @ViewBuilder
    private var photosStep: some View {
        Section {
            if case .photos(let gtin?) = step {
                LabeledContent("Barcode") {
                    Text(verbatim: gtin.displayCode).monospacedDigit()
                }
                .accessibilityIdentifier("barcode-unknown-code")
            }
            Text("Take a photo of the product's front and one of its Nutrition Facts panel. The label is read in the background; the new food waits in To Review for you to check and save.")
                .foregroundStyle(.secondary)
        }
        intelligenceNotice
        samplePhotosButton
        photoSection(.front, title: "Front")
        photoSection(.panel, title: "Nutrition Panel")
    }

    /// Says up front when the label can't be read here.
    @ViewBuilder
    private var intelligenceNotice: some View {
        if let reason = LabelScanService.unavailableReason {
            Section {
                Label {
                    Text("\(reason.message) The photos will wait in To Review.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.yellow)
                }
                .accessibilityIdentifier("barcode-intelligence-notice")
                #if os(iOS)
                if reason.canOpenSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                    Link("Open Settings", destination: url)
                }
                #endif
            }
        }
    }

    private func photoSection(_ slot: Slot, title: LocalizedStringKey) -> some View {
        let image = slot == .front ? photos.front : photos.panel
        let name = slot == .front ? "front" : "panel"
        return Section(title) {
            if let image {
                HStack(alignment: .top) {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 200)
                    Spacer()
                    Button("Remove", role: .destructive) { set(slot, nil) }
                        .accessibilityIdentifier("barcode-remove-\(name)")
                }
            } else {
                #if os(iOS)
                if UIImagePickerController.isSourceTypeAvailable(.camera) || LabelScanService.isStubbed {
                    Button("Take Photo", systemImage: "camera") { cameraSlot = slot }
                        .accessibilityIdentifier("barcode-camera-\(name)")
                }
                #else
                Button("Choose File…") {
                    pickerSlot = slot
                    fileImporterShown = true
                }
                .accessibilityIdentifier("barcode-choose-\(name)")
                #endif
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Choose from Library", systemImage: "photo.on.rectangle")
                }
                .simultaneousGesture(TapGesture().onEnded { pickerSlot = slot })
                .accessibilityIdentifier("barcode-library-\(name)")
            }
        }
    }

    // MARK: Actions

    /// A barcode was read: the user's own food, a bundled product, or a
    /// miss. Nothing is saved yet.
    private func found(_ gtin: GTIN, front: CGImage?) async {
        scannedGTIN = gtin
        if front != nil { photos.front = front }
        if let food = BarcodeFoodStore.existingFood(for: gtin, in: modelContext) {
            onChoose?(food)
            dismiss()
        } else if let (product, source) = BarcodeFoodStore.bundledProduct(for: gtin, region: BarcodeRegion.current) {
            foundSource = source
            step = .found(product)
        } else {
            step = .photos(gtin)
        }
    }

    /// Saves the bundled product as a food, and queues the label check, in
    /// one undoable edit.
    private func save(_ product: BarcodeProduct, checking: Bool) {
        let food = modelContext.edit(undoManager: undoManager) { () -> Food? in
            guard let match = BarcodeFoodStore.food(for: product.gtin, region: BarcodeRegion.current, in: modelContext) else { return nil }
            let food: Food
            switch match {
            case .existing(let existing): food = existing
            case .created(let created, _, _): food = created
            }
            if checking {
                PendingScan.queue(
                    deviceID: ScanDevice.id,
                    barcode: product.gtin,
                    food: food,
                    frontPhotoData: ScanPhotoData.jpeg(photos.front),
                    panelPhotoData: ScanPhotoData.jpeg(photos.panel),
                    in: modelContext
                )
            }
            return food
        }
        PendingScanRunner.shared?.runWaitingScans()
        if let food { onChoose?(food) }
        dismiss()
    }

    /// Queues the photos to be read in the background, as a draft that
    /// waits in To Review.
    private func queueDraft(barcode: GTIN?) {
        _ = modelContext.edit(undoManager: undoManager) {
            PendingScan.queue(
                deviceID: ScanDevice.id,
                barcode: barcode,
                frontPhotoData: ScanPhotoData.jpeg(photos.front),
                panelPhotoData: ScanPhotoData.jpeg(photos.panel),
                in: modelContext
            )
        }
        PendingScanRunner.shared?.runWaitingScans()
        dismiss()
    }

    private func set(_ slot: Slot, _ image: CGImage?) {
        if slot == .front { photos.front = image } else { photos.panel = image }
    }

    /// Photos from the file picker, a drop, a paste or the library. While
    /// waiting for a barcode, the first is read for one (and kept as the
    /// front). Otherwise they fill `slot`, or the empty slots in order.
    private func add(_ images: [CGImage], to slot: Slot? = nil) async {
        guard let first = images.first else { return }
        if step == .barcode {
            noBarcodeFound = false
            if let gtin = await BarcodeReader.gtin(in: first) {
                await found(gtin, front: first)
            } else {
                photos.front = first
                #if os(iOS)
                step = .photos(nil)
                #else
                noBarcodeFound = true
                #endif
            }
            return
        }
        if let slot {
            set(slot, first)
            return
        }
        var remaining = images[...]
        if case .found = step {
            photos.panel = remaining.first
            return
        }
        if photos.front == nil, let image = remaining.popFirst() { photos.front = image }
        if photos.panel == nil, let image = remaining.popFirst() { photos.panel = image }
    }

    #if os(iOS)
    private var cameraShown: Binding<Bool> {
        Binding(get: { cameraSlot != nil }, set: { if !$0 { cameraSlot = nil } })
    }

    /// The system camera, or in stub mode a stand-in that returns a sample
    /// photo for the slot.
    @ViewBuilder
    private var camera: some View {
        if LabelScanService.isStubbed {
            let sample = LabelScanService.samplePhotos()
            StubCamera(photo: cameraSlot == .front ? sample.front : sample.panel, onFinish: finishCapture)
        } else {
            CameraPicker(onFinish: finishCapture)
                .ignoresSafeArea()
        }
    }

    private func finishCapture(_ image: CGImage?) {
        capturedPhoto = image
        pickerSlot = cameraSlot
        cameraSlot = nil
    }

    /// Runs once the camera has finished closing.
    private func addCapturedPhoto() {
        guard let capturedPhoto, let slot = pickerSlot else { return }
        self.capturedPhoto = nil
        set(slot, capturedPhoto)
    }
    #endif
}

#if os(iOS)
/// The live barcode scanner, or why it can't run: camera access turned off
/// (with a way to Settings), or a device without the scanner.
private struct BarcodeScannerSection: View {
    let onFound: (GTIN) -> Void

    @State private var access = CameraAccess.current
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            switch access {
            case .denied:
                ContentUnavailableView {
                    Label("Camera Access Is Off", systemImage: "camera.fill")
                        .accessibilityIdentifier("barcode-camera-denied")
                } description: {
                    Text("Turn on camera access for HealthTracker in Settings to scan barcodes. You can still choose a photo of the barcode.")
                } actions: {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Button("Open Settings") { openURL(url) }
                            .accessibilityIdentifier("barcode-open-settings")
                    }
                }
            case .unavailable:
                Text("This device can't scan barcodes with the camera. Choose a photo of the barcode instead.")
                    .foregroundStyle(.secondary)
            case .notDetermined, .available:
                LiveBarcodeScanner(onFound: onFound)
                    .frame(height: 280)
                    .listRowInsets(EdgeInsets())
                    .accessibilityLabel("Barcode scanner")
            }
        } footer: {
            if access == .available || access == .notDetermined {
                Text("Point the camera at the barcode.")
            }
        }
        .task {
            if access == .notDetermined {
                access = await AVCaptureDevice.requestAccess(for: .video) ? CameraAccess.current : .denied
            }
        }
    }
}

private enum CameraAccess: Equatable {
    case available
    case notDetermined
    case denied
    case unavailable

    /// UI tests pass this with the stub to see the denied state.
    static let stubDeniedArgument = "-stub-camera-denied"

    @MainActor
    static var current: CameraAccess {
        if ProcessInfo.processInfo.arguments.contains(stubDeniedArgument) { return .denied }
        if LabelScanService.isStubbed { return .unavailable }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted: return .denied
        case .notDetermined: return .notDetermined
        default: return DataScannerViewController.isSupported ? .available : .unavailable
        }
    }
}

/// VisionKit's live data scanner, through UIKit because SwiftUI has no
/// barcode scanner view. Reports the first valid retail barcode once.
private struct LiveBarcodeScanner: UIViewControllerRepresentable {
    let onFound: (GTIN) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        if DataScannerViewController.isAvailable, !scanner.isScanning {
            try? scanner.startScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFound: onFound) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onFound: (GTIN) -> Void
        private var reported = false

        init(onFound: @escaping (GTIN) -> Void) {
            self.onFound = onFound
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !reported else { return }
            for item in addedItems {
                guard case .barcode(let barcode) = item, let payload = barcode.payloadStringValue,
                      let gtin = GTIN(payload, symbology: BarcodeReader.symbology(barcode.observation.symbology))
                else { continue }
                reported = true
                dataScanner.stopScanning()
                onFound(gtin)
                return
            }
        }
    }
}
#endif

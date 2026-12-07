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

    @State private var step = Step.barcode
    @State private var photos = ScanPhotos()
    /// The Mac's photo read for a barcode that had none.
    @State private var noBarcodeFound = false
    /// The Mac's last file or Photos item for the barcode step that couldn't
    /// be read.
    @State private var barcodeUnreadable = false
    @State private var fileImporterShown = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var scannedGTIN: GTIN?
    /// The barcode file a found product came from.
    @State private var foundSource: BarcodeSourceInfo?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    #if os(iOS)
    @State private var pickerSlot: ScanSlot?
    @State private var cameraSlot: ScanSlot?
    /// The camera's photo, held until the camera has finished closing.
    @State private var capturedPhoto: CGImage?
    #else
    /// The slot the file panel, Photos picker or camera was opened for; nil
    /// is the barcode step.
    @State private var target: ScanSlot?
    @State private var photosPickerShown = false
    @State private var cameraShown = false
    /// The camera's photo or barcode, held until the camera has finished
    /// closing (issue #56).
    @State private var capturedPhoto: CGImage?
    @State private var scannedBarcode: ScannedBarcode?
    /// Slots whose last file or Photos item couldn't be read.
    @State private var unreadable: Set<ScanSlot> = []
    /// The Photos item each slot is still loading. A newer choice or Remove
    /// drops it, so a slow load can't overwrite a later photo.
    @State private var photosLoads: [ScanSlot: UUID] = [:]
    @State private var canTakePhoto = LabelScanService.isStubbed && StubCamera.hasCamera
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
        #if os(iOS)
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
        // File > New Food from Barcode Photo… on an iPad with a keyboard.
        .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result, let image = ImageImport.image(contentsOf: url) else { return }
            Task { await add([image]) }
        }
        .task {
            if choosesFiles {
                fileImporterShown = true
            }
        }
        // One presenter outside the form, as in `CaptureSheet` (issue #56).
        .fullScreenCover(isPresented: cameraShown, onDismiss: addCapturedPhoto) {
            camera
        }
        #else
        // One file panel, Photos picker and camera for the barcode step and
        // both slots, outside the form (the issue #56 rule). Each serves
        // what opened it, `target`.
        .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.image]) { result in
            let slot = target
            guard case .success(let url) = result else { return }
            let image = ImageImport.image(contentsOf: url)
            if let slot { set(image, in: slot) } else { addBarcodePhoto(image) }
        }
        .photosPicker(isPresented: $photosPickerShown, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            pickerItem = nil
            let slot = target
            let load = UUID()
            if let slot { photosLoads[slot] = load }
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                let image = data.flatMap(ImageImport.image(from:))
                if let slot {
                    guard photosLoads[slot] == load else { return }
                    photosLoads[slot] = nil
                    set(image, in: slot)
                } else {
                    addBarcodePhoto(image)
                }
            }
        }
        .sheet(isPresented: $cameraShown, onDismiss: useCameraResult) {
            camera
        }
        // Read in the body, so the buttons re-render the presenters when
        // they set them (issue #34).
        .observes(cameraShown)
        .observes(fileImporterShown)
        .observes(photosPickerShown)
        .task {
            if !LabelScanService.isStubbed {
                canTakePhoto = MacCamera.hasCamera
            }
            if choosesFiles {
                choose(.file, for: nil)
            }
        }
        .frame(minWidth: 460, minHeight: 520)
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
                // Nothing to save until a barcode is found (a scan moves on
                // by itself), so Save stays disabled, as Scan Label's Read
                // Label does until it has photos (issue #166).
                Button("Save") {}
                    .disabled(true)
                    .accessibilityIdentifier("barcode-save-waiting")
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
            // One sentence on what to do; the other ways to add a photo go
            // in the footer (issue #210, rule 7 in docs/ui-text.md).
            Text(canTakePhoto
                ? "Scan the barcode with a camera or your iPhone, or add a photo of the product that shows its barcode."
                : "Add a photo of the product that shows its barcode.")
                .foregroundStyle(.secondary)
            // One row when the buttons fit, else one each, so no title
            // truncates in a narrow sheet.
            ViewThatFits(in: .horizontal) {
                HStack { barcodeSourceButtons }
                VStack(alignment: .leading) { barcodeSourceButtons }
            }
            if barcodeUnreadable {
                Label("This file isn't a photo HealthTracker can read.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("barcode-message")
            }
        } footer: {
            Text(canTakePhoto
                ? "You can also drop or paste a photo here, or use File > Import from iPhone or iPad."
                : "You can also drop or paste a photo here, or use File > Import from iPhone or iPad. To scan with a camera, connect a camera or bring your iPhone close to this Mac, then open Scan Barcode again.")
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

    #if os(iOS)
    private func photoSection(_ slot: ScanSlot, title: LocalizedStringKey) -> some View {
        let image = photos[slot]
        let name = slot.rawValue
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
                if UIImagePickerController.isSourceTypeAvailable(.camera) || LabelScanService.isStubbed {
                    Button("Take Photo", systemImage: "camera") { cameraSlot = slot }
                        .accessibilityIdentifier("barcode-camera-\(name)")
                }
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Choose from Photos…", systemImage: "photo.on.rectangle")
                }
                .simultaneousGesture(TapGesture().onEnded { pickerSlot = slot })
                .accessibilityIdentifier("barcode-library-\(name)")
            }
        }
    }
    #else
    private func photoSection(_ slot: ScanSlot, title: LocalizedStringKey) -> some View {
        PhotoSlotSection(
            title: title,
            accessibilityName: slot == .front ? String(localized: "front photo") : String(localized: "nutrition panel photo"),
            identifier: "barcode-\(slot.rawValue)",
            image: photos[slot],
            message: unreadable.contains(slot) ? String(localized: "This file isn't a photo HealthTracker can read.") : nil,
            canTakePhoto: canTakePhoto,
            choose: { source in choose(source, for: slot) },
            remove: {
                photos[slot] = nil
                unreadable.remove(slot)
                photosLoads[slot] = nil
            }
        )
    }
    #endif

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

    private func set(_ slot: ScanSlot, _ image: CGImage?) {
        photos[slot] = image
    }

    /// Photos from the file picker, a drop, a paste or the library. While
    /// waiting for a barcode, the first is read for one (and kept as the
    /// front). Otherwise they fill `slot`, or the empty slots in order.
    private func add(_ images: [CGImage], to slot: ScanSlot? = nil) async {
        guard let first = images.first else { return }
        if step == .barcode {
            noBarcodeFound = false
            barcodeUnreadable = false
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

    #if os(macOS)
    /// The barcode step's sources, shown at their full width.
    @ViewBuilder
    private var barcodeSourceButtons: some View {
        Button("Choose File…") { choose(.file, for: nil) }
            .fixedSize()
            .accessibilityIdentifier("barcode-choose")
        Button("Choose from Photos…") { choose(.photos, for: nil) }
            .fixedSize()
            .accessibilityIdentifier("barcode-choose-photos")
        if canTakePhoto {
            Button("Scan with Camera…") { choose(.camera, for: nil) }
                .fixedSize()
                .accessibilityIdentifier("barcode-scan-camera")
        }
    }

    private func choose(_ source: PhotoSource, for slot: ScanSlot?) {
        target = slot
        switch source {
        case .file: fileImporterShown = true
        case .photos: photosPickerShown = true
        case .camera: cameraShown = true
        }
    }

    /// A photo from a slot's own button replaces that slot. `nil`, from a
    /// file or Photos item that couldn't be read, keeps the slot's photo and
    /// says why.
    private func set(_ image: CGImage?, in slot: ScanSlot) {
        if let image {
            photos[slot] = image
            unreadable.remove(slot)
            photosLoads[slot] = nil
        } else {
            unreadable.insert(slot)
        }
    }

    /// A file or Photos item chosen at the barcode step: read for a barcode.
    /// Dropped if the sheet has moved on meanwhile (a slow Photos load
    /// overtaken by the camera), so it can't land in a slot.
    private func addBarcodePhoto(_ image: CGImage?) {
        guard step == .barcode else { return }
        guard let image else {
            barcodeUnreadable = true
            return
        }
        barcodeUnreadable = false
        Task { await add([image]) }
    }

    /// The camera for the barcode step (`target` is nil) or for a slot; in
    /// stub mode a stand-in that returns the sample photo.
    @ViewBuilder
    private var camera: some View {
        if let slot = target {
            if LabelScanService.isStubbed {
                StubCamera(photo: LabelScanService.samplePhotos()[slot], onFinish: finishCapture)
            } else {
                MacCamera(onFinish: finishCapture)
            }
        } else if LabelScanService.isStubbed {
            StubCamera(barcodePhoto: LabelScanService.samplePhotos().front, onBarcode: finishBarcode)
        } else {
            MacCamera(onBarcode: finishBarcode)
        }
    }

    /// Closes the camera, keeping its photo for `useCameraResult`.
    private func finishCapture(_ image: CGImage?) {
        guard cameraShown else { return }
        capturedPhoto = image
        cameraShown = false
    }

    /// Closes the camera, keeping its barcode for `useCameraResult`. Only
    /// the first result counts, so a late one can't override Cancel.
    private func finishBarcode(_ scan: ScannedBarcode?) {
        guard cameraShown else { return }
        scannedBarcode = scan
        cameraShown = false
    }

    /// Runs once the camera has finished closing.
    private func useCameraResult() {
        if let scan = scannedBarcode {
            scannedBarcode = nil
            Task { await found(scan.gtin, front: scan.photo) }
        } else if let photo = capturedPhoto, let slot = target {
            capturedPhoto = nil
            set(photo, in: slot)
        }
    }
    #endif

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

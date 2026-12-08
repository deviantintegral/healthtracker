import HealthCore
import HealthStore
import LabelScanning
import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Collects the two photos of a scan, the product front and the nutrition
/// panel, then reads the label for review (Add Food) or queues it to be
/// read in the background and reviewed from To Review (Foods).
///
/// iOS guides the user through the two shots, each from the camera or the
/// photo library. macOS shows both slots at once, each with its own Choose
/// File…, Choose from Photos… and Take Photo… buttons, and the whole sheet
/// takes drag and drop, paste and File > Import from iPhone or iPad.
struct CaptureSheet: View {
    /// What Read Label does. Each presenter chooses: there is no default.
    enum ReadLabel {
        /// Reads the label now, for review in this sheet (Add Food, which
        /// is waiting for a food).
        case now
        /// Queues the photos as a scan that waits in To Review, and closes
        /// the sheet (Foods).
        case inBackground
    }

    let reads: ReadLabel
    /// Photos to start with, for example dropped on the Foods window.
    var initialImages: [CGImage] = []
    /// Opens the file panel for the front photo straight away (File > New
    /// Food from Photos…).
    var choosesFiles = false
    /// The presenting window's undo manager, which records the review's
    /// edits. A sheet's own may not be its window's on macOS.
    var undoManager: UndoManager?
    /// Called with the food the scan ends with: the new one, or an existing
    /// one the review chose or updated instead.
    var onChoose: ((Food) -> Void)?
    /// Called with the queued scan's ID, in `inBackground` mode, just before
    /// the sheet closes.
    var onQueue: ((PersistentIdentifier) -> Void)?

    @State private var photos = ScanPhotos()
    /// The scan, when reading now: started when the sheet opens so the
    /// model is prewarmed and each photo is read as it's added (plan 56).
    /// Read Label hands it to
    /// the review. Cancel cancels it, and so does closing the sheet, which
    /// releases it.
    @State private var preparedScan: PreparedLabelScan?
    @State private var reviewing = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var cameraShown = false
    /// The camera's photo, held until the camera has finished closing.
    @State private var capturedPhoto: CGImage?
    @State private var fileImporterShown = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    #if os(iOS)
    private enum Step { case front, panel }
    @State private var step = Step.front
    #else
    /// The slot the file panel, Photos picker or camera was opened for.
    @State private var targetSlot = ScanSlot.front
    @State private var photosPickerShown = false
    /// Slots whose last file or Photos item couldn't be read.
    @State private var unreadable: Set<ScanSlot> = []
    /// The Photos item each slot is still loading. A newer choice, Remove
    /// or Swap drops it, so a slow load can't overwrite a later photo.
    @State private var photosLoads: [ScanSlot: UUID] = [:]
    @State private var canTakePhoto = LabelScanService.isStubbed
    #endif

    var body: some View {
        if reviewing {
            // The sheet prepared its scan when it appeared.
            ScanReviewSheet(photos: photos, preparedScan: preparedScan ?? LabelScanService.prepareScan(), undoManager: undoManager, onChoose: onChoose)
        } else {
            NavigationStack {
                Form {
                    if reads == .inBackground {
                        intelligenceNotice
                    }
                    if LabelScanService.isStubbed {
                        Section {
                            Button("Use Sample Photos") {
                                photos = LabelScanService.samplePhotos()
                                readLabel()
                            }
                            .accessibilityIdentifier("capture-use-sample")
                        }
                    }
                    content
                }
                .formStyle(.grouped)
                #if os(macOS)
                .importsImages { images in Task { await add(images) } }
                #endif
                .navigationTitle("Scan Label")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            preparedScan?.cancel()
                            dismiss()
                        }
                        .accessibilityIdentifier("capture-cancel")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        confirmButton
                    }
                }
            }
            // Not cancelled on disappearing: presenting the camera can make
            // the form disappear on iOS.
            .onAppear {
                if reads == .now, preparedScan == nil {
                    let scan = LabelScanService.prepareScan()
                    LabelScanService.update(scan, with: photos)
                    preparedScan = scan
                }
            }
            // Every way a slot changes (camera, Photos, files, drop, paste,
            // Retake, Replace, Remove, Swap) changes a photo's identity.
            .onChange(of: photoIdentities) {
                if let preparedScan {
                    LabelScanService.update(preparedScan, with: photos)
                }
            }
            #if os(iOS)
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                pickerItem = nil
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = ImageImport.image(from: data) {
                        await add([image])
                    }
                }
            }
            // File > New Food from Photos… on iPad with a keyboard: one file,
            // for the current step.
            .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.image]) { result in
                guard case .success(let url) = result, let image = ImageImport.image(contentsOf: url) else { return }
                Task { await add([image]) }
            }
            .task {
                if !initialImages.isEmpty {
                    await add(initialImages)
                } else if choosesFiles {
                    fileImporterShown = true
                }
            }
            // One presenter, outside the form (issue #56). Inside, on the
            // photo section, every row of it got its own camera cover bound
            // to `cameraShown`, and taking a photo removed the rows that
            // presented it while it was closing. The camera closed itself,
            // and closing it could dismiss this sheet and the one under it.
            // The photo is added only once the camera has gone, so the form
            // doesn't change under a presentation.
            .fullScreenCover(isPresented: $cameraShown, onDismiss: addCapturedPhoto) {
                camera
            }
            #else
            // One file panel, Photos picker and camera for both slots,
            // outside the form (the issue #56 rule). Each fills the slot
            // whose button opened it, `targetSlot`.
            .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.image]) { result in
                let slot = targetSlot
                guard case .success(let url) = result else { return }
                set(ImageImport.image(contentsOf: url), in: slot)
            }
            .photosPicker(isPresented: $photosPickerShown, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                pickerItem = nil
                let slot = targetSlot
                let load = UUID()
                photosLoads[slot] = load
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    guard photosLoads[slot] == load else { return }
                    photosLoads[slot] = nil
                    set(data.flatMap(ImageImport.image(from:)), in: slot)
                }
            }
            .sheet(isPresented: $cameraShown, onDismiss: addCapturedPhoto) {
                camera
            }
            // Read in the body, so the slots' buttons re-render the
            // presenters when they set them (issue #34).
            .observes(cameraShown)
            .observes(fileImporterShown)
            .observes(photosPickerShown)
            .task {
                if !LabelScanService.isStubbed {
                    canTakePhoto = MacCamera.hasCamera
                }
                if !initialImages.isEmpty {
                    await add(initialImages)
                } else if choosesFiles {
                    choose(.file, for: .front)
                }
            }
            .frame(minWidth: 460, minHeight: 520)
            #endif
        }
    }

    /// Reads the label: now, for review here, or in the background, where
    /// the scan waits in To Review (the same queue as Scan Barcode's Read
    /// Later). Background reading skips the early work `preparedScan` does.
    private func readLabel() {
        switch reads {
        case .now:
            reviewing = true
        case .inBackground:
            let scan = modelContext.edit(undoManager: undoManager) {
                PendingScan.queue(
                    deviceID: ScanDevice.id,
                    barcode: nil,
                    frontPhotoData: ScanPhotoData.jpeg(photos.front),
                    panelPhotoData: ScanPhotoData.jpeg(photos.panel),
                    in: modelContext
                )
            }
            PendingScanRunner.shared?.runWaitingScans()
            onQueue?(scan.persistentModelID)
            dismiss()
        }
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
                .accessibilityIdentifier("capture-intelligence-notice")
                #if os(iOS)
                if reason.canOpenSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                    Link("Open Settings", destination: url)
                }
                #endif
            }
        }
    }

    /// Which photo is in each slot, to notice any change.
    private var photoIdentities: [ObjectIdentifier?] {
        [photos.front.map { ObjectIdentifier($0) }, photos.panel.map { ObjectIdentifier($0) }]
    }

    /// The system camera, or in stub mode (UI tests; the Simulator and CI's
    /// Macs have no camera) a stand-in that returns a sample photo for the
    /// slot being filled.
    @ViewBuilder
    private var camera: some View {
        if LabelScanService.isStubbed {
            let sample = LabelScanService.samplePhotos()
            StubCamera(photo: sample[cameraSlot], onFinish: finishCapture)
        } else {
            #if os(iOS)
            CameraPicker(onFinish: finishCapture)
                .ignoresSafeArea()
            #else
            MacCamera(onFinish: finishCapture)
            #endif
        }
    }

    /// The slot the camera fills.
    private var cameraSlot: ScanSlot {
        #if os(iOS)
        step == .front ? .front : .panel
        #else
        targetSlot
        #endif
    }

    /// Closes the camera, keeping its photo for `addCapturedPhoto`.
    private func finishCapture(_ image: CGImage?) {
        capturedPhoto = image
        cameraShown = false
    }

    /// Runs once the camera has finished closing.
    private func addCapturedPhoto() {
        guard let capturedPhoto else { return }
        self.capturedPhoto = nil
        #if os(iOS)
        setCurrent(capturedPhoto)
        #else
        set(capturedPhoto, in: cameraSlot)
        #endif
    }

    #if os(iOS)
    private var currentImage: CGImage? {
        step == .front ? photos.front : photos.panel
    }

    @ViewBuilder
    private var content: some View {
        Section {
            Text(step == .front
                ? "Take a photo of the product's front, so the name and brand can be read. You can skip this."
                : "Now take a photo of the Nutrition Facts panel. Fill the frame with it and avoid glare.")
        } header: {
            Text(step == .front ? "Step 1 of 2: Front" : "Step 2 of 2: Nutrition Panel")
        }
        Section {
            if let currentImage {
                Image(decorative: currentImage, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 320)
                    .frame(maxWidth: .infinity)
                Button("Retake", systemImage: "arrow.counterclockwise", role: .destructive) { setCurrent(nil) }
                    .accessibilityIdentifier("capture-retake")
            } else {
                if UIImagePickerController.isSourceTypeAvailable(.camera) || LabelScanService.isStubbed {
                    Button("Take Photo", systemImage: "camera") { cameraShown = true }
                        .accessibilityIdentifier("capture-camera")
                }
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Choose from Photos…", systemImage: "photo.on.rectangle")
                }
                .accessibilityIdentifier("capture-library")
            }
        }
    }

    private var confirmButton: some View {
        Group {
            switch step {
            case .front:
                Button(photos.front == nil ? "Skip" : "Next") { step = .panel }
                    .accessibilityIdentifier("capture-next")
            case .panel:
                Button(photos.panel == nil ? "Skip" : "Read Label") { readLabel() }
                    .disabled(photos.isEmpty)
                    .accessibilityIdentifier("capture-read")
            }
        }
    }

    private func setCurrent(_ image: CGImage?) {
        if step == .front { photos.front = image } else { photos.panel = image }
    }

    /// The first image fills the current step; a second one the panel.
    private func add(_ images: [CGImage]) async {
        guard let first = images.first else { return }
        setCurrent(first)
        if step == .front, images.count > 1 {
            photos.panel = images[1]
            step = .panel
        }
    }
    #else
    @ViewBuilder
    private var content: some View {
        // One sentence on what to do; the other ways to add photos go in
        // the footer (issue #210, rule 7 in docs/ui-text.md).
        Section {
            Text("Add a photo of the product's front and one of its Nutrition Facts panel.")
                .foregroundStyle(.secondary)
        } footer: {
            Text(canTakePhoto
                ? "You can also drop or paste photos here, or use File > Import from iPhone or iPad."
                : "You can also drop or paste photos here, or use File > Import from iPhone or iPad. To take photos, connect a camera or bring your iPhone close to this Mac, then open Scan Label again.")
        }
        slot(.front, title: "Front", accessibilityName: String(localized: "front photo"))
        slot(.panel, title: "Nutrition Panel", accessibilityName: String(localized: "nutrition panel photo"))
        Section {
            // A row of its own, so the label never truncates in the sheet.
            Button("Swap Front and Panel", systemImage: "arrow.up.arrow.down") {
                photos.swap()
                unreadable = []
                photosLoads = [:]
            }
            .disabled(photos.isEmpty)
            .accessibilityIdentifier("capture-swap")
        }
    }

    private func slot(_ slot: ScanSlot, title: LocalizedStringKey, accessibilityName: String) -> some View {
        PhotoSlotSection(
            title: title,
            accessibilityName: accessibilityName,
            identifier: "capture-\(slot.rawValue)",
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

    private func choose(_ source: PhotoSource, for slot: ScanSlot) {
        targetSlot = slot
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

    private var confirmButton: some View {
        Button("Read Label") { readLabel() }
            .disabled(photos.isEmpty)
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("capture-read")
    }

    /// Dropped, pasted or imported photos, which come without a slot
    /// (`ScanSlots.placement(forAdding:)`).
    private func add(_ images: [CGImage]) async {
        switch photos.placement(forAdding: images.count) {
        case .slot(let slot):
            set(images[0], in: slot)
        case .guess:
            photos = await ImageImport.assign(Array(images.prefix(2)))
            unreadable = []
            photosLoads = [:]
        case nil:
            break
        }
    }
    #endif
}

import HealthStore
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Collects the two photos of a scan, the product front and the nutrition
/// panel, then reads the label for review.
///
/// iOS guides the user through the two shots, each from the camera or the
/// photo library. macOS shows both slots at once and takes photos from an
/// open panel, drag and drop, paste and Continuity Camera.
struct CaptureSheet: View {
    /// Photos to start with, for example dropped on the Foods window.
    var initialImages: [CGImage] = []
    /// Opens the file picker straight away (File > New Food from Photos…).
    var choosesFiles = false
    /// The presenting window's undo manager, which records the review's
    /// edits. A sheet's own may not be its window's on macOS.
    var undoManager: UndoManager?
    /// Called with the food the scan ends with: the new one, or an existing
    /// one the review chose or updated instead.
    var onChoose: ((Food) -> Void)?

    @State private var photos = ScanPhotos()
    @State private var reviewing = false
    @State private var fileImporterShown = false
    @State private var pickerItem: PhotosPickerItem?
    @Environment(\.dismiss) private var dismiss

    #if os(iOS)
    private enum Step { case front, panel }
    @State private var step = Step.front
    @State private var cameraShown = false
    /// The camera's photo, held until the camera has finished closing.
    @State private var capturedPhoto: CGImage?
    #endif

    var body: some View {
        if reviewing {
            ScanReviewSheet(photos: photos, undoManager: undoManager, onChoose: onChoose)
        } else {
            NavigationStack {
                Form {
                    if LabelScanService.isStubbed {
                        Section {
                            Button("Use Sample Photos") {
                                photos = LabelScanService.samplePhotos()
                                reviewing = true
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
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        confirmButton
                    }
                }
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                pickerItem = nil
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = ImageImport.image(from: data) {
                        await add([image])
                    }
                }
            }
            .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                let images = urls.compactMap { ImageImport.image(contentsOf: $0) }
                Task { await add(images) }
            }
            .task {
                if !initialImages.isEmpty {
                    await add(initialImages)
                } else if choosesFiles {
                    fileImporterShown = true
                }
            }
            #if os(iOS)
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
            #endif
            #if os(macOS)
            .frame(minWidth: 460, minHeight: 520)
            #endif
        }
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
                    Label("Choose from Library", systemImage: "photo.on.rectangle")
                }
                .accessibilityIdentifier("capture-library")
            }
        }
    }

    /// The system camera, or in stub mode (UI tests; the Simulator has no
    /// camera) a stand-in that returns a sample photo for the current step.
    @ViewBuilder
    private var camera: some View {
        if LabelScanService.isStubbed {
            let sample = LabelScanService.samplePhotos()
            StubCamera(photo: step == .front ? sample.front : sample.panel, onFinish: finishCapture)
        } else {
            CameraPicker(onFinish: finishCapture)
                .ignoresSafeArea()
        }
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
        setCurrent(capturedPhoto)
    }

    private var confirmButton: some View {
        Group {
            switch step {
            case .front:
                Button(photos.front == nil ? "Skip" : "Next") { step = .panel }
                    .accessibilityIdentifier("capture-next")
            case .panel:
                Button(photos.panel == nil ? "Skip" : "Read Label") { reviewing = true }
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
        Section {
            Text("Add a photo of the product's front and one of its Nutrition Facts panel. Drop or paste photos here, choose them from a folder, or take them with your iPhone using File > Import from iPhone.")
                .foregroundStyle(.secondary)
            HStack {
                Button("Choose Files…") { fileImporterShown = true }
                    .accessibilityIdentifier("capture-choose")
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Text("Choose from Photos…")
                }
            }
        }
        slot("Front", image: photos.front) { photos.front = nil }
        slot("Nutrition Panel", image: photos.panel) { photos.panel = nil }
        Section {
            // A row of its own, so the label never truncates in the sheet.
            Button("Swap Front and Panel", systemImage: "arrow.up.arrow.down") {
                photos = ScanPhotos(front: photos.panel, panel: photos.front)
            }
            .disabled(photos.isEmpty)
            .accessibilityIdentifier("capture-swap")
        }
    }

    private func slot(_ title: LocalizedStringKey, image: CGImage?, remove: @escaping () -> Void) -> some View {
        Section(title) {
            if let image {
                HStack(alignment: .top) {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 160)
                    Spacer()
                    Button("Remove", role: .destructive, action: remove)
                }
            } else {
                Text("No photo").foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            }
        }
    }

    private var confirmButton: some View {
        Button("Read Label") { reviewing = true }
            .disabled(photos.isEmpty)
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("capture-read")
    }

    /// New images fill the empty slots. Two at once are assigned by
    /// guessing which is the panel.
    private func add(_ images: [CGImage]) async {
        guard !images.isEmpty else { return }
        if photos.isEmpty || images.count > 1 {
            photos = await ImageImport.assign(Array(images.prefix(2)))
        } else if photos.panel == nil {
            photos.panel = images[0]
        } else {
            photos.front = images[0]
        }
    }
    #endif
}

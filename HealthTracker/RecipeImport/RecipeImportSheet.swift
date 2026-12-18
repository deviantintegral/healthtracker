import HealthCore
import HealthStore
import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Imports a recipe from a web page link or from photos, then hands over to
/// the recipe editor, pre-filled, for the user to review and save. Nothing
/// is saved by the import itself.
///
/// The link field has a Paste button on iOS and the Mac; on the Mac, links
/// and photos can also be dropped or pasted on the sheet. Photos come from
/// the camera (on the Mac, a connected camera or Continuity Camera), Photos
/// or files, through the same pieces as Scan Food.
struct RecipeImportSheet: View {
    /// The presenting window's undo manager, passed on to the recipe editor
    /// so ⌘Z in the window undoes its Save.
    var undoManager: UndoManager?
    @State private var link = ""
    @State private var photos: [ImportPhoto] = []
    @State private var phase = Phase.input
    @State private var task: Task<Void, Never>?
    /// What the last import tried, for Try Again.
    @State private var lastRequest: Request?
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var photosPickerShown = false
    @State private var fileImporterShown = false
    @State private var cameraShown = false
    /// The camera's photo, held until the camera has finished closing.
    @State private var capturedPhoto: CGImage?
    /// Some chosen files or Photos items couldn't be read.
    @State private var unreadablePhotos = false
    @State private var canTakePhoto = LabelScanService.isStubbed
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    private enum Phase {
        case input
        case reading
        case failed(RecipeImportError)
        case editing(RecipeImport?)
    }

    private enum Request {
        case link(String)
        case photos([CGImage])
    }

    var body: some View {
        if case .editing(let imported) = phase {
            RecipeEditor(recipe: nil, imported: imported, undoManager: undoManager)
        } else {
            NavigationStack {
                Group {
                    if case .reading = phase {
                        reading
                    } else {
                        form
                    }
                }
                .navigationTitle("Import Recipe")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        CancelButton()
                    }
                }
            }
            .guardsUnsavedChanges(isDirty, title: String(localized: "Discard this import?")) {
                task?.cancel()
                dismiss()
            }
            #if os(iOS)
            .fullScreenCover(isPresented: $cameraShown, onDismiss: addCapturedPhoto) { camera }
            #else
            .sheet(isPresented: $cameraShown, onDismiss: addCapturedPhoto) { camera }
            .onDrop(of: Self.dropTypes, isTargeted: nil) { providers in
                Task { await receive(providers) }
                return true
            }
            .onPasteCommand(of: Self.dropTypes) { providers in
                Task { await receive(providers) }
            }
            .importsItemProviders([.image]) { providers in
                Task { add(await ImageImport.images(from: providers)) }
                return true
            }
            .frame(minWidth: 460, minHeight: 520)
            #endif
            // One presenter each, outside the form (the issue #56 rule).
            .photosPicker(isPresented: $photosPickerShown, selection: $pickerItems, matching: .images)
            .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                let images = urls.compactMap(ImageImport.image(contentsOf:))
                unreadablePhotos = images.count < urls.count
                add(images)
            }
            .onChange(of: pickerItems) { _, items in
                guard !items.isEmpty else { return }
                pickerItems = []
                Task {
                    var images: [CGImage] = []
                    for item in items {
                        if let data = try? await item.loadTransferable(type: Data.self), let image = ImageImport.image(from: data) {
                            images.append(image)
                        }
                    }
                    unreadablePhotos = images.count < items.count
                    add(images)
                }
            }
            .task {
                #if os(macOS)
                if !LabelScanService.isStubbed {
                    canTakePhoto = MacCamera.hasCamera
                }
                #else
                canTakePhoto = LabelScanService.isStubbed || UIImagePickerController.isSourceTypeAvailable(.camera)
                #endif
            }
            // The form's buttons set these; reading them in the body makes
            // the presenters re-render on macOS (issue #34).
            .observes(cameraShown)
            .observes(fileImporterShown)
            .observes(photosPickerShown)
        }
    }

    /// Whether Cancel would lose anything: a link, text or photos entered,
    /// or a reading under way. Once the editor takes over, its rule applies.
    private var isDirty: Bool {
        if case .reading = phase { return true }
        return !link.trimmed.isEmpty || !photos.isEmpty
    }

    // MARK: Input

    private var form: some View {
        Form {
            if case .failed(let error) = phase {
                failure(error)
            }
            linkSection
            photosSection
        }
        .formStyle(.grouped)
        // The form UI tests scroll, which on iPad isn't the first list on screen.
        .accessibilityIdentifier("recipe-import-form")
    }

    private var linkStatus: RecipeLink.Parsed { RecipeLink.parse(link) }

    private var linkSection: some View {
        Section {
            TextField("Link", text: $link, prompt: Text(verbatim: "https://example.com/recipe"))
                .autocorrectionDisabled()
                #if os(iOS)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .textContentType(.URL)
                #endif
                .onSubmit(importLink)
                .accessibilityIdentifier("recipe-import-link")
            HStack {
                PasteButton(payloadType: String.self) { strings in
                    guard let text = strings.first else { return }
                    Task { @MainActor in link = text.trimmed }
                }
                .labelStyle(.titleAndIcon)
                Spacer()
                Button("Import", action: importLink)
                    .disabled(!isValidLink)
                    .accessibilityIdentifier("recipe-import-link-go")
            }
        } header: {
            Text("From a Web Page")
        } footer: {
            if linkStatus == .invalid {
                Text("Enter a web link, such as https://example.com/recipe.")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("recipe-import-link-invalid")
            } else {
                Text("HealthTracker downloads only this page, and reads its recipe on this device.")
            }
        }
    }

    private var isValidLink: Bool {
        if case .valid = linkStatus { return true }
        return false
    }

    private var photosSection: some View {
        Section {
            if photos.isEmpty {
                Text("No photos").foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            } else {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                            VStack {
                                Image(decorative: photo.image, scale: 1)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(height: 140)
                                    .accessibilityElement()
                                    .accessibilityLabel(Text("Photo \(index + 1)"))
                                    .accessibilityIdentifier("recipe-import-photo-\(index + 1)")
                                Button("Remove", role: .destructive) { photos.removeAll { $0.id == photo.id } }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel(Text("Remove photo \(index + 1)"))
                                    .accessibilityIdentifier("recipe-import-remove-photo-\(index + 1)")
                            }
                        }
                    }
                }
            }
            if unreadablePhotos {
                Label("Some files aren't photos HealthTracker can read.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
            if LabelScanService.isStubbed {
                Button("Use Sample Photos") { add(RecipeImportSamples.samplePhotos()) }
                    .accessibilityIdentifier("recipe-import-use-sample")
            }
            if canTakePhoto {
                Button("Take Photo…", systemImage: "camera") { cameraShown = true }
                    .accessibilityIdentifier("recipe-import-take-photo")
            }
            Button("Choose from Photos…", systemImage: "photo.on.rectangle") { photosPickerShown = true }
                .accessibilityIdentifier("recipe-import-choose-photos")
            Button("Choose Files…", systemImage: "folder") { fileImporterShown = true }
                .accessibilityIdentifier("recipe-import-choose-files")
            Button("Read Photos", systemImage: "text.viewfinder") { run(.photos(photos.map(\.image))) }
                .disabled(photos.isEmpty)
                .accessibilityIdentifier("recipe-import-read-photos")
        } header: {
            Text("From Photos")
        } footer: {
            #if os(macOS)
            Text("Add the pages with the ingredients and the method, in order. You can also drop or paste photos or a link here, or use File > Import from iPhone or iPad. Photos are read on this Mac and aren't kept.")
            #else
            Text("Add the pages with the ingredients and the method, in order. Photos are read on this device and aren't kept.")
            #endif
        }
    }

    private func failure(_ error: RecipeImportError) -> some View {
        Section {
            Label {
                Text(error.message)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            .accessibilityIdentifier("recipe-import-error")
            if let lastRequest, error != .noRecipeOnPage, error != .noRecipeInPhotos {
                Button("Try Again", systemImage: "arrow.clockwise") { run(lastRequest) }
                    .accessibilityIdentifier("recipe-import-try-again")
            }
            Button("Start an Empty Recipe", systemImage: "frying.pan") { phase = .editing(nil) }
                .accessibilityIdentifier("recipe-import-empty-recipe")
        }
    }

    private var reading: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("Reading recipe…")
                .font(.headline)
            Text("This happens on this device and can take a moment.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Cancel", role: .cancel) {
                task?.cancel()
                task = nil
                phase = .input
            }
            .accessibilityIdentifier("recipe-import-cancel-reading")
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("recipe-import-reading")
    }

    // MARK: Camera

    /// The system camera, or in stub mode a stand-in that returns a sample
    /// recipe page.
    @ViewBuilder
    private var camera: some View {
        if LabelScanService.isStubbed {
            let samples = RecipeImportSamples.samplePhotos()
            StubCamera(photo: samples.isEmpty ? nil : samples[photos.count % samples.count], onFinish: finishCapture)
        } else {
            #if os(iOS)
            CameraPicker(onFinish: finishCapture)
                .ignoresSafeArea()
            #else
            MacCamera(onFinish: finishCapture)
            #endif
        }
    }

    private func finishCapture(_ image: CGImage?) {
        capturedPhoto = image
        cameraShown = false
    }

    /// Runs once the camera has finished closing, so the form doesn't change
    /// under a presentation.
    private func addCapturedPhoto() {
        guard let capturedPhoto else { return }
        self.capturedPhoto = nil
        add([capturedPhoto])
    }

    // MARK: Actions

    private func add(_ images: [CGImage]) {
        photos += images.map(ImportPhoto.init)
    }

    private func importLink() {
        guard isValidLink else { return }
        run(.link(link))
    }

    private func run(_ request: Request) {
        lastRequest = request
        task?.cancel()
        phase = .reading
        task = Task {
            do throws(RecipeImportError) {
                let draft: RecipeImport.Draft
                switch request {
                case .link(let link): draft = try await RecipeImportService.importLink(link)
                case .photos(let images): draft = try await RecipeImportService.importPhotos(images)
                }
                guard !Task.isCancelled else { return }
                let imported = await RecipeImportService.makeImport(draft, in: modelContext)
                guard !Task.isCancelled else { return }
                phase = .editing(imported)
            } catch {
                guard !Task.isCancelled else { return }
                phase = .failed(error)
            }
        }
    }

    #if os(macOS)
    static let dropTypes: [UTType] = [.image, .fileURL, .url, .plainText]

    /// Dropped or pasted items: photos are added, and a web link fills the
    /// link field.
    private func receive(_ providers: [NSItemProvider]) async {
        let images = await ImageImport.images(from: providers)
        if !images.isEmpty {
            add(images)
            return
        }
        for provider in providers {
            if let text = await Self.text(from: provider), case .valid = RecipeLink.parse(text) {
                link = text.trimmed
                return
            }
        }
    }

    private static func text(from provider: NSItemProvider) async -> String? {
        for type in [UTType.url, .plainText] where provider.hasItemConformingToTypeIdentifier(type.identifier) {
            let data: Data? = await withCheckedContinuation { continuation in
                _ = provider.loadDataRepresentation(for: type) { data, _ in continuation.resume(returning: data) }
            }
            guard let data else { continue }
            if type == .url, let url = URL(dataRepresentation: data, relativeTo: nil) { return url.absoluteString }
            if let text = String(data: data, encoding: .utf8) { return text }
        }
        return nil
    }
    #endif
}

/// A photo added to an import, in memory only.
private struct ImportPhoto: Identifiable {
    let id = UUID()
    let image: CGImage
}

import HealthCore
import HealthStore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Imports a restaurant's menu from a link or a PDF, then shows what was
/// found to check. Nothing is saved until the user chooses to in the preview.
///
/// The Paste button takes a link or a PDF. On the Mac ⌘V presses it, and links
/// and PDFs can also be dropped on the sheet.
struct RestaurantImportSheet: View {
    /// The menu being updated (Import Newer Menu…); nil for a new import.
    private let restaurant: RestaurantMenu?
    /// The presenting window's undo manager, so ⌘Z there undoes the save.
    private let undoManager: UndoManager?
    /// Called after a save, just before the sheet closes, with the saved menu
    /// and, on iOS, the Undo to offer. The presenter shows it with
    /// `.undoBanner` on the same undo manager.
    private let onImport: (RestaurantMenu, UndoOffer?) -> Void

    @State private var link = ""
    @State private var phase: Phase
    @State private var task: Task<Void, Never>?
    /// A request the sheet was opened with, until it's read.
    @State private var pending: RestaurantImportRequest?
    /// What the last import tried, for Try Again.
    @State private var lastRequest: RestaurantImportRequest?
    @State private var fileImporterShown = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private enum Phase {
        case input
        case reading
        case failed(RestaurantImportError)
        case preview(RestaurantImport)
    }

    /// - Parameter request: a link or PDF to read at once.
    init(
        reading request: RestaurantImportRequest? = nil,
        into restaurant: RestaurantMenu? = nil,
        undoManager: UndoManager?,
        onImport: @escaping (RestaurantMenu, UndoOffer?) -> Void
    ) {
        self.restaurant = restaurant
        self.undoManager = undoManager
        self.onImport = onImport
        _pending = State(initialValue: request)
        _phase = State(initialValue: request == nil ? .input : .reading)
        if case .link(let text)? = request {
            _link = State(initialValue: text)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .input, .failed: form
                case .reading: reading
                case .preview(let imported):
                    RestaurantImportSheetPreview(
                        imported: imported, restaurant: restaurant, undoManager: undoManager
                    ) { menu, offer in
                        onImport(menu, offer)
                        dismiss()
                    }
                }
            }
            // Short, and not inline: beside Save Restaurant, or longer than
            // this as a large title, an iPhone cuts it off.
            .navigationTitle("Restaurant Menu")
            #if os(iOS)
            .navigationBarTitleDisplayMode(usesInlineTitle ? .inline : .automatic)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelButton(identifier: "restaurant-import-cancel")
                }
            }
        }
        .guardsUnsavedChanges(isDirty, title: String(localized: "Discard this import?")) {
            task?.cancel()
            dismiss()
        }
        #if os(macOS)
        .onDrop(of: RestaurantImportSheetItems.types, isTargeted: nil) { providers in
            guard acceptsItems else { return false }
            receive(providers)
            return true
        }
        .frame(minWidth: 520, minHeight: 560)
        #endif
        // Outside the form (the issue #56 rule).
        .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.pdf]) { result in
            guard case .success(let url) = result else { return }
            run(.file(url))
        }
        .onAppear {
            guard let request = pending else { return }
            pending = nil
            run(request)
        }
        // A button in the form sets this; reading it in the body makes the
        // presenter re-render on macOS (issue #34).
        .observes(fileImporterShown)
    }

    #if os(iOS)
    /// The large title is cut at accessibility text sizes. The inline one
    /// reads whole beside Cancel, but not with the preview's Save button too.
    private var usesInlineTitle: Bool {
        if case .preview = phase { return false }
        return dynamicTypeSize.isAccessibilitySize
    }
    #endif

    /// Whether Cancel would lose anything: a link or file entered, a read
    /// under way, or a menu that isn't saved.
    private var isDirty: Bool {
        switch phase {
        case .reading, .preview: true
        case .input, .failed: !link.trimmed.isEmpty || chosenFileName != nil
        }
    }

    /// The file whose read failed.
    private var chosenFileName: String? {
        guard case .failed = phase else { return nil }
        return switch lastRequest {
        case .file(let url): url.lastPathComponent
        case .pdf(_, let name): name ?? String(localized: "PDF")
        case .link, nil: nil
        }
    }

    // MARK: Input

    private var form: some View {
        Form {
            if case .failed(let error) = phase {
                failure(error)
            }
            linkSection
            fileSection
        }
        .formStyle(.grouped)
        // The form UI tests scroll, which on iPad isn't the first list on screen.
        .accessibilityIdentifier("restaurant-import-form")
    }

    private var linkStatus: RecipeLink.Parsed { RecipeLink.parse(link) }

    private var isValidLink: Bool {
        if case .valid = linkStatus { return true }
        return false
    }

    private var linkSection: some View {
        Section {
            TextField("Link", text: $link, prompt: Text(verbatim: "https://example.com/nutrition"))
                .autocorrectionDisabled()
                #if os(iOS)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .textContentType(.URL)
                #endif
                .onSubmit(importLink)
                .accessibilityIdentifier("restaurant-import-link")
            // A row each at the largest text sizes: side by side, "Import"
            // broke in two.
            if dynamicTypeSize.isAccessibilitySize {
                pasteButton
                importButton
            } else {
                HStack {
                    pasteButton
                    Spacer()
                    importButton
                }
            }
        } header: {
            Text("From a Link")
        } footer: {
            if linkStatus == .invalid {
                // `Text` with a literal would make the example a live link.
                Text(verbatim: String(localized: "Enter a web link, such as https://example.com/nutrition."))
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("restaurant-import-link-invalid")
            }
        }
    }

    private var pasteButton: some View {
        PasteButton(supportedContentTypes: RestaurantImportSheetItems.types) { providers in
            receive(providers)
        }
        .labelStyle(.titleAndIcon)
        #if os(macOS)
        // The link field has the focus, and would paste a copied PDF as its
        // path.
        .keyboardShortcut("v", modifiers: .command)
        #endif
        .accessibilityIdentifier("restaurant-import-paste")
    }

    private var importButton: some View {
        Button("Import", action: importLink)
            .disabled(!isValidLink)
            .accessibilityIdentifier("restaurant-import-link-go")
    }

    private var fileSection: some View {
        Section {
            if let chosenFileName {
                Text(chosenFileName)
                    .accessibilityIdentifier("restaurant-import-file-name")
            }
            Button("Choose PDF…", systemImage: "folder") { fileImporterShown = true }
                .stacksIconAtAccessibilitySizes()
                .accessibilityIdentifier("restaurant-import-choose-pdf")
        } header: {
            Text("From a File")
        } footer: {
            #if os(macOS)
            Text("Paste a link to a restaurant’s nutrition page or PDF, or choose a PDF. You can also drop or paste a link or a PDF here. It’s read on this Mac.")
            #else
            Text("Paste a link to a restaurant’s nutrition page or PDF, or choose a PDF. It’s read on this device.")
            #endif
        }
    }

    private func failure(_ error: RestaurantImportError) -> some View {
        Section {
            Label {
                Text(error.message)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            .stacksIconAtAccessibilitySizes()
            .accessibilityIdentifier("restaurant-import-error")
            if let lastRequest, canTryAgain(lastRequest, after: error) {
                Button("Try Again", systemImage: "arrow.clockwise") { run(lastRequest) }
                    .accessibilityIdentifier("restaurant-import-try-again")
            }
        }
    }

    /// A page can load differently the next time. A file that was read gives
    /// the same answer again.
    private func canTryAgain(_ request: RestaurantImportRequest, after error: RestaurantImportError) -> Bool {
        if case .link = request { return error != .page(.invalidLink) }
        return error == .unreadableFile
    }

    private var reading: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("Reading the menu…")
                .font(.headline)
                .accessibilityIdentifier("restaurant-import-reading")
            Text("This happens on this device and can take a moment.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Cancel", role: .cancel) {
                task?.cancel()
                task = nil
                phase = .input
            }
            .accessibilityIdentifier("restaurant-import-cancel-reading")
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Actions

    private func importLink() {
        guard isValidLink else { return }
        run(.link(link))
    }

    private func run(_ request: RestaurantImportRequest) {
        lastRequest = request
        task?.cancel()
        phase = .reading
        task = Task {
            do throws(RestaurantImportError) {
                let imported = try await RestaurantImportService().read(request)
                guard !Task.isCancelled else { return }
                phase = .preview(imported)
            } catch {
                // A cancelled read fails too; Cancel has already moved on.
                guard !Task.isCancelled else { return }
                phase = .failed(error)
            }
        }
    }

    /// Only while there's no read or menu that a new item would throw away.
    private var acceptsItems: Bool {
        switch phase {
        case .input, .failed: true
        case .reading, .preview: false
        }
    }

    /// Reads a dropped or pasted PDF at once; a link fills the link field.
    private func receive(_ providers: [NSItemProvider]) {
        Task {
            guard let request = await RestaurantImportSheetItems.request(from: providers), acceptsItems else { return }
            if case .link(let text) = request {
                link = text
            } else {
                run(request)
            }
        }
    }
}

/// Holds the draft while the user corrects it.
private struct RestaurantImportSheetPreview: View {
    let source: RestaurantMenuSource
    let suggestionsUnavailable: Bool
    let restaurant: RestaurantMenu?
    let undoManager: UndoManager?
    let onSave: (RestaurantMenu, UndoOffer?) -> Void
    @State private var draft: MenuDraft

    init(
        imported: RestaurantImport, restaurant: RestaurantMenu?, undoManager: UndoManager?,
        onSave: @escaping (RestaurantMenu, UndoOffer?) -> Void
    ) {
        source = imported.source
        suggestionsUnavailable = imported.suggestionsUnavailable
        self.restaurant = restaurant
        self.undoManager = undoManager
        self.onSave = onSave
        _draft = State(initialValue: imported.draft)
    }

    var body: some View {
        RestaurantImportPreview(
            draft: $draft, source: source, restaurant: restaurant,
            suggestionsUnavailable: suggestionsUnavailable, undoManager: undoManager, onSave: onSave
        )
    }
}

#if DEBUG
#Preview("Link or file") {
    RestaurantImportSheet(undoManager: nil) { _, _ in }
        .modelContainer(AppStore.makeContainer(.inMemory))
}

#Preview("File that can’t be opened") {
    RestaurantImportSheet(reading: .file(URL(filePath: "/nowhere/menu.pdf")), undoManager: nil) { _, _ in }
        .modelContainer(AppStore.makeContainer(.inMemory))
}
#endif

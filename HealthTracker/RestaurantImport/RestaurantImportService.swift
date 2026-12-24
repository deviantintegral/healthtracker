import Foundation
import HealthCore
import HealthStore
import LabelScanning

/// What a menu import reads.
enum RestaurantImportRequest: Hashable, Sendable {
    /// A web page, or a PDF on the web.
    case link(String)
    /// A PDF file the user chose, dropped, pasted or opened.
    case file(URL)
    /// A PDF that came as data, such as one dropped from another app.
    case pdf(Data, fileName: String?)
}

/// What an import hands the preview. Nothing here is saved.
struct RestaurantImport: Sendable {
    var draft: MenuDraft
    var source: RestaurantMenuSource
    /// Apple Intelligence couldn't be asked about the columns no rule named.
    var suggestionsUnavailable: Bool
}

/// Why a menu couldn't be read, in words for the import sheet.
enum RestaurantImportError: LocalizedError, Hashable, Sendable {
    case page(MenuPageError)
    case pdf(MenuPDFError)
    case menu(MenuReadError)
    /// The file is gone, or the app may not open it.
    case unreadableFile

    var errorDescription: String? { message }

    /// The sentence the import sheet shows, with a next step.
    var message: String {
        switch self {
        case .page(let error): error.message
        case .pdf(let error): error.message
        case .menu(.noNutritionFound): String(localized: "No nutrition table was found. Try the restaurant’s nutrition page or PDF, or use Scan Food with a screenshot of one food.")
        case .menu(.noEnergyColumn): String(localized: "The table has no calories column, so it can’t be imported. Try another page or PDF from the restaurant.")
        case .unreadableFile: String(localized: "The file couldn’t be opened. Try again, or choose another copy.")
        }
    }
}

/// Runs a menu import: gets the page or PDF, reads its foods, then asks the
/// model what the columns no rule named hold. The result only ever fills the
/// preview.
@MainActor
struct RestaurantImportService {
    var loadPage: @MainActor (String) async throws(MenuPageError) -> MenuDocument = MenuPageLoader.load
    var suggester = MenuHeaderSuggester(models: LabelScanService.scanModels())

    func read(_ request: RestaurantImportRequest) async throws(RestaurantImportError) -> RestaurantImport {
        switch request {
        case .link(let link): try await read(link: link)
        case .file(let url): try await read(file: url)
        case .pdf(let data, let fileName): try await read(pdf: data, fileName: fileName)
        }
    }

    func read(link: String) async throws(RestaurantImportError) -> RestaurantImport {
        let document: MenuDocument
        do throws(MenuPageError) {
            document = try await loadPage(link)
        } catch {
            throw .page(error)
        }
        return try await makeImport(from: document, source: .link(RecipeLink.normalized(link) ?? link))
    }

    /// Reads a file the user gave the app, inside its security scope.
    func read(file url: URL) async throws(RestaurantImportError) -> RestaurantImport {
        try await read(pdf: Self.contents(of: url), fileName: url.lastPathComponent)
    }

    func read(pdf data: Data, fileName: String?) async throws(RestaurantImportError) -> RestaurantImport {
        let document: MenuDocument
        do throws(MenuPDFError) {
            document = try await MenuPDFExtractor.extract(from: data, fileName: fileName)
        } catch {
            throw .pdf(error)
        }
        return try await makeImport(from: document, source: .file(name: fileName ?? String(localized: "PDF")))
    }

    private func makeImport(
        from document: MenuDocument, source: RestaurantMenuSource
    ) async throws(RestaurantImportError) -> RestaurantImport {
        // As the page loader does for a cancelled load. No one sees it.
        if Task.isCancelled { throw .page(.other) }
        var draft = try await Self.draft(from: document)
        if Task.isCancelled { throw .page(.other) }

        let questions = draft.unrecognisedHeaders.map { MenuHeaderQuestion(header: $0.headerText, samples: $0.samples) }
        switch await suggester.suggest(for: questions) {
        case .suggestions(let suggestions):
            for (header, nutrient) in suggestions {
                draft.applySuggestion(nutrient, forHeader: header)
            }
            return RestaurantImport(draft: draft, source: source, suggestionsUnavailable: false)
        case .unavailable:
            return RestaurantImport(draft: draft, source: source, suggestionsUnavailable: true)
        }
    }

    // MARK: Away from the main actor

    /// A long menu takes a moment to read.
    @concurrent
    private static func draft(from document: MenuDocument) async throws(RestaurantImportError) -> MenuDraft {
        do throws(MenuReadError) {
            return try MenuImportReader.read(document)
        } catch {
            throw .menu(error)
        }
    }

    /// The file's data, read once. A file over the extractor's limit is
    /// refused before it's read into memory.
    @concurrent
    private static func contents(of url: URL) async throws(RestaurantImportError) -> Data {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > MenuPDFExtractor.maximumBytes {
            throw .pdf(.tooLarge)
        }
        do {
            return try Data(contentsOf: url)
        } catch {
            throw .unreadableFile
        }
    }
}

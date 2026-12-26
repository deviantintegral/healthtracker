import Foundation
import HealthCore

/// Why a link couldn't be read, in words for the import sheet.
enum MenuPageError: LocalizedError, Hashable, Sendable {
    case invalidLink
    case offline
    case timedOut
    case notFound
    case refused(status: Int)
    /// Neither a web page nor a PDF, such as a picture.
    case notAWebPage
    case tooLarge
    /// The link serves a PDF that can't be read.
    case pdf(MenuPDFError)
    /// Anything else, a cancelled load included. The system's own error text
    /// is never shown (rule 6 in docs/ui-text.md).
    case other

    var errorDescription: String? { message }

    /// The sentence the import sheet shows, with a next step.
    var message: String {
        switch self {
        case .invalidLink: String(localized: "That isn’t a web link. Enter a link that starts with https://, such as https://example.com/nutrition.")
        case .offline: String(localized: "You’re offline. Connect to the internet and try again.")
        case .timedOut: String(localized: "The page took too long to load. Try again, or choose the restaurant’s nutrition PDF instead.")
        case .notFound: String(localized: "The page wasn’t found. Check the link and try again.")
        case .refused(let status): String(localized: "The website didn’t send the page (error \(status)). Try again later, or choose the restaurant’s nutrition PDF instead.")
        case .notAWebPage: String(localized: "That link isn’t a web page or a PDF. Try the link to the restaurant’s nutrition page.")
        case .tooLarge: String(localized: "The page is too large to read. Try another link, or choose the restaurant’s nutrition PDF instead.")
        case .pdf(let error): error.message
        case .other: String(localized: "The page couldn’t be loaded. Check the link and try again, or choose the restaurant’s nutrition PDF instead.")
        }
    }

    /// Nil for a status that comes with the page.
    init?(status: Int) {
        switch status {
        case 200..<300: return nil
        case 404, 410: self = .notFound
        default: self = .refused(status: status)
        }
    }

    init(_ error: URLError) {
        self = switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed: .offline
        case .timedOut: .timedOut
        case .cannotFindHost, .dnsLookupFailed, .fileDoesNotExist: .notFound
        default: .other
        }
    }
}

/// Loads the link the user chose and returns the text it shows, with its
/// positions, for `MenuImportReader`. The page is rendered off screen, because
/// many menus are built by JavaScript. A link to a PDF is downloaded and read
/// as one.
///
/// No server, account or key is involved, and nothing identifying the user is
/// sent: no cookies or cache are kept. Links are upgraded to https, and
/// anything else is refused.
///
/// In stub mode (`-stub-label-scanner`, for UI tests) it renders a sample page
/// instead of using the network.
@MainActor
enum MenuPageLoader {
    /// How long the server may take to answer a PDF's download.
    private nonisolated static let downloadTimeout: TimeInterval = 20

    static func load(_ text: String) async throws(MenuPageError) -> MenuDocument {
        guard case .valid(let link) = RecipeLink.parse(text), let url = URL(string: link), url.scheme == "https" else {
            throw .invalidLink
        }
        if LabelScanService.isStubbed { return try await sample(for: link) }
        return try await document(showing: .link(url))
    }

    /// Reads what the page shows and, only when that holds no nutrition, opens
    /// its hidden sections that mention some and reads again.
    static func document(
        showing source: MenuPageRenderer.Source, timing: MenuPageRenderer.Timing = .init()
    ) async throws(MenuPageError) -> MenuDocument {
        let renderer = MenuPageRenderer(timing: timing)
        if case .pdf(let url) = try await renderer.load(source) { return try await pdf(at: url) }

        let shown = try await renderer.visibleText()
        guard await holdsNoNutrition(shown), await renderer.revealNutrition() else { return shown }
        return try await renderer.visibleText()
    }

    /// Away from the main actor: a long menu takes a moment to read.
    @concurrent
    private static func holdsNoNutrition(_ document: MenuDocument) async -> Bool {
        do {
            _ = try MenuImportReader.read(document)
            return false
        } catch {
            return error == .noNutritionFound
        }
    }

    // MARK: - PDFs

    /// Downloads and reads the PDF at `url`, with a session that keeps no
    /// cookies or cache.
    @concurrent
    static func pdf(
        at url: URL, configuration: URLSessionConfiguration = .ephemeral
    ) async throws(MenuPageError) -> MenuDocument {
        configuration.timeoutIntervalForRequest = downloadTimeout
        configuration.timeoutIntervalForResource = downloadTimeout * 3
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await download(url, in: session)
        } catch let error as MenuPageError {
            throw error
        } catch let error as URLError {
            throw MenuPageError(error)
        } catch {
            throw .other
        }
        do {
            var document = try await MenuPDFExtractor.extract(from: data, fileName: response.suggestedFilename)
            document.hints.host = url.host()
            return document
        } catch {
            throw .pdf(error)
        }
    }

    private nonisolated static func download(_ url: URL, in session: URLSession) async throws -> (Data, URLResponse) {
        let (bytes, response) = try await session.bytes(from: url)
        if let status = (response as? HTTPURLResponse)?.statusCode, let error = MenuPageError(status: status) { throw error }
        if response.expectedContentLength > MenuPDFExtractor.maximumBytes { throw MenuPageError.pdf(.tooLarge) }
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count > MenuPDFExtractor.maximumBytes { throw MenuPageError.pdf(.tooLarge) }
        }
        return (data, response)
    }

    // MARK: - Stub mode

    /// The sample a link stands for, through the same WebKit route or PDF
    /// extractor as a real one.
    static func sample(
        for link: String, timing: MenuPageRenderer.Timing = .init()
    ) async throws(MenuPageError) -> MenuDocument {
        let html: String
        if link.contains("no-menu") {
            html = RestaurantImportSamples.pageWithoutMenuHTML
        } else if link.contains("single") {
            html = RestaurantImportSamples.singleFoodHTML
        } else if link.contains("specials") {
            html = RestaurantImportSamples.specialsHTML
        } else if URL(string: link)?.pathExtension.lowercased() == "pdf" {
            do {
                return try await MenuPDFExtractor.extract(from: RestaurantImportSamples.menuPDF(), fileName: "sample-menu.pdf")
            } catch {
                throw .pdf(error)
            }
        } else {
            html = RestaurantImportSamples.menuHTML
        }
        guard let address = URL(string: link) else { throw .invalidLink }
        return try await document(showing: .html(html, address: address), timing: timing)
    }
}

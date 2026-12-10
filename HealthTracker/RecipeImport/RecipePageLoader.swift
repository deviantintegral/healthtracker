import Foundation
import HealthCore

/// A downloaded web page.
struct RecipePage: Sendable {
    /// The link the user imported, normalised (`RecipeLink`), not where a
    /// redirect led. Stored with the recipe.
    var link: String
    var html: String
}

/// Why a page couldn't be downloaded, in words for the import sheet.
enum RecipePageError: LocalizedError, Equatable {
    case invalidLink
    case offline
    case timedOut
    case notFound
    case refused(status: Int)
    case notAWebPage
    case tooLarge
    /// Anything else. The system's own error text is never shown (rule 6
    /// in docs/ui-text.md).
    case other

    var errorDescription: String? { message }

    /// The sentence the import sheet shows, with a next step.
    var message: String {
        switch self {
        case .invalidLink: String(localized: "That isn't a web link. Enter a link that starts with https://, such as https://example.com/recipe.")
        case .offline: String(localized: "You're offline. Connect to the internet and try again.")
        case .timedOut: String(localized: "The page took too long to load. Try again, or try another link.")
        case .notFound: String(localized: "The page wasn't found. Check the link and try again.")
        case .refused(let status): String(localized: "The website didn't send the page (error \(status)). Try again later, or add photos of the recipe instead.")
        case .notAWebPage: String(localized: "That link isn't a web page. Try the link to the recipe's page.")
        case .tooLarge: String(localized: "The page is too large to read. Try another link, or add photos of the recipe instead.")
        case .other: String(localized: "The page couldn't be downloaded. Check the link and try again, or add photos of the recipe instead.")
        }
    }
}

/// Downloads the web page the user chose: one plain GET request, made only
/// when they import a link. No server, account or key is involved, and
/// nothing identifying the user is sent: the session is ephemeral (no
/// cookies or cache kept). Links are upgraded to https, and anything else
/// is refused.
///
/// In stub mode (`-stub-label-scanner`, for UI tests) it returns a bundled
/// sample page instead of using the network.
enum RecipePageLoader {
    /// The largest page read, in bytes. Recipe pages are rarely over 2 MB of
    /// HTML.
    static let maxBytes = 5_000_000
    static let timeout: TimeInterval = 20

    static func load(_ text: String) async throws(RecipePageError) -> RecipePage {
        guard case .valid(let link) = RecipeLink.parse(text), let url = URL(string: link), url.scheme == "https" else {
            throw .invalidLink
        }
        if LabelScanService.isStubbed {
            let html = link.contains("no-recipe") ? RecipeImportSamples.pageWithoutRecipeHTML : RecipeImportSamples.pageHTML
            return RecipePage(link: link, html: html)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout * 2
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url)
        request.setValue("text/html,application/xhtml+xml;q=0.9,*/*;q=0.5", forHTTPHeaderField: "Accept")

        do {
            let (bytes, response) = try await session.bytes(for: request)
            guard let http = response as? HTTPURLResponse else { throw RecipePageError.notAWebPage }
            switch http.statusCode {
            case 200..<300: break
            case 404, 410: throw RecipePageError.notFound
            default: throw RecipePageError.refused(status: http.statusCode)
            }
            if let type = http.mimeType?.lowercased(), !type.contains("html"), !type.contains("xml"), type != "text/plain" {
                throw RecipePageError.notAWebPage
            }
            if http.expectedContentLength > maxBytes { throw RecipePageError.tooLarge }
            var data = Data()
            for try await byte in bytes {
                data.append(byte)
                if data.count > maxBytes { throw RecipePageError.tooLarge }
            }
            return RecipePage(link: link, html: decode(data, encodingName: http.textEncodingName))
        } catch let error as RecipePageError {
            throw error
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed: throw .offline
            case .timedOut: throw .timedOut
            case .cannotFindHost, .dnsLookupFailed, .fileDoesNotExist: throw .notFound
            case .badURL, .unsupportedURL: throw .invalidLink
            default: throw .other
            }
        } catch {
            throw .other
        }
    }

    /// The page as text, in the encoding its header or `<meta charset>`
    /// declares, else UTF-8 (with replacement characters for invalid bytes).
    private static func decode(_ data: Data, encodingName: String?) -> String {
        if let encodingName = encodingName ?? metaCharset(in: data) {
            let encoding = CFStringConvertEncodingToNSStringEncoding(CFStringConvertIANACharSetNameToEncoding(encodingName as CFString))
            if encoding != UInt(kCFStringEncodingInvalidId), let text = String(data: data, encoding: String.Encoding(rawValue: encoding)) {
                return text
            }
        }
        return String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
    }

    /// The charset a page declares in its first few kilobytes, as
    /// `<meta charset="…">` or `<meta http-equiv … content="…; charset=…">`.
    private static func metaCharset(in data: Data) -> String? {
        let head = String(decoding: data.prefix(4096), as: UTF8.self)
        guard let match = head.firstMatch(of: /(?i)<meta\b[^>]*charset\s*=\s*["']?([A-Za-z0-9._:-]+)/) else { return nil }
        return String(match.1)
    }
}

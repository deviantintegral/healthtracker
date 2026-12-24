import Foundation
import HealthCore
import WebKit

/// Renders one web page off screen in WebKit, so a menu its JavaScript builds
/// is there, and returns the page's text with its positions.
///
/// Nothing is kept: the page has its own store of cookies and cache, which
/// goes with it. It never opens a window or starts a download.
@MainActor
final class MenuPageRenderer {
    enum Source {
        case link(URL)
        /// A page held in the app, shown as if it came from `address`.
        case html(String, address: URL)
    }

    enum Loaded {
        case page
        /// The link serves a PDF, at this address. WebKit didn't load it.
        case pdf(URL)
    }

    /// What `MenuPageScripts.visibleText` returns.
    private struct PageText: Decodable {
        struct Run: Decodable {
            var text: String
            var x, y, width, height: Double
        }

        var title: String
        var runs: [Run]
    }

    struct Timing {
        /// How long a page may take to load and stop changing.
        var limit: Duration = .seconds(30)
        /// How long the text must stay the same for a page to count as
        /// finished.
        var quiet: Duration = .milliseconds(1500)
    }

    /// How long reading the text may take, after the page has loaded.
    private static let readLimit: Duration = .seconds(10)
    /// A page with more runs of text than this isn't read.
    private static let maximumRuns = 100_000

    private let page: WebPage
    private let gate = MenuPageGate()
    private let clock = ContinuousClock()
    private let deadline: ContinuousClock.Instant
    private let quietTime: Duration
    private var navigation: Task<Void, Never>?
    private var navigationError: MenuPageError?

    init(timing: Timing = Timing()) {
        var configuration = WebPage.Configuration()
        configuration.websiteDataStore = .nonPersistent()
        // As wide as on a desktop, so tables keep their columns on iPhone.
        configuration.defaultNavigationPreferences.preferredContentMode = .desktop
        configuration.userContentController.addUserScript(
            WKUserScript(source: MenuPageScripts.preparation, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        page = WebPage(configuration: configuration, navigationDecider: gate)
        deadline = clock.now + timing.limit
        quietTime = timing.quiet
    }

    /// Loads the page and waits until its text has stopped changing. At the
    /// time limit it settles for what the page shows by then.
    ///
    /// WebPage's `finished` event doesn't always come, so this watches
    /// `isLoading` and the text, and uses the events only for errors.
    func load(_ source: Source) async throws(MenuPageError) -> Loaded {
        navigation = Task { [weak self, page] in
            do {
                switch source {
                case .link(let url): for try await _ in page.load(URLRequest(url: url)) {}
                case .html(let html, let address): for try await _ in page.load(html: html, baseURL: address) {}
                }
            } catch {
                // A page that sends the visitor on cancels its own load.
                let cause = Self.cause(of: error)
                if (cause as? URLError)?.code != .cancelled {
                    self?.navigationError = (cause as? URLError).map(MenuPageError.init) ?? .other
                }
            }
        }
        defer { navigation?.cancel() }

        var length = 0
        var lastChange = clock.now
        while clock.now < deadline {
            // The gate's reason comes first: WebKit reports what it stopped as
            // an error too.
            switch gate.verdict {
            case .show: break
            case .pdf(let url): return .pdf(url)
            case .refuse(let error): throw error
            }
            if let navigationError { throw navigationError }

            let current = await call(MenuPageScripts.textLength, until: min(deadline, clock.now + .seconds(2))) as? Int
            // No answer means the page is busy, so it hasn't settled.
            if current == nil || current != length {
                length = current ?? length
                lastChange = clock.now
            } else if length > 0, !page.isLoading, clock.now - lastChange >= quietTime {
                return .page
            }
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { throw .other }
        }
        if length == 0, page.isLoading { throw .timedOut }
        return .page
    }

    private static func cause(of error: any Error) -> any Error {
        if case .failedProvisionalNavigation(let cause)? = error as? WebPage.NavigationError { cause } else { error }
    }

    /// The text the page shows now.
    func visibleText() async throws(MenuPageError) -> MenuDocument {
        let result = await call(
            MenuPageScripts.visibleText, arguments: ["limit": Self.maximumRuns], until: clock.now + Self.readLimit)
        if Task.isCancelled { throw .other }
        guard let json = result as? String, let text = try? JSONDecoder().decode(PageText.self, from: Data(json.utf8)) else {
            throw .timedOut
        }
        guard text.runs.count <= Self.maximumRuns else { throw .tooLarge }
        return MenuDocument(
            kind: .webPage,
            runs: text.runs.map { PositionedText(text: $0.text, x: $0.x, y: $0.y, width: $0.width, height: $0.height) },
            hints: MenuNameHints(pageTitle: text.title, host: page.url?.host()))
    }

    /// Opens hidden sections that mention nutrition. False when there are none.
    func revealNutrition() async -> Bool {
        let count = await call(MenuPageScripts.revealNutrition, until: clock.now + Self.readLimit) as? Int
        return (count ?? 0) > 0
    }

    /// Runs a script apart from the page's own. Nil when it fails or hasn't
    /// answered by `limit`: a page's own script can keep WebKit busy, and that
    /// mustn't hold up Cancel.
    private func call(
        _ script: String, arguments: [String: Any] = [:], until limit: ContinuousClock.Instant
    ) async -> Any? {
        let answer = Answer()
        let running = Task { [page] in
            answer.value = try? await page.callJavaScript(script, arguments: arguments, contentWorld: .defaultClient)
            answer.hasCome = true
        }
        defer { running.cancel() }
        while !answer.hasCome, clock.now < limit, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(20))
        }
        return answer.value
    }

    @MainActor
    private final class Answer {
        var value: Any?
        var hasCome = false
    }
}

/// What to do with the server's answer to the user's link.
enum MenuPageVerdict: Equatable {
    case show
    case pdf(URL)
    case refuse(MenuPageError)

    /// The largest page read, in bytes, as its server states it.
    private static let maximumBytes = 20_000_000

    init(_ response: URLResponse) {
        if let status = (response as? HTTPURLResponse)?.statusCode, let error = MenuPageError(status: status) {
            self = .refuse(error)
            return
        }
        let type = response.mimeType?.lowercased() ?? ""
        let isPage = type.contains("html") || type.contains("xml") || ["", "text/plain"].contains(type)
        let isNamedPDF = [response.url?.path(), response.suggestedFilename].contains { $0?.lowercased().hasSuffix(".pdf") == true }
        if let url = response.url, type == "application/pdf" || (isNamedPDF && !isPage) {
            self = .pdf(url)
        } else if !isPage {
            self = .refuse(.notAWebPage)
        } else if response.expectedContentLength > Self.maximumBytes {
            self = .refuse(.tooLarge)
        } else {
            self = .show
        }
    }
}

/// Decides what the page may load: secure pages in the page itself, never a
/// new window or a download.
@MainActor
private final class MenuPageGate: WebPage.NavigationDeciding {
    private(set) var verdict = MenuPageVerdict.show
    /// Where the page itself is going, to tell its response from a frame's.
    private var destination: URL?
    private var isShowing = false

    func decidePolicy(
        for action: WebPage.NavigationAction, preferences: inout WebPage.NavigationPreferences
    ) async -> WKNavigationActionPolicy {
        // No target frame means a new window.
        guard let target = action.target, !action.shouldPerformDownload else { return .cancel }
        guard target.isMainFrame else { return .allow }
        guard let url = action.request.url, url.scheme == "https" || url.scheme == "about" else {
            // An insecure page or another app. A page that already shows just
            // stays.
            if !isShowing { verdict = .refuse(.other) }
            return .cancel
        }
        destination = url
        return .allow
    }

    func decidePolicy(for response: WebPage.NavigationResponse) async -> WKNavigationResponsePolicy {
        guard let url = response.response.url, let destination, Self.isSame(url, destination) else {
            return response.canShowMimeType ? .allow : .cancel
        }
        verdict = MenuPageVerdict(response.response)
        isShowing = verdict == .show
        return isShowing ? .allow : .cancel
    }

    private static func isSame(_ first: URL, _ second: URL) -> Bool {
        func withoutFragment(_ url: URL) -> String { String(url.absoluteString.prefix { $0 != "#" }) }
        return withoutFragment(first) == withoutFragment(second)
    }
}

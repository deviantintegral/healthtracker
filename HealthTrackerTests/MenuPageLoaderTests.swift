import Foundation
import HealthCore
import Testing
@testable import HealthTracker

/// Renders pages in WebKit from strings, so nothing goes over the network.
@MainActor
struct MenuPageLoaderTests {
    private static let address = URL(string: "https://www.juniperlane.example/menu")!

    /// These pages finish at once, so the tests wait less for them to settle.
    private static let quick = MenuPageRenderer.Timing(quiet: .milliseconds(400))

    private func document(_ html: String, timing: MenuPageRenderer.Timing = quick) async throws -> MenuDocument {
        try await MenuPageLoader.document(showing: .html(html, address: Self.address), timing: timing)
    }

    private func fixture(_ name: String) async throws -> MenuDocument {
        try await document(String(decoding: MenuFixtures.data("pages", name, "html"), as: UTF8.self))
    }

    // MARK: The fixture menus

    @Test(arguments: ["standard-en", "reordered-fr", "no-serving-allergens", "rotated-headers", "sizes-under-dishes", "item-single", "item-lists"])
    func readsTheFixturePage(name: String) async throws {
        let document = try await fixture(name)
        let items = try MenuImportReader.read(document).items
        let expected = try MenuFixtures.expectedItems(name)

        #expect(document.kind == .webPage)
        #expect(document.runs.allSatisfy { $0.page == 0 })
        #expect(document.hints.pageTitle?.contains("Juniper Lane") == true)
        #expect(document.hints.host == "www.juniperlane.example")
        #expect(items.count == expected.count)
        for (item, wanted) in zip(items, expected) {
            #expect(item == wanted)
        }
    }

    @Test func findsNoNutritionOnAnOrdinaryPage() async throws {
        let document = try await fixture("no-nutrition")
        #expect(document.runs.contains { $0.text == "Our Story" })
        #expect(throws: MenuReadError.noNutritionFound) { try MenuImportReader.read(document) }
    }

    // MARK: What a page hides

    private static let header = "<tr><th>Item</th><th>Calories</th><th>Fat (g)</th><th>Sodium (mg)</th><th>Protein (g)</th></tr>"

    private static func table(_ food: String) -> String {
        "<table>\(header)<tr><td>\(food)</td><td>540</td><td>26</td><td>980</td><td>31</td></tr></table>"
    }

    /// The ways a page collapses a section. None shows its table.
    private static let collapsed = [
        "<div style='display: none'>TABLE</div>",
        "<div hidden>TABLE</div>",
        "<div style='visibility: hidden'>TABLE</div>",
        "<div style='max-height: 0; overflow: hidden; transition: max-height 2s'>TABLE</div>",
        "<details><summary>Nutrition</summary>TABLE</details>",
        "<dialog>TABLE</dialog>",
        "<section style='display: none'><div style='height: 0; overflow: hidden'>TABLE</div></section>",
    ].enumerated().map { $1.replacing("TABLE", with: table("Hidden Burger \($0 + 1)")) }.joined(separator: "\n")

    @Test func opensCollapsedSectionsWhenNothingElseIsThere() async throws {
        let items = try await MenuImportReader.read(document("<h1>Burgers</h1>\(Self.collapsed)<p>Prices vary.</p>")).items
        #expect(items.map(\.name) == (1...7).map { "Hidden Burger \($0)" })
        #expect(items.allSatisfy { $0.nutrients == [.energy: 540, .totalFat: 26, .sodium: 980, .protein: 31] })
    }

    @Test func leavesSectionsCollapsedWhenThePageShowsATable() async throws {
        let shown = try await document("<h1>Burgers</h1>\(Self.table("Shown Burger"))\(Self.collapsed)")
        #expect(try MenuImportReader.read(shown).items.map(\.name) == ["Shown Burger"])
        #expect(!shown.runs.contains { $0.text.contains("Hidden") })
    }

    /// Two collapsed foods that would both cover the page when opened.
    @Test func readsHiddenOverlaysOneAfterTheOther() async throws {
        let overlays = ["First Wrap", "Second Wrap"].map {
            "<div style='display: none; position: fixed; inset: 0'><h2>\($0)</h2>\(Self.table($0))</div>"
        }
        let items = try await MenuImportReader.read(document("<h1>Wraps</h1>" + overlays.joined())).items
        #expect(items.map(\.name) == ["First Wrap", "Second Wrap"])
    }

    /// Each row repeats its value in one of the patterns sites use for text
    /// meant only for screen readers.
    @Test func leavesOutScreenReaderText() async throws {
        let rows = [
            ("Calories", "540", "position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0, 0, 0, 0); white-space: nowrap"),
            ("Fat", "26 g", "position: absolute; width: 1px; height: 1px; overflow: hidden"),
            ("Sodium", "980 mg", "position: absolute; clip-path: inset(50%)"),
            ("Protein", "31 g", "position: absolute; left: -9999px"),
        ]
        let list = rows.map { "<div><span>\($0)</span> <span>\($1)</span><span style='\($2)'>\($0) \($1)</span></div>" }
        let document = try await document("<h2>Lane Classic Burger</h2>" + list.joined())

        #expect(document.runs.map(\.text) == ["Lane Classic Burger"] + rows.flatMap { [$0.0, $0.1] })
        let item = try #require(try MenuImportReader.read(document).items.first)
        #expect(item.nutrients == [.energy: 540, .totalFat: 26, .sodium: 980, .protein: 31])
    }

    @Test func leavesOutTextThatIsNotContent() async throws {
        let document = try await document("""
            <p>Shown &amp; kept</p><script>const calories = 1</script><style>p { color: black }</style>
            <noscript>Turn on JavaScript</noscript><template><p>Template</p></template>
            """)
        #expect(document.runs.map(\.text) == ["Shown & kept"])
    }

    // MARK: Rendering

    /// Off screen, WebKit never calls `requestAnimationFrame`, and holds a
    /// page's timers back by up to a second, so this waits as long as the app.
    @Test func readsAPageDrawnLateInAnAnimationFrame() async throws {
        let script = "setTimeout(() => requestAnimationFrame(() => { document.getElementById('menu').innerHTML = `\(Self.table("Late Burger"))` }), 700)"
        // Many sites allow no styles but their own, which mustn't stop the
        // loader from setting close columns apart.
        let policy = "<meta http-equiv='Content-Security-Policy' content=\"style-src 'self'\">"
        let document = try await document("\(policy)<h1>Burgers</h1><div id='menu'></div><script>\(script)</script>", timing: .init())
        #expect(try MenuImportReader.read(document).items.map(\.name) == ["Late Burger"])
    }

    @Test func laysThePageOutAsOnADesktop() async throws {
        let document = try await document("""
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <style>body { margin: 0 } #right { position: absolute; right: 0 }</style><span id="right">Edge</span>
            """)
        let edge = try #require(document.runs.first)
        #expect((950...1300).contains(edge.x + edge.width))
    }

    /// A paragraph's lines are separate runs, each where it is drawn.
    @Test func splitsWrappedTextIntoLines() async throws {
        let runs = try await document("<p style='width: 120px; font: 16px Helvetica'>Smoked paprika chicken skewers with herbs</p>").runs
        #expect(runs.count > 1)
        #expect(runs.map(\.text).joined(separator: " ") == "Smoked paprika chicken skewers with herbs")
        #expect(zip(runs, runs.dropFirst()).allSatisfy { $0.y + $0.height <= $1.y + 1 && $0.width <= 121 })
    }

    /// The limit, which ends the load here, includes starting WebKit's web
    /// content process: long on a busy simulator. The quiet time is longer,
    /// so a slowed clock can't look settled.
    @Test func readsWhatIsThereWhenAPageNeverSettles() async throws {
        let ticker = "<p id='clock'>0</p><script>let n = 0; setInterval(() => { document.getElementById('clock').textContent += ++n }, 100)</script>"
        let document = try await document(Self.table("Busy Burger") + ticker, timing: .init(limit: .seconds(8), quiet: .seconds(20)))
        #expect(try MenuImportReader.read(document).items.first?.name == "Busy Burger")
    }

    /// The page would take 20 seconds to count as settled.
    @Test func stopsWhenCancelled() async throws {
        let ticker = "<p id='clock'>0</p><script>setInterval(() => { document.getElementById('clock').textContent += 1 }, 100)</script>"
        let load = Task { try await document(ticker, timing: .init(quiet: .seconds(20))) }
        try await Task.sleep(for: .milliseconds(500))
        let clock = ContinuousClock()
        let cancelled = clock.now
        load.cancel()
        await #expect(throws: MenuPageError.self) { try await load.value }
        #expect(clock.now - cancelled < .seconds(3))
    }

    // MARK: Links

    @Test(arguments: ["", "not a link", "ftp://example.com/menu.pdf", "mailto:menu@example.com"])
    func refusesWhatIsNotAWebLink(text: String) async {
        await #expect(throws: MenuPageError.invalidLink) { try await MenuPageLoader.load(text) }
    }

    @Test func sortsAResponse() throws {
        func verdict(_ link: String, _ status: Int = 200, type: String, headers: [String: String] = [:]) throws -> MenuPageVerdict {
            let fields = headers.merging(["Content-Type": type]) { $1 }
            let response = HTTPURLResponse(url: try #require(URL(string: link)), statusCode: status, httpVersion: nil, headerFields: fields)
            return MenuPageVerdict(try #require(response))
        }
        #expect(try verdict("https://a.example/menu", type: "text/html; charset=utf-8") == .show)
        #expect(try verdict("https://a.example/menu.pdf", type: "text/html") == .show)
        #expect(try verdict("https://a.example/files/12", type: "application/pdf") == .pdf(#require(URL(string: "https://a.example/files/12"))))
        #expect(try verdict("https://a.example/Menu.PDF", type: "application/octet-stream") == .pdf(#require(URL(string: "https://a.example/Menu.PDF"))))
        #expect(try verdict("https://a.example/get", type: "application/octet-stream", headers: ["Content-Disposition": "attachment; filename=\"menu.pdf\""]) == .pdf(#require(URL(string: "https://a.example/get"))))
        #expect(try verdict("https://a.example/menu.zip", type: "application/zip") == .refuse(.notAWebPage))
        #expect(try verdict("https://a.example/menu", 404, type: "text/html") == .refuse(.notFound))
        #expect(try verdict("https://a.example/menu.pdf", 403, type: "application/pdf") == .refuse(.refused(status: 403)))
        #expect(try verdict("https://a.example/menu", type: "text/html", headers: ["Content-Length": "99000000"]) == .refuse(.tooLarge))
    }

    @Test func downloadsAndReadsAPDF() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CannedServer.self]
        func read(_ path: String) async throws -> MenuDocument {
            try await MenuPageLoader.pdf(at: #require(URL(string: "https://menus.example/\(path)")), configuration: configuration)
        }

        let document = try await read("menu.pdf")
        #expect(document.kind == .pdf)
        #expect(document.hints.fileName == "menu.pdf")
        #expect(try MenuImportReader.read(document).items == MenuFixtures.expectedItems("rotated-headers"))

        await #expect(throws: MenuPageError.pdf(.notAPDF)) { try await read("noise.pdf") }
        await #expect(throws: MenuPageError.notFound) { try await read("missing.pdf") }
        await #expect(throws: MenuPageError.pdf(.tooLarge)) { try await read("huge.pdf") }
        await #expect(throws: MenuPageError.offline) { try await read("offline.pdf") }
    }

    // MARK: Samples

    @Test func theSamplesReadBack() async throws {
        let page = try await MenuImportReader.read(MenuPageLoader.sample(for: "https://example.com/nutrition", timing: Self.quick))
        #expect(page.suggestedName == "Juniper Lane Grill")
        #expect(page.items.count == 14)
        #expect(Set(page.items.compactMap(\.section)).count == 3)
        #expect(page.items.allSatisfy { $0.servingGrams != nil })
        #expect(page.unrecognisedHeaders.map(\.headerText) == ["Roughage (g)"])
        #expect(page.flags.filter { !$0.value.isEmpty }.count == 1)

        let pdf = try await MenuPageLoader.sample(for: "https://example.com/nutrition.pdf", timing: Self.quick)
        #expect(pdf.kind == .pdf)
        #expect(try MenuImportReader.read(pdf).items == page.items)

        let single = try await MenuImportReader.read(MenuPageLoader.sample(for: "https://example.com/single", timing: Self.quick))
        #expect(single.items.count == 1)
        #expect(single.flags.filter { !$0.value.isEmpty }.isEmpty)

        let none = try await MenuPageLoader.sample(for: "https://example.com/no-menu", timing: Self.quick)
        #expect(throws: MenuReadError.noNutritionFound) { try MenuImportReader.read(none) }
    }
}

/// Answers a `URLSession` without the network, by the last part of the path.
private final class CannedServer: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        var status = 200
        var headers = ["Content-Type": "application/pdf"]
        var body = Data("This isn’t a PDF at all.".utf8)
        switch url.lastPathComponent {
        case "menu.pdf": body = (try? MenuFixtures.pdf("rotated-headers")) ?? Data()
        case "missing.pdf": status = 404
        case "huge.pdf": headers["Content-Length"] = "\(MenuPDFExtractor.maximumBytes + 1)"
        case "offline.pdf":
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        default: break
        }
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }
}

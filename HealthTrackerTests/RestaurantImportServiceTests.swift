import Foundation
import HealthCore
import HealthStore
import LabelScanning
import Testing
@testable import HealthTracker

/// Drives the import with stub mode's sample pages and model, so nothing goes
/// over the network.
@MainActor
struct RestaurantImportServiceTests {
    /// The samples finish at once, so the tests wait less for them to settle.
    private func service(
        quiet: Duration = .milliseconds(400), models: [ScanModel] = LabelScanService.scanModels(stubbed: true)
    ) -> RestaurantImportService {
        let timing = MenuPageRenderer.Timing(quiet: quiet)
        return RestaurantImportService(
            loadPage: { link async throws(MenuPageError) in
                try await MenuPageLoader.sample(for: RecipeLink.normalized(link) ?? link, timing: timing)
            },
            suggester: MenuHeaderSuggester(models: models)
        )
    }

    private func roughage(in draft: MenuDraft) -> [MenuDraft.Column] {
        draft.tables.flatMap(\.columns).filter { $0.headerText == "Roughage (g)" }
    }

    @Test func aPageAndItsPDFGiveTheSameFoodsWithTheModelsGuess() async throws {
        let page = try await service().read(link: " example.com/nutrition ")
        #expect(page.source == .link("https://example.com/nutrition"))
        #expect(page.draft.suggestedName == "Juniper Lane Grill")
        #expect(page.draft.items.count == 14)
        #expect(!page.suggestionsUnavailable)
        #expect(!roughage(in: page.draft).isEmpty)
        #expect(roughage(in: page.draft).allSatisfy { $0.role == .nutrient(.dietaryFiber) && $0.roleSource == .modelGuess })
        #expect(page.draft.items.first?.nutrients[.dietaryFiber] == 4)

        let linked = try await service().read(link: "https://example.com/nutrition.pdf")
        #expect(linked.draft.items == page.draft.items)

        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        try RestaurantImportSamples.menuPDF().write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let file = try await service().read(file: url)
        #expect(file.source == .file(name: url.lastPathComponent))
        #expect(file.draft.items == page.draft.items)
        #expect(roughage(in: file.draft).allSatisfy { $0.roleSource == .modelGuess })
    }

    @Test func withoutAModelTheDraftIsLeftAsRead() async throws {
        let imported = try await service(models: []).read(pdf: RestaurantImportSamples.menuPDF(), fileName: "menu.pdf")
        #expect(imported.suggestionsUnavailable)
        #expect(imported.draft.items.count == 14)
        #expect(imported.draft.unrecognisedHeaders.map(\.headerText) == ["Roughage (g)"])

        // Nothing to ask about, so nothing went unread.
        let single = try await service(models: []).read(link: "https://example.com/single")
        #expect(!single.suggestionsUnavailable)
    }

    @Test func eachFailureKeepsItsReason() async {
        await #expect(throws: RestaurantImportError.menu(.noNutritionFound)) {
            try await service().read(link: "https://example.com/no-menu")
        }
        await #expect(throws: RestaurantImportError.page(.invalidLink)) {
            // The app's own loader, which refuses it before the network.
            try await RestaurantImportService().read(link: "mailto:menu@example.com")
        }
        await #expect(throws: RestaurantImportError.pdf(.notAPDF)) {
            try await service().read(pdf: Data("Not a PDF".utf8), fileName: nil)
        }
        await #expect(throws: RestaurantImportError.unreadableFile) {
            try await service().read(file: URL(filePath: "/nowhere/menu.pdf"))
        }
    }

    @Test func pastedAndDroppedItemsBecomeAPDFOrALink() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        let menu = RestaurantImportSamples.menuPDF()
        try menu.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let link = NSItemProvider(object: try #require(NSURL(string: "https://example.com/nutrition")))
        let text = NSItemProvider(object: " example.com/menu\n" as NSString)
        let file = try #require(NSItemProvider(contentsOf: url))

        // The PDF wins, wherever it is.
        guard case .pdf(let data, _)? = await RestaurantImportSheetItems.request(from: [link, file]) else {
            Issue.record("The PDF wasn’t found")
            return
        }
        #expect(data == menu)
        #expect(await RestaurantImportSheetItems.request(from: [NSItemProvider(object: url as NSURL)]) == .file(url))
        #expect(await RestaurantImportSheetItems.request(from: [link]) == .link("https://example.com/nutrition"))
        #expect(await RestaurantImportSheetItems.request(from: [text]) == .link("example.com/menu"))
        #expect(await RestaurantImportSheetItems.request(from: []) == nil)
    }

    /// The page would take 20 seconds to count as settled.
    @Test func cancellingStopsTheRead() async throws {
        let service = service(quiet: .seconds(20))
        let start = ContinuousClock.now
        let reading = Task { try await service.read(link: "https://example.com/nutrition") }
        try await Task.sleep(for: .milliseconds(500))
        reading.cancel()
        await #expect(throws: RestaurantImportError.page(.other)) { try await reading.value }
        #expect(ContinuousClock.now - start < .seconds(10))
    }
}

import Foundation
@testable import HealthCore
@testable import HealthCoreReferenceData
import Testing

/// Times loading and searching the bundled catalogue, so a slowdown from a
/// larger catalogue or a costlier ranking fails CI instead of reaching the
/// app. The budgets are four to five times the slowest measured times, so
/// a slow runner passes and an order-of-magnitude regression doesn't.
@Suite("ReferenceCatalogue performance")
struct ReferenceCataloguePerformanceTests {
    /// What a person types into the search field, letter by letter, then a
    /// few whole words.
    static let queries = ["p", "pi", "piz", "pizza", "apple", "milk", "flour", "chicken", "rice", "sugar", "chicken breast raw"]

    /// Measured with 22,443 foods, FNDDS included (December 2026), in
    /// seconds: Linux debug build 4.1–4.3 (CI runs HealthCore's tests
    /// there), Mac VM release 0.93–1.0. Without FNDDS's 5,431 foods the
    /// Mac VM release build took 0.74; the earlier staples-only catalogue
    /// of 10,530 foods took 2.0–2.4 and 0.47.
    static let loadBudget = 15.0

    /// The slowest of `queries` ("p", which matches the most names), in
    /// seconds: Linux debug 0.13–0.16, Mac VM release 0.007. It was 0.005
    /// on the Mac VM without FNDDS, and 0.003 with 10,530 foods.
    static let searchBudget = 0.75

    static func seconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }

    @Test("Loads the bundled catalogue within budget")
    func load() throws {
        let clock = ContinuousClock()
        var catalogue: ReferenceCatalogue?
        let elapsed = clock.measure { catalogue = ReferenceCatalogue.loadBundled() }
        let loaded = try #require(catalogue)
        #expect(loaded.foods.count > 10_000)
        print("Loaded \(loaded.foods.count) reference foods in \(Self.seconds(elapsed)) s")
        // The app loads it once, off the main thread (ReferenceSearch).
        #expect(Self.seconds(elapsed) < Self.loadBudget)
    }

    @Test("Each typical search runs within budget")
    func search() throws {
        let catalogue = try #require(ReferenceCatalogue.bundled)
        let clock = ContinuousClock()
        var slowest: (query: String, seconds: Double) = ("", 0)
        for query in Self.queries {
            let elapsed = Self.seconds(clock.measure { _ = catalogue.search(query, region: "CA") })
            if elapsed > slowest.seconds { slowest = (query, elapsed) }
        }
        print("Slowest search: \"\(slowest.query)\" in \(slowest.seconds) s")
        // Searching runs on each pause in typing, off the main thread.
        #expect(slowest.seconds < Self.searchBudget, "\"\(slowest.query)\" took \(slowest.seconds) s")
    }
}

import Foundation
import HealthCore
import Testing

@Suite("ReferenceCatalogue search")
struct ReferenceCatalogueTests {
    static func food(_ id: String, _ dataset: ReferenceDataset, _ name: String) -> ReferenceFood {
        ReferenceFood(id: id, dataset: dataset, name: name, group: "Fruits", nutrients: NutrientValues([.energy: 52]))
    }

    let catalogue = ReferenceCatalogue(file: ReferenceCatalogueFile(sources: [], foods: [
        food("cnf:1480", .cnf, "Apple, raw, with skin"),
        food("cnf:1500", .cnf, "Juice, apple, unsweetened"),
        food("fdc:171688", .fdcSRLegacy, "Apples, raw, with skin (Includes foods for USDA's Food Distribution Program)"),
        food("fdc:1750340", .fdcFoundation, "Apples, fuji, with skin, raw"),
        food("fdc:173944", .fdcSRLegacy, "Apple juice, canned or bottled, unsweetened"),
        food("cofid:14-319", .cofid, "Apples, eating, raw, flesh and skin"),
        food("cofid:13-001", .cofid, "Crème fraîche"),
        food("cnf:2000", .cnf, "Banana, raw"),
    ]))

    @Test("Matches word prefixes ignoring case, accents and word order")
    func matching() {
        #expect(catalogue.search("APPLE RAW", region: "US").map(\.id).contains("fdc:171688"))
        #expect(catalogue.search("raw apple", region: "US").map(\.id).contains("cnf:1480"))
        #expect(catalogue.search("creme", region: "US").map(\.id) == ["cofid:13-001"])
        #expect(catalogue.search("fraiche crème", region: "US").map(\.id) == ["cofid:13-001"])
        #expect(catalogue.search("apple banana", region: "US").isEmpty)
        #expect(catalogue.search("  ,, ", region: "US").isEmpty)
        // A word must start a name word, not sit inside one.
        #expect(catalogue.search("pple", region: "US").isEmpty)
    }

    @Test("Ranks by match quality, then the region's source, then name")
    func ranking() {
        #expect(catalogue.search("apple", region: "CA").map(\.id) == [
            // The first comma segment is fully matched.
            "cnf:1480", "fdc:1750340", "fdc:171688", "cofid:14-319",
            // A word of the first segment is matched.
            "fdc:173944",
            // Matched elsewhere in the name.
            "cnf:1500",
        ])
        #expect(catalogue.search("apple", region: "GB").prefix(4).map(\.id) == ["cofid:14-319", "fdc:1750340", "fdc:171688", "cnf:1480"])
        #expect(catalogue.search("apple", region: "US").prefix(4).map(\.id) == ["fdc:1750340", "fdc:171688", "cnf:1480", "cofid:14-319"])
        // Elsewhere: USDA, CNF, CoFID.
        #expect(catalogue.search("apple", region: "FR").prefix(4).map(\.id) == ["fdc:1750340", "fdc:171688", "cnf:1480", "cofid:14-319"])
        #expect(ReferenceSource.ranking(forRegion: "JE") == [.cofid, .fdc, .cnf])
        #expect(ReferenceSource.ranking(forRegion: nil) == [.fdc, .cnf, .cofid])
    }

    @Test("Leaves out excluded IDs and stops at the limit")
    func exclusionAndLimit() {
        #expect(!catalogue.search("apple", region: "CA", excluding: ["cnf:1480"]).map(\.id).contains("cnf:1480"))
        #expect(catalogue.search("apple", region: "CA", limit: 2).count == 2)

        let many = ReferenceCatalogue(file: ReferenceCatalogueFile(sources: [], foods: (0..<80).map {
            Self.food("cnf:\($0)", .cnf, "Apple \($0)")
        }))
        #expect(many.search("apple", region: "CA").count == ReferenceCatalogue.searchLimit)
    }

    @Test("Gives each source a share of the limit, so a long tail can't crowd another source out")
    func sourceShares() {
        let foods = (0..<60).map { Self.food("fdc:\($0)", .fdcSRLegacy, String(format: "Apples, canned, %02d", $0)) }
            + [Self.food("cofid:14-319", .cofid, "Apples, eating, raw, flesh and skin")]
        let catalogue = ReferenceCatalogue(file: ReferenceCatalogueFile(sources: [], foods: foods))
        let results = catalogue.search("apple", region: "US").map(\.id)
        #expect(results.count == ReferenceCatalogue.searchLimit)
        #expect(results.last == "cofid:14-319")
        #expect(results.prefix(3) == ["fdc:0", "fdc:1", "fdc:2"])
    }

    @Test("Ranks a match in the second segment above one further on")
    func segmentQuality() {
        let catalogue = ReferenceCatalogue(file: ReferenceCatalogueFile(sources: [], foods: [
            Self.food("cnf:1", .cnf, "Chicken, back, flour coated, fried"),
            Self.food("cnf:2", .cnf, "Grains, wheat flour, white, all purpose"),
            Self.food("fdc:3", .fdcSRLegacy, "Wheat flour, white, all-purpose"),
            Self.food("fdc:4", .fdcFoundation, "Flour, wheat, all-purpose"),
        ]))
        #expect(catalogue.search("flour", region: "CA").map(\.id) == ["fdc:4", "fdc:3", "cnf:2", "cnf:1"])
    }

    @Test("Round-trips through the compact file format")
    func fileFormat() throws {
        var apple = Self.food("cnf:1480", .cnf, "Apple, raw, with skin")
        apple.portions = [ServingSize(name: "1 medium", grams: 182)]
        let file = ReferenceCatalogueFile(sources: [], foods: [apple])
        let data = try JSONEncoder().encode(file)
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains(#""p":[["1 medium",182]]"#))
        let decoded = try ReferenceCatalogue(data: data)
        #expect(decoded.food(id: "cnf:1480")?.portions == [ServingSize(name: "1 medium", grams: 182)])
        #expect(decoded.food(id: "cnf:1480")?.nutrients == NutrientValues([.energy: 52]))
        #expect(ReferenceFood.sourceCode(ofID: "cofid:14-319") == "14-319")
        #expect(ReferenceFood.source(ofID: "fdc:171688") == .fdc)
    }
}

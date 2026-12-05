import Foundation
import HealthCore
import Testing
@testable import ReferenceFoodSources

/// The Open Food Facts rules on a committed excerpt of the extraction's
/// JSON Lines: a few real Canadian rows and made-up ones, each breaking
/// one rule.
@Suite("Open Food Facts mapper")
struct OpenFoodFactsMapperTests {
    static func rows() throws -> [OpenFoodFactsMapper.Row] {
        let url = Bundle.module.url(forResource: "Fixtures", withExtension: nil)!.appendingPathComponent("openfoodfacts/canada.jsonl")
        return try OpenFoodFactsMapper.decode(Data(contentsOf: url))
    }

    @Test("Keeps the scanned eligible rows, one per GTIN, ranked by scans then GTIN")
    func selection() throws {
        let all = try OpenFoodFactsMapper.products(from: Self.rows(), minimumScans: 0)
        // Left out: not sold in Canada, obsolete, no kcal, a data-quality
        // error, a bad check digit, an in-store code, no name, 11 digits.
        // The 12-digit peanut butter loses to its more-scanned 13-digit
        // twin; the ketchup twins tie on scans, so the lower raw code wins.
        #expect(all.map(\.gtin.digits) == [
            "00068100084665", "00057000002992", "00675625323188", "00060000000066", "00060000000073",
        ])
        #expect(all[1].name == "Tomato Ketchup")

        // The bundled file leaves out products nobody scanned (no scan
        // count, or 0).
        #expect(OpenFoodFactsMapper.minimumScans == 1)
        let scanned = try OpenFoodFactsMapper.products(from: Self.rows())
        #expect(scanned.map(\.gtin.digits) == ["00068100084665", "00057000002992", "00675625323188"])
        let ranked = try OpenFoodFactsMapper.ranked(from: Self.rows())
        #expect(ranked.map(\.scans) == [89, 49, 42, 0, 0])
    }

    @Test("Maps names, brands, basis, servings and nutrients as published")
    func mapping() throws {
        let byGTIN = try Dictionary(uniqueKeysWithValues: OpenFoodFactsMapper.products(from: Self.rows(), minimumScans: 0).map { ($0.gtin.digits, $0) })

        // Grams in the dump become each nutrient's unit exactly.
        let peanutButter = try #require(byGTIN["00068100084665"])
        #expect(peanutButter == BarcodeProduct(
            gtin: try #require(GTIN("0068100084665")),
            name: "PEANUT BUTTER",
            brand: "ONLY PEANUTS Kraft",
            labelBasis: .per100Grams,
            nutrients: NutrientValues([
                .energy: 600, .totalFat: 46.666668, .saturatedFat: 6.6666665, .transFat: 0, .cholesterol: 0,
                .sodium: 0, .potassium: 600, .totalCarbohydrate: 20, .dietaryFiber: 6.6666665,
                .totalSugars: 6.6666665, .protein: 26.666666, .vitaminA: 0.1, .vitaminC: 1.2, .vitaminD: 2.5,
                .calcium: 40, .iron: 3.6,
            ]),
            serving: ServingSize(name: "1 tbsp (15 g)", grams: 15),
            package: ServingSize(name: "750 g", grams: 750)
        ))

        // Millilitres (any case) make a per-100 ml product; the first brand.
        let ketchup = try #require(byGTIN["00057000002992"])
        #expect(ketchup.brand == "Heinz")
        #expect(ketchup.labelBasis == .per100Milliliters)
        #expect(ketchup.nutrients == NutrientValues([.energy: 133.33333, .totalFat: 0, .sodium: 948.2667, .totalSugars: 26.666666]))
        #expect(ketchup.serving == ServingSize(name: "15ml", milliliters: 15))
        #expect(ketchup.package == ServingSize(name: "1l", milliliters: 1000))

        // An empty main name falls back to English; negative and NaN
        // values are dropped; a serving or package without a positive
        // amount is left out.
        let oats = try #require(byGTIN["00675625323188"])
        #expect(oats.name == "Rolled Oats")
        #expect(oats.nutrients == NutrientValues([.energy: 375, .totalFat: 6.25]))
        #expect(oats.serving == nil)
        #expect(oats.package == nil)

        // Neither main nor English: the first non-empty name. No brand.
        let tourtiere = try #require(byGTIN["00060000000066"])
        #expect(tourtiere.name == "Tourtière")
        #expect(tourtiere.brand == "Maison")
        #expect(byGTIN["00060000000073"]?.brand == nil)
    }

    @Test("Writes a file the catalogue reads back")
    func roundTrip() throws {
        let products = try OpenFoodFactsMapper.products(from: Self.rows())
        let data = try BarcodeFileWriter.writeBlocks(region: "CA", source: PinnedSources.openFoodFacts, products: products, productsPerBlock: 2)
        let catalogue = try BarcodeCatalogue(data: data)
        #expect(catalogue.source == PinnedSources.openFoodFacts)
        #expect(try catalogue.allProducts() == products.sorted { $0.gtin < $1.gtin })
    }
}

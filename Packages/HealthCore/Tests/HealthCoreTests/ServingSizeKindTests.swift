import Foundation
import Testing
@testable import HealthCore

/// Whether a serving size is the label's serving or a package, and where
/// HealthCore sets it.
struct ServingSizeKindTests {
    private func keys(_ size: ServingSize) throws -> Set<String> {
        let data = try JSONEncoder().encode(size)
        return Set(try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any]).keys)
    }

    @Test func aKindIsOnlyEncodedWhenSet() throws {
        #expect(try keys(ServingSize(name: "1 cup", grams: 30)) == ["name", "grams"])
        #expect(try keys(ServingSize(name: "1 cup", grams: 30, kind: .package)) == ["name", "grams", "kind"])

        let old = Data(#"{"name":"1 cup","grams":30}"#.utf8)
        #expect(try JSONDecoder().decode(ServingSize.self, from: old).kind == nil)
        for kind in [ServingSize.Kind.serving, .package] {
            let size = ServingSize(name: "1 can", milliliters: 355, kind: kind)
            let decoded = try JSONDecoder().decode(ServingSize.self, from: JSONEncoder().encode(size))
            #expect(decoded == size)
            #expect(decoded.kind == kind)
        }
        let json = String(decoding: try JSONEncoder().encode(ServingSize(name: "a", kind: .serving)), as: UTF8.self)
        #expect(json.contains(#""kind":"serving""#))
    }

    @Test func barcodeProductsMarkTheirServingAndPackage() {
        let product = BarcodeProduct(
            gtin: GTIN("036000291452")!,
            name: "Soda", labelBasis: .per100Milliliters,
            nutrients: NutrientValues([.energy: 140]),
            serving: ServingSize(name: "1 can", milliliters: 355),
            package: ServingSize(name: "1 pack", milliliters: 2130)
        )
        #expect(product.servingSizes.map(\.kind) == [.serving, .package])
        #expect(product.servingSizes.map(\.name) == ["1 can", "1 pack"])
        #expect(product.matchDescription.servingSizes.map(\.kind) == [.serving, .package])
    }

    @Test func aRecipeAndAParsedLabelServingAreServings() {
        let recipe = RecipeCalculator.calculate(ingredients: [], servings: 2, cookedWeightGrams: 600)
        if case .serving(let serving) = recipe.basis { #expect(serving.kind == .serving) } else { Issue.record("not a serving basis") }

        #expect(LabelBasisParser.servingSize("1 biscuit (12 g)")?.kind == .serving)
        #expect(LabelBasisParser.servingSize("2 tbsp")?.kind == .serving)
    }

    @Test func applyingACorrectionKeepsEverySizesKind() throws {
        let food = FoodMatchDescription(
            name: "Cola", labelBasis: .serving(ServingSize(name: "1 can", milliliters: 355, kind: .serving)),
            servingSizes: [ServingSize(name: "1 pack", milliliters: 2130, kind: .package)],
            nutrients: NutrientValues([.energy: 140])
        )
        let scanned = FoodMatchDescription(
            name: "Cola", labelBasis: .serving(ServingSize(name: "1 bottle", milliliters: 500, kind: .serving)),
            servingSizes: [ServingSize(name: "1 case", milliliters: 12000, kind: .package)],
            nutrients: NutrientValues([.energy: 200])
        )
        let applied = try #require(LabelCorrection.compare(food: food, scanned: scanned).applied)
        let kinds = Dictionary(uniqueKeysWithValues: applied.servingSizes.map { ($0.name, $0.kind) })
        #expect(kinds["1 pack"] == .package)
        #expect(kinds["1 case"] == .package)
        #expect(kinds["1 can"] == .serving)
        if case .serving(let base) = applied.basis { #expect(base.kind == .serving) } else { Issue.record("not a serving basis") }
    }
}

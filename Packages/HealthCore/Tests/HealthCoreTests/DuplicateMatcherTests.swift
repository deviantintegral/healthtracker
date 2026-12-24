import Foundation
import Testing
import HealthCore

/// Duplicate matching with realistic label data: a scanned label against
/// foods already in the library.
struct DuplicateMatcherTests {
    // MARK: Sample foods

    /// General Mills Cheerios, as a Canadian label states it.
    private let cheerios = FoodMatchDescription(
        name: "Cheerios",
        brand: "General Mills",
        labelBasis: .serving(ServingSize(name: "⅔ cup (29 g)", grams: 29)),
        nutrients: NutrientValues([.energy: 110, .totalFat: 2, .totalCarbohydrate: 22, .totalSugars: 1, .protein: 3, .sodium: 160])
    )

    /// The same cereal from a per-100 g label.
    private let cheeriosPer100Grams = FoodMatchDescription(
        name: "Cheerios",
        brand: "General Mills",
        labelBasis: .per100Grams,
        nutrients: NutrientValues([.energy: 379, .totalFat: 6.9, .totalCarbohydrate: 75.9, .totalSugars: 3.4, .protein: 10.3, .sodium: 552])
    )

    private let honeyNutCheerios = FoodMatchDescription(
        name: "Honey Nut Cheerios",
        brand: "General Mills",
        labelBasis: .serving(ServingSize(name: "¾ cup (29 g)", grams: 29)),
        nutrients: NutrientValues([.energy: 110, .totalFat: 1.5, .totalCarbohydrate: 23, .totalSugars: 9, .protein: 2, .sodium: 150])
    )

    private func yogurt(_ name: String, brand: String? = nil) -> FoodMatchDescription {
        FoodMatchDescription(
            name: name,
            brand: brand,
            labelBasis: .serving(ServingSize(name: "¾ cup (175 g)", grams: 175)),
            nutrients: NutrientValues([.energy: 100, .totalFat: 0, .totalCarbohydrate: 6, .totalSugars: 6, .protein: 18, .sodium: 65])
        )
    }

    private func candidates(_ draft: FoodMatchDescription, _ foods: [(String, FoodMatchDescription)]) -> [DuplicateCandidate<String>] {
        DuplicateMatcher.candidates(for: draft, among: foods.map { (id: $0.0, food: $0.1) })
    }

    // MARK: Names

    @Test func namesIgnoreCaseAccentsPunctuationAndWordOrder() {
        #expect(FoodNameTokens.tokens("Greek Yogurt, Plain") == FoodNameTokens.tokens("plain greek yogurt"))
        #expect(FoodNameTokens.tokens("Crème Fraîche") == FoodNameTokens.tokens("creme fraiche"))
        #expect(FoodNameTokens.tokens("Peanut butter & jam") == FoodNameTokens.tokens("Jam and Peanut Butter"))

        let typed = yogurt("plain greek yogurt")
        let found = candidates(yogurt("Greek Yogurt, Plain"), [("typed", typed)])
        #expect(found.map(\.id) == ["typed"])
        #expect(found.first?.reasons.name == .same)
    }

    @Test func bilingualCanadianNameMatchesItsEnglishHalf() {
        let scanned = yogurt("Plain Greek Yogurt / Yogourt grec nature", brand: "Oikos")
        let typed = yogurt("Plain Greek Yogurt")
        let found = candidates(scanned, [("typed", typed)])
        #expect(found.map(\.id) == ["typed"])
        #expect(found.first?.reasons.name == .similar)
        #expect(found.first?.reasons.brand == .notCompared)
    }

    @Test func aNearlyIdenticalWordStillMatches() {
        // "Yogourt" (Canadian French spelling) against "Yogurt".
        let found = candidates(yogurt("Plain Greek Yogourt"), [("typed", yogurt("Plain Greek Yogurt"))])
        #expect(found.map(\.id) == ["typed"])
    }

    // MARK: Brands

    @Test func aMissingBrandIsNeutral() {
        var typed = cheerios
        typed.brand = nil
        let found = candidates(cheerios, [("typed", typed)])
        #expect(found.first?.reasons.brand == .notCompared)
        #expect(found.first?.reasons.name == .same)
    }

    @Test func aBrandInTheOtherNameCountsAsTheSameBrand() {
        let typed = FoodMatchDescription(
            name: "General Mills Cheerios",
            labelBasis: cheerios.labelBasis,
            nutrients: cheerios.nutrients
        )
        let found = candidates(cheerios, [("typed", typed)])
        #expect(found.map(\.id) == ["typed"])
        #expect(found.first?.reasons.brand == .same)
        #expect(found.first?.reasons.name == .same)
    }

    /// A bag of nacho cheese tortilla chips, as a Canadian label states it.
    private func nachoCheeseChips(_ name: String, brand: String) -> FoodMatchDescription {
        FoodMatchDescription(
            name: name,
            brand: brand,
            labelBasis: .serving(ServingSize(name: "1 serving (28 g)", grams: 28)),
            nutrients: NutrientValues([.energy: 150, .totalFat: 8, .saturatedFat: 1, .totalCarbohydrate: 18, .totalSugars: 1, .protein: 2, .sodium: 210])
        )
    }

    /// Scans suggest the everyday name ("Doritos Nacho Cheese", #119), while
    /// older foods kept the printed one ("Nacho Cheese"). With the product
    /// line as the brand, both directions still match.
    @Test func anEverydayNameMatchesThePrintedNameUnderTheSameBrand() {
        let everyday = nachoCheeseChips("Doritos Nacho Cheese", brand: "Doritos")
        let printed = nachoCheeseChips("Nacho Cheese", brand: "Doritos")

        let scannedEveryday = candidates(everyday, [("printed", printed)])
        #expect(scannedEveryday.map(\.id) == ["printed"])
        #expect(scannedEveryday.first?.reasons.brand == .same)
        #expect(scannedEveryday.first?.reasons.name == .same)

        let scannedPrinted = candidates(printed, [("everyday", everyday)])
        #expect(scannedPrinted.map(\.id) == ["everyday"])
        #expect(scannedPrinted.first?.reasons.brand == .same)
        #expect(scannedPrinted.first?.reasons.name == .same)
    }

    /// When the brand is the manufacturer, the product line is only in the
    /// everyday name, so the names differ by a word but still match.
    @Test func anEverydayNameMatchesThePrintedNameUnderAManufacturerBrand() {
        let everyday = nachoCheeseChips("Doritos Nacho Cheese", brand: "Frito-Lay")
        let printed = nachoCheeseChips("Nacho Cheese", brand: "Frito-Lay")

        let found = candidates(everyday, [("printed", printed)])
        #expect(found.map(\.id) == ["printed"])
        #expect(found.first?.reasons.brand == .same)
        #expect(found.first?.reasons.name == .similar)
    }

    @Test func differentBrandsOfTheSameFoodDontMatch() {
        let found = candidates(yogurt("Plain Greek Yogurt", brand: "Oikos"), [("liberte", yogurt("Plain Greek Yogurt", brand: "Liberté"))])
        #expect(found.isEmpty)
    }

    @Test func aBrandWrittenDifferentlyIsTheSameBrand() {
        let found = candidates(yogurt("Plain Greek Yogurt", brand: "Liberte"), [("liberte", yogurt("Plain Greek Yogurt", brand: "Liberté Canada"))])
        #expect(found.first?.reasons.brand == .same)
    }

    // MARK: Nutrition

    @Test func perServingAndPer100GramLabelsAreCompared() throws {
        let found = candidates(cheerios, [("per100", cheeriosPer100Grams)])
        let match = try #require(found.first)
        guard case .close(let difference) = match.reasons.nutrition else {
            Issue.record("Expected close nutrition, got \(match.reasons.nutrition)")
            return
        }
        #expect(difference < 0.05)
    }

    @Test func aPerServingLabelWithoutWeightReliesOnTheName() {
        let bar = FoodMatchDescription(
            name: "Chewy Granola Bar, Chocolate Chip",
            brand: "Quaker",
            labelBasis: .serving(ServingSize(name: "1 bar")),
            nutrients: NutrientValues([.energy: 100, .totalFat: 3.5, .totalCarbohydrate: 17, .protein: 1])
        )
        let per100 = FoodMatchDescription(
            name: "Quaker chocolate chip chewy granola bar",
            labelBasis: .per100Grams,
            nutrients: NutrientValues([.energy: 420, .totalFat: 14, .totalCarbohydrate: 71, .protein: 5])
        )
        let found = candidates(bar, [("per100", per100)])
        #expect(found.first?.reasons.nutrition == .unknown)
        #expect(found.first?.reasons.brand == .same)
    }

    @Test func gramsAndMillilitresAreNotCompared() {
        var milk = FoodMatchDescription(name: "Milk 2%", brand: "Natrel", labelBasis: .per100Milliliters, nutrients: NutrientValues([.energy: 50, .totalFat: 2]))
        let found = candidates(milk, [("grams", FoodMatchDescription(name: "Milk 2%", brand: "Natrel", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 200, .totalFat: 9])))])
        #expect(found.first?.reasons.nutrition == .unknown)
        milk.labelBasis = .per100Grams
        #expect(candidates(milk, [("same", milk)]).first?.reasons.nutrition == .close(maxDifference: 0))
    }

    @Test func oneMisreadValueIsMostlyClose() {
        // The scan read 5 g of fat where the can says 0 g.
        let scanned = FoodMatchDescription(
            name: "Pineapple Passion Mango Cocktail",
            brand: "Dole",
            labelBasis: .serving(ServingSize(name: "1 can (340 mL)", milliliters: 340)),
            nutrients: NutrientValues([.energy: 150, .totalFat: 5, .totalCarbohydrate: 35, .totalSugars: 33, .protein: 0.3, .sodium: 10])
        )
        let typed = FoodMatchDescription(
            name: "Dole Pineapple Passion Mango Cocktail",
            labelBasis: .per100Milliliters,
            nutrients: NutrientValues([.energy: 44, .totalFat: 0, .totalCarbohydrate: 10, .totalSugars: 9.7, .protein: 0.1, .sodium: 3])
        )
        let found = candidates(scanned, [("typed", typed)])
        #expect(found.first?.reasons == DuplicateReasons(name: .same, brand: .same, nutrition: .mostlyClose))
    }

    // MARK: Near misses

    @Test func aFlavourVariantDoesntMatch() {
        #expect(candidates(cheerios, [("honey-nut", honeyNutCheerios)]).isEmpty)
        #expect(candidates(yogurt("Plain Greek Yogurt"), [("vanilla", FoodMatchDescription(
            name: "Vanilla Greek Yogurt",
            labelBasis: .serving(ServingSize(name: "¾ cup (175 g)", grams: 175)),
            nutrients: NutrientValues([.energy: 150, .totalFat: 0, .totalCarbohydrate: 19, .totalSugars: 17, .protein: 15, .sodium: 60])
        ))]).isEmpty)
    }

    @Test func aBrandWordInsideAnotherProductsNameIsKept() {
        // "Orange" is part of the brand Simply Orange, but here it's the fruit.
        let juice = NutrientValues([.energy: 45, .totalCarbohydrate: 10, .totalSugars: 9, .protein: 0.5, .sodium: 0])
        let orange = FoodMatchDescription(name: "Orange Juice", brand: "Simply Orange", labelBasis: .per100Milliliters, nutrients: juice)
        let apple = FoodMatchDescription(name: "Apple Juice", labelBasis: .per100Milliliters, nutrients: juice)
        #expect(candidates(orange, [("apple", apple)]).isEmpty)
        #expect(candidates(yogurt("Greek Yogurt", brand: "The Greek Gods"), [("vanilla", yogurt("Vanilla Yogurt"))]).isEmpty)
    }

    @Test func similarNutritionAloneNeverMatches() {
        // Same macros, unrelated names: the name floor stops it.
        let oats = FoodMatchDescription(name: "Rolled Oats", brand: "General Mills", labelBasis: cheerios.labelBasis, nutrients: cheerios.nutrients)
        #expect(candidates(cheerios, [("oats", oats)]).isEmpty)
    }

    // MARK: Ranking

    @Test func atMostThreeBestFirstAndTiesKeepTheirOrder() {
        var noBrand = cheerios
        noBrand.brand = nil
        let foods: [(String, FoodMatchDescription)] = [
            ("honey-nut", honeyNutCheerios),
            ("no-brand-1", noBrand),
            ("exact", cheerios),
            ("no-brand-2", noBrand),
            ("per100", cheeriosPer100Grams),
            ("no-brand-3", noBrand),
        ]
        let found = candidates(cheerios, foods)
        #expect(found.count == DuplicateMatcher.maxCandidates)
        // The exact and per-100 g labels score equally; input order decides.
        #expect(found.map(\.id) == ["exact", "per100", "no-brand-1"])
        #expect(found.allSatisfy { $0.score >= DuplicateMatcher.threshold })
        #expect(found == candidates(cheerios, foods))
    }

    @Test func noFoodsNoCandidates() {
        #expect(candidates(cheerios, []).isEmpty)
        #expect(candidates(FoodMatchDescription(name: "", labelBasis: .per100Grams, nutrients: NutrientValues()), [("c", cheerios)]).isEmpty)
    }

    // MARK: Barcodes

    private func withBarcode(_ food: FoodMatchDescription, _ barcode: String?) -> FoodMatchDescription {
        var copy = food
        copy.barcode = barcode
        return copy
    }

    @Test func aFoodWithTheSameBarcodeIsFirstWhateverItsNameOrNutrition() {
        let code = "00036000291452"
        let draft = withBarcode(cheerios, code)
        let unrelated = withBarcode(yogurt("Something else entirely"), code)
        let found = candidates(draft, [
            ("name", cheeriosPer100Grams),
            ("barcode", unrelated),
            ("other code", withBarcode(yogurt("Something else entirely"), "04006381333931")),
        ])
        #expect(found.map(\.id) == ["barcode", "name"])
        #expect(found.first?.reasons.barcode == true)
        #expect(found.last?.reasons.barcode == false)
    }

    @Test func nilBarcodesChangeNothing() {
        let foods = [("a", cheeriosPer100Grams), ("b", honeyNutCheerios)]
        let plain = candidates(cheerios, foods)
        #expect(candidates(withBarcode(cheerios, "00036000291452"), foods) == plain)
        #expect(candidates(cheerios, foods.map { ($0.0, withBarcode($0.1, "00036000291452")) }) == plain)
        #expect(plain.allSatisfy { $0.reasons.barcode == false })
    }

    /// Product Found: a bundled product (brand in the database's words,
    /// per 100 g, with its serving) matches a hand-entered food of the same
    /// name and brand, whatever the barcode, and a different brand doesn't.
    @Test func aBundledProductMatchesTheHandEnteredFood() {
        let product = FoodMatchDescription(
            name: "Peanut Butter",
            brand: "ONLY PEANUTS Kraft",
            labelBasis: .per100Grams,
            servingSizes: [ServingSize(name: "1 tbsp", grams: 15)],
            nutrients: NutrientValues([.energy: 600, .totalFat: 46.7, .totalCarbohydrate: 20, .protein: 26.7])
        )
        let own = FoodMatchDescription(
            name: "Peanut Butter",
            brand: "Kraft",
            labelBasis: .per100Grams,
            nutrients: NutrientValues([.energy: 600, .totalFat: 47, .totalCarbohydrate: 20, .protein: 27])
        )
        let other = FoodMatchDescription(
            name: "Peanut Butter",
            brand: "Skippy",
            labelBasis: .per100Grams,
            nutrients: NutrientValues([.energy: 600, .totalFat: 47, .totalCarbohydrate: 20, .protein: 27])
        )
        let found = candidates(product, [("own", own), ("other", other)])
        #expect(found.map(\.id) == ["own"])
        #expect(found.first?.reasons.barcode == false)
    }

    // MARK: New Food's "You already have…"

    private func named(_ name: String, brand: String? = nil, nutrients: NutrientValues = NutrientValues()) -> FoodMatchDescription {
        FoodMatchDescription(name: name, brand: brand, labelBasis: .per100Grams, nutrients: nutrients)
    }

    /// Each is a candidate for a scan's review, but a different food.
    @Test(arguments: [("Peanut Butter", "Butter"), ("Oat Milk", "Milk"), ("Apple Pie", "Apple")])
    func aSimilarNameIsNotAFoodYouAlreadyHave(typed: String, saved: String) {
        let foods = [(id: 1, food: named(saved))]
        #expect(DuplicateMatcher.candidates(for: named(typed), among: foods).map(\.id) == [1])
        #expect(DuplicateMatcher.alreadyHave(named(typed), among: foods).isEmpty)
    }

    @Test(arguments: ["Peanut Butter", "peanut butter", "PEANUT BUTTER", "Butter, peanut"])
    func theSameNameIsAFoodYouAlreadyHave(typed: String) {
        let foods = [(id: 1, food: named("Butter")), (id: 2, food: named("Peanut Butter", brand: "Kraft"))]
        #expect(DuplicateMatcher.alreadyHave(named(typed), among: foods).map(\.id) == [2])
    }

    /// Another brand of the same food is a different food, as in a scan's
    /// review.
    @Test func theSameNameFromAnotherBrandIsNotAFoodYouAlreadyHave() {
        let foods = [(id: 1, food: named("Peanut Butter", brand: "Kraft"))]
        #expect(DuplicateMatcher.alreadyHave(named("Peanut Butter", brand: "Skippy"), among: foods).isEmpty)
    }

    /// Similar names with a matching brand and label score higher than a
    /// bare same name, and mustn't use up the limit.
    @Test func similarNamesDoNotCrowdOutTheSameName() {
        let label = NutrientValues([.energy: 60, .totalFat: 2, .protein: 3])
        let draft = named("Vanilla Oat Drink Plus Protein", brand: "Oatly", nutrients: label)
        let similar = ["Vanilla Oat Drink Plus", "Vanilla Oat Drink Protein", "Vanilla Oat Plus Protein"]
        let foods = similar.enumerated().map { (id: $0.offset, food: named($0.element, brand: "Oatly", nutrients: label)) }
            + [(id: 9, food: named("Vanilla Oat Drink Plus Protein"))]
        #expect(DuplicateMatcher.candidates(for: draft, among: foods).map(\.id) == [0, 1, 2])
        #expect(DuplicateMatcher.alreadyHave(draft, among: foods).map(\.id) == [9])
    }
}

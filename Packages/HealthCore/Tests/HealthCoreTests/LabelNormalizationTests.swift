import Foundation
import HealthCore
import Testing

struct LabelNumberTests {
    @Test(arguments: [
        ("2,5", 2.5), ("2.5", 2.5), ("1 234", 1234), ("1,234", 1234), ("0,75", 0.75), ("0,125", 0.125), ("0,015", 0.015),
        ("<1", 1), ("< 0.5", 0.5), ("0", 0), ("2/3", 2.0 / 3), ("1 1/2", 1.5), ("½", 0.5), ("1½", 1.5),
    ] as [(String, Double)])
    func parses(text: String, expected: Double) throws {
        let value = try #require(LabelNumber.parse(text))
        #expect(abs(value - expected) < 1e-9)
    }

    @Test(arguments: ["", "abc", "1/0", "--"])
    func rejects(text: String) {
        #expect(LabelNumber.parse(text) == nil)
    }
}

struct NutrientNameMatcherTests {
    @Test(arguments: [
        ("Total Fat / Lipides", Nutrient.totalFat), ("Lipides", .totalFat), ("Fat", .totalFat),
        ("Saturated / saturés", .saturatedFat), ("of which saturates", .saturatedFat), ("+ Trans / trans", .transFat),
        ("Polyunsaturated / polyinsaturés", .polyunsaturatedFat), ("Monounsaturated / monoinsaturés", .monounsaturatedFat),
        ("Carbohydrate / Glucides", .totalCarbohydrate), ("Total Carbohydrate", .totalCarbohydrate),
        ("Fibre / Fibres", .dietaryFiber), ("Dietary Fiber", .dietaryFiber),
        ("Sugars / Sucres", .totalSugars), ("of which sugars", .totalSugars), ("Includes Added Sugars", .addedSugars),
        ("Protein / Protéines", .protein), ("Cholesterol / Cholestérol", .cholesterol),
        ("Sodium", .sodium), ("Potassium", .potassium), ("Calcium", .calcium), ("Iron / Fer", .iron),
        ("Vitamin C / Vitamine C", .vitaminC), ("Vitamine A", .vitaminA), ("Vitamin D", .vitaminD),
        ("Calories", .energy), ("Énergie", .energy), ("Energy", .energy),
    ])
    func matches(name: String, expected: Nutrient) {
        #expect(NutrientNameMatcher.match(name) == .nutrient(expected))
    }

    @Test func classifiesOtherRows() {
        #expect(NutrientNameMatcher.match("Salt") == .salt)
        #expect(NutrientNameMatcher.match("Sel") == .salt)
        #expect(NutrientNameMatcher.match("Omega-3 / oméga-3") == .ignored)
        #expect(NutrientNameMatcher.match("Caffeine") == .unknown)
        // Older US labels list "Calories from Fat" before "Total Fat".
        #expect(NutrientNameMatcher.match("Calories from Fat") == .ignored)
        #expect(NutrientNameMatcher.match("Calories") == .nutrient(.energy))
    }
}

struct LabelBasisParserTests {
    @Test func perServingWithWeight() {
        #expect(LabelBasisParser.parse("Per 2/3 cup (55 g)") == .serving(ServingSize(name: "2/3 cup", grams: 55, kind: .serving)))
        #expect(LabelBasisParser.parse("Per 1 tbsp (16 g)\npar 1 c. à soupe (16 g)") == .serving(ServingSize(name: "1 tbsp", grams: 16, kind: .serving)))
        #expect(LabelBasisParser.parse("Amount per serving 1/2 cup (125 mL)") == .serving(ServingSize(name: "1/2 cup", milliliters: 125, kind: .serving)))
        #expect(LabelBasisParser.parse("Serving Size 1 cup (250 mL)") == .serving(ServingSize(name: "1 cup", milliliters: 250, kind: .serving)))
        #expect(LabelBasisParser.parse("Per 1/5 package (50 g)") == .serving(ServingSize(name: "1/5 package", grams: 50, kind: .serving)))
        #expect(LabelBasisParser.parse("Per can (340 mL)") == .serving(ServingSize(name: "can", milliliters: 340, kind: .serving)))
    }

    @Test func bilingualTakesTheFirstLanguage() {
        #expect(LabelBasisParser.parse("per 1 cup (250 mL) / pour 1 tasse (250 mL)") == .serving(ServingSize(name: "1 cup", milliliters: 250, kind: .serving)))
        // The amount can be printed once, after the second language.
        #expect(LabelBasisParser.parse("Per 1/2 cup / par 1/2 tasse (125 mL)") == .serving(ServingSize(name: "1/2 cup", milliliters: 125, kind: .serving)))
    }

    @Test func perHundred() {
        #expect(LabelBasisParser.parse("pour 100 g") == .per100Grams)
        #expect(LabelBasisParser.parse("per 100 ml") == .per100Milliliters)
        #expect(LabelBasisParser.parse("Typical values per 100g") == .per100Grams)
        #expect(LabelBasisParser.parse("Per 100 mL / pour 100 mL") == .per100Milliliters)
    }

    @Test func servingWithoutWeight() {
        #expect(LabelBasisParser.parse("Per 1 bar") == .serving(ServingSize(name: "1 bar", kind: .serving)))
        #expect(LabelBasisParser.parse("Per 30 g") == .serving(ServingSize(name: "30 g", grams: 30, kind: .serving)))
        #expect(LabelBasisParser.parse("") == nil)
    }
}

struct LabelNormalizerTests {
    private func row(_ name: String, _ amount: String, _ unit: String) -> ScannedLabel.NutrientRow {
        ScannedLabel.NutrientRow(name: name, amount: amount, unit: unit)
    }

    @Test func bilingualCanadianPanel() {
        let label = ScannedLabel(
            name: "Creamy Toasted Soy Spread",
            brand: " WowButter ",
            netQuantity: "1 kg",
            basis: "Per 1 tbsp (16 g) / par 1 c. à soupe (16 g)",
            nutrients: [
                row("Calories", "100", ""),
                row("Total Fat / Lipides", "8", "g"),
                row("Saturated / saturés", "1,5", "g"),
                row("+ Trans / trans", "0", "g"),
                row("Omega-6 / oméga-6", "3.5", "g"),
                row("Carbohydrate / Glucides", "4", "g"),
                row("Sodium", "50", "mg"),
                row("Iron / Fer", "0.75", "mg"),
                row("Calcium", "4", "%"),
                row("Caffeine", "10", "mg"),
            ],
            uncertainFields: ["sodium"]
        )
        let normalized = LabelNormalizer.normalize(label)
        #expect(normalized.name == "Creamy Toasted Soy Spread")
        #expect(normalized.brand == "WowButter")
        #expect(normalized.basis == .serving(ServingSize(name: "1 tbsp", grams: 16, kind: .serving)))
        #expect(normalized.nutrients == NutrientValues([
            .energy: 100, .totalFat: 8, .saturatedFat: 1.5, .transFat: 0, .totalCarbohydrate: 4, .sodium: 50, .iron: 0.75,
        ]))
        #expect(normalized.unmappedRows == ["Caffeine"])
        #expect(normalized.uncertainFields == ["sodium"])
    }

    @Test func euPanelWithKilojoulesAndKilocalories() {
        let label = ScannedLabel(
            name: "Oat Biscuits",
            basis: "Per 100g",
            otherServings: ["1 biscuit (12 g)"],
            nutrients: [
                row("Energy", "1966", "kJ"),
                row("Energy", "469", "kcal"),
                row("Fat", "21", "g"),
                row("of which saturates", "9,6", "g"),
                row("Carbohydrate", "62", "g"),
                row("of which sugars", "17", "g"),
                row("Salt", "0.85", "g"),
            ]
        )
        let normalized = LabelNormalizer.normalize(label)
        #expect(normalized.basis == .per100Grams)
        #expect(normalized.servingSizes == [ServingSize(name: "1 biscuit", grams: 12, kind: .serving)])
        #expect(normalized.nutrients[.energy] == 469)
        #expect(normalized.nutrients[.saturatedFat] == 9.6)
        #expect(normalized.nutrients[.totalSugars] == 17)
        // Salt 0.85 g is 340 mg sodium.
        #expect(abs((normalized.nutrients[.sodium] ?? 0) - 340) < 1e-9)
        #expect(normalized.unmappedRows.isEmpty)
    }

    @Test func kilojoulesOnlyConvertsToKilocalories() {
        let label = ScannedLabel(basis: "per 100 ml", nutrients: [row("Énergie", "418,4", "kJ"), row("Vitamin D", "0.002", "mg")])
        let normalized = LabelNormalizer.normalize(label)
        #expect(normalized.basis == .per100Milliliters)
        #expect(abs((normalized.nutrients[.energy] ?? 0) - 100) < 1e-9)
        // Converted to the canonical µg.
        #expect(abs((normalized.nutrients[.vitaminD] ?? 0) - 2) < 1e-9)
    }

    @Test func amountWithUnitInsideAndStatedSodiumWinsOverSalt() {
        let label = ScannedLabel(nutrients: [row("Protein", "4g", ""), row("Sodium", "0.2 g", ""), row("Salt", "1", "g"), row("Protein", "5", "g")])
        let normalized = LabelNormalizer.normalize(label)
        #expect(normalized.nutrients[.protein] == 4)
        #expect(abs((normalized.nutrients[.sodium] ?? 0) - 200) < 1e-9)
        #expect(normalized.basis == nil)
    }
}

struct NutritionPanelDetectorTests {
    @Test func recognisesPanels() {
        #expect(NutritionPanelDetector.isLikelyPanel(text: "Nutrition Facts Valeur nutritive Per 1 cup Calories 150 Fat / Lipides 0 g"))
        #expect(NutritionPanelDetector.isLikelyPanel(text: "Typical values per 100g: Energy 1966kJ, Fat 21g, Carbohydrate 62g"))
        #expect(!NutritionPanelDetector.isLikelyPanel(text: "Dole cocktail Made with real fruit juice 340 mL"))
    }
}

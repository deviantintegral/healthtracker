import Testing
import HealthCore

struct AmountRulesTests {
    private let cup = ServingSize(name: "1 cup (30 g)", grams: 30, kind: .serving)
    private let box = ServingSize(name: "1 box (500 g)", grams: 500, kind: .package)

    @Test func aPerServingLabelOffersGramsWithServingAndPackagePresets() {
        let rules = AmountRules(basis: .serving(cup), servings: [box])
        #expect(rules.units == [.grams])
        #expect(rules.presets == [
            AmountPreset(kind: .serving, amount: .grams(30)),
            AmountPreset(kind: .package, amount: .grams(500)),
        ])
        #expect(rules.defaultAmount(lastAmount: nil) == .grams(30))
        // 2 × 1 cup (30 g) is remembered as 60 g.
        #expect(rules.defaultAmount(lastAmount: .servings(2, servingName: cup.name)) == .grams(60))
        #expect(rules.isSameAmount(.servings(2, servingName: cup.name), .grams(60)))
        #expect(!rules.isSameAmount(.servings(2, servingName: cup.name), .grams(50)))
        // A last amount of a removed serving falls back to the label serving.
        #expect(rules.defaultAmount(lastAmount: .servings(1, servingName: "gone")) == .grams(30))
    }

    @Test func perHundredLabelsDefaultToHundred() {
        #expect(AmountRules(basis: .per100Grams, servings: []).defaultAmount(lastAmount: nil) == .grams(100))
        let milk = AmountRules(basis: .per100Milliliters, servings: [])
        #expect(milk.defaultAmount(lastAmount: nil) == .milliliters(100))
        #expect(milk.units == [.milliliters])
        #expect(milk.presets.isEmpty)
        // An unkinded size is named; a serving kind leads and becomes the default.
        let rice = AmountRules(basis: .per100Grams, servings: [
            ServingSize(name: "1 bowl (200 g)", grams: 200),
            ServingSize(name: "1 scoop (50 g)", grams: 50, kind: .serving),
        ])
        #expect(rice.presets.map(\.kind) == [.serving, .other("1 bowl (200 g)")])
        #expect(rice.defaultAmount(lastAmount: nil) == .grams(50))
    }

    @Test func aServingWithoutWeightStaysInServings() {
        let slice = ServingSize(name: "1 slice")
        let rules = AmountRules(basis: .serving(slice), servings: [])
        #expect(rules.units == [.serving("1 slice")])
        #expect(rules.presets.isEmpty)
        #expect(rules.defaultAmount(lastAmount: nil) == .servings(1, servingName: "1 slice"))
        #expect(rules.converted(.servings(2, servingName: "1 slice")) == .servings(2, servingName: "1 slice"))
        // A recipe without a cooked weight behaves the same.
        let recipe = AmountRules(basis: .serving(ServingSize(name: "1 serving")), servings: [])
        #expect(recipe.defaultAmount(lastAmount: nil) == .servings(1, servingName: "1 serving"))
    }

    @Test func aServingWithGramsAndMillilitersOffersBothAndDefaultsToGrams() {
        let drink = ServingSize(name: "1 cup (240 ml / 250 g)", grams: 250, milliliters: 240, kind: .serving)
        let rules = AmountRules(basis: .serving(drink), servings: [])
        #expect(rules.units == [.grams, .milliliters])
        #expect(rules.defaultAmount(lastAmount: nil) == .grams(250))
        #expect(rules.presets == [AmountPreset(kind: .serving, amount: .grams(250))])
        #expect(rules.converted(.servings(2, servingName: drink.name)) == .grams(500))
    }

    @Test func duplicatePresetsAreDropped() {
        let same = ServingSize(name: "1 pack (30 g)", grams: 30, kind: .package)
        let rules = AmountRules(basis: .serving(cup), servings: [same, ServingSize(name: "1 tin (30 g)", grams: 30)])
        #expect(rules.presets == [AmountPreset(kind: .serving, amount: .grams(30))])
    }

    @Test func unitsRoundTripAmounts() {
        for amount in [EntryAmount.grams(5), .milliliters(7), .servings(2, servingName: "1 slice")] {
            let (unit, quantity) = AmountUnit.values(for: amount)
            #expect(unit.amount(quantity) == amount)
        }
    }
}

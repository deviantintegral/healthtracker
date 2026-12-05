import Foundation
import Testing
@testable import HealthCore

/// When a recipe ingredient's stored amount no longer converts against its
/// food's current label, so the recipe keeps the ingredient's old values
/// and the Foods list flags it.
struct StaleIngredientTests {
    private let packet40g = LabelBasis.serving(ServingSize(name: "1 packet", grams: 40))
    private let packet = LabelBasis.serving(ServingSize(name: "1 packet"))

    @Test func aGramAmountGoesStaleWhenTheServingLosesItsWeight() {
        #expect(!StaleIngredients.isStale(.grams(80), basis: packet40g, servings: []))
        #expect(StaleIngredients.isStale(.grams(80), basis: packet, servings: []))
        // Another serving with a weight doesn't help a per-serving label
        // whose own serving has none.
        #expect(StaleIngredients.isStale(.grams(80), basis: packet, servings: [ServingSize(name: "1 cup", grams: 80)]))
    }

    @Test func aServingAmountGoesStaleWhenItsServingIsRenamedOrRemoved() {
        let cup = ServingSize(name: "1 cup", grams: 80)
        let amount = EntryAmount.servings(1, servingName: "1 cup")
        #expect(!StaleIngredients.isStale(amount, basis: .per100Grams, servings: [cup]))
        #expect(StaleIngredients.isStale(amount, basis: .per100Grams, servings: [ServingSize(name: "1 mug", grams: 80)]))
        #expect(StaleIngredients.isStale(amount, basis: .per100Grams, servings: []))
    }

    @Test func switchingBasisWithoutABridgingServingMakesAnAmountStale() {
        // A gram amount against a per-100 ml label, and a serving that only
        // states its weight.
        #expect(StaleIngredients.isStale(.grams(100), basis: .per100Milliliters, servings: []))
        let glass = EntryAmount.servings(1, servingName: "1 glass")
        #expect(StaleIngredients.isStale(glass, basis: .per100Milliliters, servings: [ServingSize(name: "1 glass", grams: 250)]))
        #expect(!StaleIngredients.isStale(glass, basis: .per100Milliliters, servings: [ServingSize(name: "1 glass", grams: 250, milliliters: 250)]))
    }

    @Test func aDeletedFoodIsNeverStale() {
        // It keeps its snapshot on purpose.
        #expect(!StaleIngredients.isStale(.grams(80), basis: nil, servings: []))
    }
}

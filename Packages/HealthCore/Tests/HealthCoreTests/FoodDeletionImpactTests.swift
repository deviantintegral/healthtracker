import Testing
@testable import HealthCore

struct FoodDeletionImpactTests {
    typealias Use = FoodDeletionImpact<String>.Use

    @Test func anUnusedFoodNeedsNoConfirmation() {
        let impact = FoodDeletionImpact(uses: [Use(food: "oats", recipes: [], loggedCount: 0)])
        #expect(!impact.needsConfirmation)
        #expect(impact.recipeCount == 0)
        #expect(impact.loggedCount == 0)
        #expect(impact.foodCount == 1)
    }

    @Test func aFoodInARecipeOrLoggedNeedsConfirmation() {
        let inRecipe = FoodDeletionImpact(uses: [Use(food: "oats", recipes: ["porridge", "granola"], loggedCount: 0)])
        #expect(inRecipe.needsConfirmation)
        #expect(inRecipe.recipeCount == 2)
        #expect(inRecipe.loggedCount == 0)

        let logged = FoodDeletionImpact(uses: [Use(food: "oats", recipes: [], loggedCount: 14)])
        #expect(logged.needsConfirmation)
        #expect(logged.recipeCount == 0)
        #expect(logged.loggedCount == 14)
    }

    @Test func aRecipeDeletedWithItsIngredientDoesNotCount() {
        // Deleting porridge and the oats in it: only granola is affected.
        let impact = FoodDeletionImpact(uses: [
            Use(food: "oats", recipes: ["porridge", "granola"], loggedCount: 0),
            Use(food: "porridge", recipes: [], loggedCount: 0),
        ])
        #expect(impact.recipeCount == 1)
        #expect(impact.needsConfirmation)

        // Deleting a recipe and its only ingredient asks nothing.
        let alone = FoodDeletionImpact(uses: [
            Use(food: "oats", recipes: ["porridge"], loggedCount: 0),
            Use(food: "porridge", recipes: [], loggedCount: 0),
        ])
        #expect(alone.recipeCount == 0)
        #expect(!alone.needsConfirmation)
        #expect(alone.foodCount == 2)
    }

    @Test func severalFoodsCountDistinctRecipesAndSumTheirLogs() {
        let impact = FoodDeletionImpact(uses: [
            Use(food: "oats", recipes: ["porridge", "granola"], loggedCount: 3),
            Use(food: "milk", recipes: ["porridge", "latte"], loggedCount: 5),
            Use(food: "salt", recipes: [], loggedCount: 0),
        ])
        #expect(impact.recipeCount == 3)
        #expect(impact.loggedCount == 8)
        #expect(impact.foodCount == 3)
        #expect(impact.needsConfirmation)
    }
}

import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Ingredient drafts made from a meal's logged entries, and saving them as
/// a recipe through `RecipeStore`.
@MainActor
struct MealRecipeDraftTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
        context = ModelContext(container)
    }

    private func lentils() -> Food {
        Food(
            name: "Lentils, cooked",
            labelBasis: .serving(ServingSize(name: "1 cup", grams: 200)),
            nutrients: NutrientValues([.energy: 230, .protein: 18])
        )
    }

    private func rice() -> Food {
        Food(
            name: "Rice",
            labelBasis: .per100Grams,
            nutrients: NutrientValues([.energy: 130, .protein: 2.7])
        )
    }

    /// Logs `food` at `amount` into `meal`, `seconds` after the reference date.
    @discardableResult
    private func log(_ food: Food, _ amount: EntryAmount, into meal: Meal, at seconds: TimeInterval) throws -> FoodEntry {
        let entry = try FoodEntry.make(food: food, amount: amount)
        context.insert(entry)
        entry.meal = meal
        entry.createdAt = Date(timeIntervalSinceReferenceDate: seconds)
        return entry
    }

    @Test func draftsFollowTheEntriesAndSurviveADeletedFood() throws {
        let lentils = lentils(), rice = rice()
        let meal = Meal(mealType: .lunch)
        context.insert(lentils)
        context.insert(rice)
        context.insert(meal)
        // Logged out of order, to check the sort; lentils twice.
        let second = try log(rice, .grams(150), into: meal, at: 20)
        let first = try log(lentils, .servings(1.5, servingName: "1 cup"), into: meal, at: 10)
        let third = try log(lentils, .servings(1, servingName: "1 cup"), into: meal, at: 30)
        try context.save()

        let drafts = RecipeIngredientDraft.drafts(from: [second, third, first])
        #expect(drafts.count == 3)
        #expect(drafts.map { $0.food?.name } == ["Lentils, cooked", "Rice", "Lentils, cooked"])
        #expect(drafts.map(\.amount) == [
            .servings(1.5, servingName: "1 cup"), .grams(150), .servings(1, servingName: "1 cup"),
        ])
        #expect(drafts.allSatisfy { !$0.isDeleted })
        // Only the entries given are mapped.
        #expect(RecipeIngredientDraft.drafts(from: [third, second]).map(\.amount) == [.grams(150), .servings(1, servingName: "1 cup")])

        // A deleted food: the draft keeps what the entry logged, not the
        // food's later label (the food is edited, then deleted).
        lentils.nutrients = NutrientValues([.energy: 999])
        RecipeStore.delete([lentils], in: context)
        try context.save()
        let after = RecipeIngredientDraft.drafts(from: [first, second])
        #expect(after[0].isDeleted)
        #expect(after[0].food == nil)
        #expect(after[0].snapshot.name == "Lentils, cooked")
        #expect(after[0].snapshot.nutrients[.energy] == 230)
        #expect(after[0].snapshot.basis == .serving(ServingSize(name: "1 cup", grams: 200)))
        #expect(after[0].amount == .servings(1.5, servingName: "1 cup"))
        #expect(!after[1].isDeleted)

        // Saving the drafts makes a recipe; the meal's entries don't change.
        let recipe = try RecipeStore.save(
            nil, name: "Lunch bowl", servings: 2, cookedWeightGrams: nil, photo: nil, rating: nil,
            ingredients: after, in: context
        )
        try context.save()
        let rows = recipe.sortedIngredients
        #expect(rows.count == 2)
        #expect(rows[0].food == nil)
        #expect(rows[0].snapshot.name == "Lentils, cooked")
        #expect(rows[0].snapshot.nutrients[.energy] == 230)
        #expect(rows[1].food?.name == "Rice")
        #expect(meal.entries?.count == 3)
        #expect(first.amount == .servings(1.5, servingName: "1 cup"))
        #expect(first.labelNutrients[.energy] == 230)
    }

    @Test func aLoggedRecipePortionBecomesAnIngredientWithTheRecipeAsItsFood() throws {
        let rice = rice()
        context.insert(rice)
        let recipe = try RecipeStore.save(
            nil, name: "Rice pot", servings: 2, cookedWeightGrams: nil, photo: nil, rating: nil,
            ingredients: [RecipeIngredientDraft(food: rice, amount: .grams(200))], in: context
        )
        let meal = Meal(mealType: .dinner)
        context.insert(meal)
        let entry = try log(recipe, .servings(1, servingName: RecipeCalculator.servingName), into: meal, at: 1)
        try context.save()

        let draft = RecipeIngredientDraft(entry: entry)
        #expect(draft.food?.persistentModelID == recipe.persistentModelID)
        #expect(draft.liveFood?.isRecipe == true)
        #expect(draft.amount == .servings(1, servingName: RecipeCalculator.servingName))
    }
}

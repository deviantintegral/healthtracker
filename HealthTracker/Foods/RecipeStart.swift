import Foundation
import HealthCore
import HealthStore
import LabelScanning

/// What the recipe editor starts with when a logged meal, or some of its
/// foods, becomes a recipe (Save as Recipe…). Nothing is saved until Save;
/// the meal itself never changes.
struct RecipeStart: Identifiable {
    let id = UUID()
    /// The meal's note, else its type and date (`MealRecipeName`). The
    /// on-device name suggestion replaces it only while it is unchanged.
    let name: String
    /// A meal is one portion.
    let servings: Double = 1
    /// One ingredient per entry, in logged order, as logged. A deleted
    /// food's entry keeps its logged label and shows as "(deleted)".
    let ingredients: [RecipeIngredientDraft]
    /// The ingredients' names, for the name suggestion.
    let foodNames: [String]

    /// - Parameter entries: the meal's entries to use, all of them for the
    ///   whole meal.
    init(meal: Meal, entries: [FoodEntry]) {
        name = MealRecipeName.defaultName(note: meal.note, mealType: meal.mealType, date: meal.timestamp, timeZone: meal.timeZone)
        ingredients = RecipeIngredientDraft.drafts(from: entries)
        foodNames = ingredients.map(\.label.name)
    }

    /// The on-device model's name for the dish, cleaned, or `nil` (no
    /// Apple Intelligence, a failure, a timeout or an unusable answer).
    /// Never Private Cloud Compute: `RecipeNamer` uses only the on-device
    /// tier.
    @MainActor
    func suggestedName() async -> String? {
        await RecipeNamer.suggestName(for: foodNames, models: LabelScanService.scanModels())
    }
}

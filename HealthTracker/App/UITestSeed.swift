import Foundation
import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Sample data and appearance for UI tests and their screenshots. Honoured
/// only together with `AppStore.uiTestingArgument` (an in-memory store).
enum UITestSeed {
    /// `-seed-quick-logging YES`: everyday foods, yesterday's breakfast and
    /// lunch, and one favourite.
    static let quickLoggingArgument = "-seed-quick-logging"
    /// `-ui-appearance dark` (or `light`) forces the colour scheme.
    static let appearanceKey = "ui-appearance"

    static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains(AppStore.uiTestingArgument)
    }

    /// The forced colour scheme, or `nil` to follow the system.
    static var colorScheme: ColorScheme? {
        guard isUITesting else { return nil }
        switch UserDefaults.standard.string(forKey: appearanceKey) {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }

    /// `-seed-recipes YES`: foods to cook with, a lentil soup logged for
    /// yesterday's dinner, and a spice mix whose cumin was deleted.
    static let recipesArgument = "-seed-recipes"

    @MainActor
    static func seedIfRequested(_ container: ModelContainer) {
        let arguments = ProcessInfo.processInfo.arguments
        guard isUITesting else { return }
        if arguments.contains(recipesArgument) {
            seedRecipes(container.mainContext)
        }
        guard arguments.contains(quickLoggingArgument) else { return }
        let context = container.mainContext

        func food(_ name: String, serving: String, grams: Double? = nil, milliliters: Double? = nil, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams, milliliters: milliliters)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return food
        }

        let oats = food("Rolled oats", serving: "½ cup (40 g)", grams: 40, [.energy: 150, .protein: 5, .totalCarbohydrate: 27, .totalFat: 2.5])
        let yogurt = food("Greek yogurt, plain 2%", serving: "¾ cup (175 g)", grams: 175, [.energy: 146, .protein: 17, .totalCarbohydrate: 7, .totalFat: 3.5])
        let banana = food("Banana", serving: "1 medium (118 g)", grams: 118, [.energy: 105, .protein: 1.3, .totalCarbohydrate: 27, .totalFat: 0.4])
        let bread = food("Whole wheat bread", serving: "1 slice (35 g)", grams: 35, [.energy: 90, .protein: 4, .totalCarbohydrate: 16, .totalFat: 1.2])
        let peanutButter = food("Natural peanut butter", serving: "2 tbsp (32 g)", grams: 32, [.energy: 190, .protein: 8, .totalCarbohydrate: 6, .totalFat: 16])
        let coffee = food("Coffee with 2% milk", serving: "1 mug (300 ml)", milliliters: 300, [.energy: 45, .protein: 3, .totalCarbohydrate: 4, .totalFat: 1.5])
        _ = food("Apple", serving: "1 medium (182 g)", grams: 182, [.energy: 95, .totalCarbohydrate: 25, .totalFat: 0.3])
        yogurt.isFavorite = true

        let yesterday = LoggedDay.today.adding(days: -1).start(in: .current)
        func meal(_ type: MealType, hour: Double, _ items: [(Food, EntryAmount)]) {
            let meal = Meal(timestamp: yesterday.addingTimeInterval(hour * 3600), timeZone: .current, mealType: type)
            context.insert(meal)
            for (index, (food, amount)) in items.enumerated() {
                guard let entry = try? FoodEntry.make(food: food, amount: amount) else { continue }
                context.insert(entry)
                entry.meal = meal
                entry.createdAt = meal.timestamp.addingTimeInterval(Double(index) * 60)
            }
        }
        meal(.breakfast, hour: 7.75, [
            (oats, .servings(1, servingName: "½ cup (40 g)")),
            (yogurt, .servings(1, servingName: "¾ cup (175 g)")),
            (banana, .servings(1, servingName: "1 medium (118 g)")),
        ])
        meal(.lunch, hour: 12.5, [
            (bread, .servings(2, servingName: "1 slice (35 g)")),
            (peanutButter, .servings(1, servingName: "2 tbsp (32 g)")),
            (coffee, .servings(1, servingName: "1 mug (300 ml)")),
        ])
        try? context.save()
    }

    /// Recipes are saved through `RecipeStore`, as the app saves them.
    @MainActor
    private static func seedRecipes(_ context: ModelContext) {
        func food(_ name: String, serving: String, grams: Double, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return food
        }
        func ingredient(_ food: Food, _ count: Double = 1) -> RecipeIngredientDraft {
            guard case .serving(let serving) = food.labelBasis else { return RecipeIngredientDraft(food: food, amount: .grams(100 * count)) }
            return RecipeIngredientDraft(food: food, amount: .servings(count, servingName: serving.name))
        }

        let lentils = food("Lentils, cooked", serving: "1 cup (200 g)", grams: 200, [.energy: 230, .protein: 18, .totalCarbohydrate: 40, .dietaryFiber: 15.6, .totalFat: 0.8])
        // The tomatoes' label doesn't state fat, so recipes with them show
        // fat as incomplete.
        let tomatoes = food("Crushed tomatoes", serving: "½ cup (125 g)", grams: 125, [.energy: 50, .protein: 2, .totalCarbohydrate: 10, .dietaryFiber: 2])
        _ = food("Spaghetti, cooked", serving: "1 cup (140 g)", grams: 140, [.energy: 220, .protein: 8, .totalCarbohydrate: 43, .dietaryFiber: 2.5, .totalFat: 1.3])
        let oil = food("Olive oil", serving: "1 tbsp (14 g)", grams: 14, [.energy: 120, .totalFat: 14])
        let chili = food("Chili powder", serving: "1 tsp (2.7 g)", grams: 2.7, [.energy: 8, .totalCarbohydrate: 1.4, .dietaryFiber: 0.9, .totalFat: 0.4])
        let cumin = food("Ground cumin", serving: "1 tsp (2 g)", grams: 2, [.energy: 8, .totalCarbohydrate: 0.9, .totalFat: 0.5])

        let soup = try? RecipeStore.save(
            nil, name: "Tomato lentil soup", servings: 3, cookedWeightGrams: 900,
            ingredients: [ingredient(lentils), ingredient(tomatoes, 2), ingredient(oil)], in: context
        )
        _ = try? RecipeStore.save(
            nil, name: "Taco seasoning", servings: 6, cookedWeightGrams: nil,
            ingredients: [ingredient(chili, 2), ingredient(cumin)], in: context
        )
        // The seasoning keeps the cumin as a deleted ingredient.
        RecipeStore.delete([cumin], in: context)

        if let soup, let entry = try? FoodEntry.make(food: soup, amount: .servings(1, servingName: RecipeCalculator.servingName)) {
            let yesterday = LoggedDay.today.adding(days: -1).start(in: .current)
            let dinner = Meal(timestamp: yesterday.addingTimeInterval(18.5 * 3600), timeZone: .current, mealType: .dinner)
            context.insert(dinner)
            context.insert(entry)
            entry.meal = dinner
            entry.createdAt = dinner.timestamp
        }
        try? context.save()
    }
}

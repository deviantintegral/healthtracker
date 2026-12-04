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

    @MainActor
    static func seedIfRequested(_ container: ModelContainer) {
        let arguments = ProcessInfo.processInfo.arguments
        guard isUITesting, arguments.contains(quickLoggingArgument) else { return }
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
}

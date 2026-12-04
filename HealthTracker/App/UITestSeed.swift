import Foundation
import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Sample data and appearance for UI tests and their screenshots. Honoured
/// only together with `AppStore.uiTestingArgument` (an in-memory store).
enum UITestSeed {
    /// `-seed-duplicate-foods YES`: a library with likely duplicates. A
    /// hand-typed Dole juice that the stubbed scan matches, two Greek
    /// yogurts to merge (each logged once today), and a 2,000 kcal goal.
    static let duplicateFoodsArgument = "-seed-duplicate-foods"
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
        guard isUITesting, arguments.contains(duplicateFoodsArgument) else { return }
        seedDuplicateFoods(in: container.mainContext)
    }

    @MainActor
    private static func seedDuplicateFoods(in context: ModelContext) {
        func food(_ name: String, brand: String? = nil, basis: LabelBasis, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(name: name, brand: brand, labelBasis: basis, nutrients: NutrientValues(nutrients))
            context.insert(food)
            return food
        }

        // Typed in by hand from the can, per 100 ml and without a brand. The
        // stubbed scan reads the same product per can, with the brand.
        let juice = food("Dole Pineapple Passion Mango Cocktail", basis: .per100Milliliters, [
            .energy: 44, .totalFat: 0, .totalCarbohydrate: 10.3, .totalSugars: 9.7, .protein: 0.1, .sodium: 3,
        ])
        let cheerios = food("Cheerios", brand: "General Mills", basis: .serving(ServingSize(name: "1 cup (27 g)", grams: 27)), [
            .energy: 100, .totalFat: 2, .totalCarbohydrate: 20, .totalSugars: 1, .protein: 3, .sodium: 140,
        ])
        _ = food("Honey Nut Cheerios", brand: "General Mills", basis: .serving(ServingSize(name: "¾ cup (29 g)", grams: 29)), [
            .energy: 110, .totalFat: 1.5, .totalCarbohydrate: 23, .totalSugars: 9, .protein: 2, .sodium: 150,
        ])
        // The same yogurt entered twice: once from the tub's label, once
        // per 100 g from a nutrition website.
        let plain = food("Plain Greek Yogurt", brand: "Oikos", basis: .serving(ServingSize(name: "¾ cup (175 g)", grams: 175)), [
            .energy: 130, .totalFat: 0, .totalCarbohydrate: 7, .totalSugars: 6, .protein: 23, .sodium: 65,
        ])
        let zero = food("Greek yogurt, plain 0%", basis: .per100Grams, [
            .energy: 59, .totalFat: 0.4, .totalCarbohydrate: 3.6, .totalSugars: 3.2, .protein: 10.3, .sodium: 36,
        ])

        let today = LoggedDay.today.start(in: .current)
        func meal(_ type: MealType, hour: Double, day: Date, _ items: [(Food, EntryAmount)]) {
            let meal = Meal(timestamp: day.addingTimeInterval(hour * 3600), timeZone: .current, mealType: type)
            context.insert(meal)
            for (index, (food, amount)) in items.enumerated() {
                guard let entry = try? FoodEntry.make(food: food, amount: amount) else { continue }
                context.insert(entry)
                entry.meal = meal
                entry.createdAt = meal.timestamp.addingTimeInterval(Double(index) * 60)
            }
        }
        // Today: 100 + 130 + 103 kcal, so 1,667 kcal of the 2,000 kcal goal
        // remain. The juice was yesterday's lunch.
        meal(.breakfast, hour: 7.5, day: today, [
            (cheerios, .servings(1, servingName: "1 cup (27 g)")),
            (plain, .servings(1, servingName: "¾ cup (175 g)")),
        ])
        meal(.snack, hour: 15, day: today, [(zero, .grams(175))])
        meal(.lunch, hour: 12.5, day: LoggedDay.today.adding(days: -1).start(in: .current), [(juice, .milliliters(340))])
        _ = try? CalorieGoal.set(kilocalories: 2000, from: .today, in: context)
        try? context.save()
    }
}

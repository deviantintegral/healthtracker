import Foundation
import HealthCore
import HealthStore
import SwiftData

/// Three weeks of realistic meals, weights, a goal and Active Energy, for UI
/// tests and their screenshots (`-ui-testing -seed-sample-data YES`).
/// The same data every launch, relative to today.
enum SampleData {
    private struct Item {
        let name: String
        let brand: String?
        let basis: LabelBasis
        let nutrients: [Nutrient: Double]
    }

    private static let foods: [Item] = [
        Item(name: "Large Flake Oats", brand: "Quaker", basis: .serving(ServingSize(name: "½ cup", grams: 40)),
             nutrients: [.energy: 150, .totalFat: 3, .totalCarbohydrate: 27, .dietaryFiber: 4, .protein: 5, .sodium: 0, .iron: 1.7]),
        Item(name: "Milk, 2%", brand: "Natrel", basis: .per100Milliliters,
             nutrients: [.energy: 50, .totalFat: 2, .totalCarbohydrate: 5, .totalSugars: 5, .protein: 3.4, .calcium: 120]),
        Item(name: "Banana", brand: nil, basis: .serving(ServingSize(name: "1 medium", grams: 118)),
             nutrients: [.energy: 105, .totalCarbohydrate: 27, .dietaryFiber: 3.1, .totalSugars: 14, .protein: 1.3, .potassium: 422]),
        Item(name: "Greek Yogurt, Plain", brand: "Oikos", basis: .serving(ServingSize(name: "¾ cup", grams: 175)),
             nutrients: [.energy: 130, .totalFat: 0, .totalCarbohydrate: 7, .protein: 20, .calcium: 200, .sodium: 65]),
        Item(name: "Sourdough Bread", brand: "Ace Bakery", basis: .serving(ServingSize(name: "1 slice", grams: 50)),
             nutrients: [.energy: 130, .totalFat: 0.5, .totalCarbohydrate: 26, .protein: 5, .sodium: 290]),
        Item(name: "Chicken Breast, Grilled", brand: nil, basis: .per100Grams,
             nutrients: [.energy: 165, .totalFat: 3.6, .protein: 31, .cholesterol: 85, .sodium: 74]),
        Item(name: "Brown Rice, Cooked", brand: nil, basis: .per100Grams,
             nutrients: [.energy: 123, .totalFat: 1, .totalCarbohydrate: 26, .dietaryFiber: 1.6, .protein: 2.7]),
        Item(name: "Broccoli, Steamed", brand: nil, basis: .per100Grams,
             nutrients: [.energy: 35, .totalCarbohydrate: 7, .dietaryFiber: 3.3, .protein: 2.4, .vitaminC: 65]),
        Item(name: "Almonds", brand: "Blue Diamond", basis: .serving(ServingSize(name: "¼ cup", grams: 28)),
             nutrients: [.energy: 170, .totalFat: 15, .saturatedFat: 1, .totalCarbohydrate: 6, .protein: 6, .calcium: 80]),
        Item(name: "Old Cheddar", brand: "Balderson", basis: .serving(ServingSize(name: "1 slice", grams: 30)),
             nutrients: [.energy: 120, .totalFat: 10, .saturatedFat: 6, .protein: 7, .sodium: 190, .calcium: 210]),
    ]

    /// Inserts the sample data and saves. Does nothing if the store already
    /// holds foods.
    @MainActor
    static func insert(into context: ModelContext, now: Date = .now, timeZone: TimeZone = .current) {
        guard (try? context.fetchCount(FetchDescriptor<Food>())) == 0 else { return }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.startOfDay(for: now)

        let stored = foods.map { item in
            Food(name: item.name, brand: item.brand, labelBasis: item.basis, nutrients: NutrientValues(item.nutrients))
        }
        for food in stored { context.insert(food) }
        func food(_ name: String) -> Food { stored.first { $0.name == name }! }

        let days = 21
        for offset in stride(from: days - 1, through: 1, by: -1) {
            let day = calendar.date(byAdding: .day, value: -offset, to: today)!
            func at(_ hour: Int, _ minute: Int) -> Date {
                calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
            }
            log(at: at(7, 30 + offset % 3 * 5), .breakfast, [
                (food("Large Flake Oats"), .servings(offset % 2 == 0 ? 1 : 1.5, servingName: "½ cup")),
                (food("Milk, 2%"), .milliliters(250)),
                (food("Banana"), .servings(1, servingName: "1 medium")),
            ], in: context)
            log(at: at(12, 15), .lunch, [
                (food("Sourdough Bread"), .servings(2, servingName: "1 slice")),
                (food("Old Cheddar"), .servings(1, servingName: "1 slice")),
                (food("Greek Yogurt, Plain"), .servings(1, servingName: "¾ cup")),
            ], in: context)
            log(at: at(18, 45), .dinner, [
                (food("Chicken Breast, Grilled"), .grams(Double(140 + offset % 4 * 15))),
                (food("Brown Rice, Cooked"), .grams(180)),
                (food("Broccoli, Steamed"), .grams(120)),
            ], in: context)
            if offset % 3 == 0 {
                log(at: at(15, 30), .snack, [(food("Almonds"), .servings(1, servingName: "¼ cup"))], in: context)
            }
            if offset % 2 == 1 {
                // A slow, slightly noisy downward trend.
                let kilograms = 74.6 - Double(days - offset) * 0.08 + Double(offset % 3) * 0.15
                context.insert(WeightEntry(timestamp: at(6, 50), kilograms: (kilograms * 10).rounded() / 10))
            }
            let loggedDay = LoggedDay(date: day, timeZone: timeZone)
            _ = try? DailyActivityStore.upsert(day: loggedDay, timeZone: timeZone, activeKilocalories: Double(320 + offset * 37 % 260), in: context)
        }
        let goalDay = LoggedDay(date: calendar.date(byAdding: .day, value: -days, to: today)!, timeZone: timeZone)
        _ = try? CalorieGoal.set(kilocalories: 2100, from: goalDay, timeZone: timeZone, in: context)
        try? context.save()
    }

    @MainActor
    private static func log(at time: Date, _ type: MealType, _ items: [(Food, EntryAmount)], in context: ModelContext) {
        let meal = Meal(timestamp: time, mealType: type)
        context.insert(meal)
        for (index, (food, amount)) in items.enumerated() {
            guard let entry = try? FoodEntry.make(food: food, amount: amount) else { continue }
            entry.createdAt = time.addingTimeInterval(Double(index))
            context.insert(entry)
            entry.meal = meal
        }
    }
}

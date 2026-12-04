import Foundation
import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Launch options UI tests use for screenshots. Each is honoured only
/// together with `AppStore.uiTestingArgument`, which also gives an
/// in-memory store, so none of this can touch real data or show in normal
/// use.
enum UITestLaunchOptions {
    /// `-seed-trends YES`: fills the store with about seven months of
    /// realistic weigh-ins, meals, goals and Active Energy.
    static let seedTrendsArgument = "-seed-trends"
    /// `-ui-appearance light|dark`: forces the colour scheme.
    static let appearanceArgument = "-ui-appearance"

    static func colorScheme(arguments: [String] = ProcessInfo.processInfo.arguments) -> ColorScheme? {
        guard arguments.contains(AppStore.uiTestingArgument),
              let index = arguments.firstIndex(of: appearanceArgument),
              index + 1 < arguments.count
        else { return nil }
        switch arguments[index + 1] {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }

    @MainActor
    static func seedIfRequested(_ container: ModelContainer, arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(AppStore.uiTestingArgument), arguments.contains(seedTrendsArgument) else { return }
        do {
            try TrendsSampleData.seed(into: container.mainContext)
        } catch {
            fatalError("Could not seed UI test data: \(error)")
        }
    }
}

/// About seven months of a person losing weight slowly: weigh-ins drifting
/// from 84 to 79 kg with day-to-day noise and missed days, three or four
/// meals a day of ordinary foods, a goal lowered from 2,000 to 1,800 kcal
/// partway through, and 250–650 kcal of Active Energy. A few days are left
/// unlogged, and today has only breakfast and lunch so far. A fixed
/// pseudo-random sequence keeps screenshots stable from run to run.
private enum TrendsSampleData {
    private typealias Plate = [(SampleFood, Double)]

    private static let days = 213

    @MainActor
    static func seed(into context: ModelContext) throws {
        var random = SeededRandom(seed: 2026)
        let timeZone = TimeZone.current
        let today = LoggedDay(date: .now, timeZone: timeZone)
        let first = today.adding(days: -days)

        let foods = SampleFood.allCases.map { sample in
            let food = Food(name: sample.name, labelBasis: .per100Grams, nutrients: NutrientValues(sample.per100Grams))
            context.insert(food)
            return (sample, food)
        }
        let food = Dictionary(uniqueKeysWithValues: foods)

        try CalorieGoal.set(kilocalories: 2000, from: first, timeZone: timeZone, in: context)
        try CalorieGoal.set(kilocalories: 1800, from: today.adding(days: -90), timeZone: timeZone, in: context)

        for offset in 0...days {
            let day = first.adding(days: offset)
            let isToday = day == today
            let start = day.start(in: timeZone)

            // Weigh-ins on about three days in four, before breakfast.
            if isToday || random.next() < 0.75 {
                let progress = Double(offset) / Double(days)
                let kilograms = 84 - 5 * progress + 0.35 * sin(Double(offset) / 3) + random.next(in: -0.5...0.5)
                context.insert(WeightEntry(timestamp: start.addingTimeInterval(6.75 * 3600), kilograms: (kilograms * 10).rounded() / 10))
            }

            try DailyActivityStore.upsert(
                day: day,
                timeZone: timeZone,
                activeKilocalories: isToday ? 180 : random.next(in: 250...650).rounded(),
                in: context
            )

            // A few days with nothing logged.
            if !isToday && random.next() < 0.05 { continue }

            let breakfast: Plate = random.next() < 0.6
                ? [(.oats, 80), (.blueberries, 100), (.greekYogurt, 150)]
                : [(.wholeWheatToast, 70), (.peanutButter, 32), (.banana, 120)]
            let lunch: Plate = random.next() < 0.5
                ? [(.chickenBreast, 150), (.saladWithVinaigrette, 200), (.wholeWheatToast, 40)]
                : [(.lentilSoup, 400), (.wholeWheatToast, 70)]
            var meals: [(hour: Double, plate: Plate)] = [(7.5, breakfast), (12.5, lunch)]
            if !isToday {
                // About one dinner in seven is pizza, usually enough to go
                // over budget.
                let dinner: Plate
                switch random.next() {
                case ..<0.15: dinner = [(.pizza, 450), (.saladWithVinaigrette, 100)]
                case ..<0.6: dinner = [(.salmon, 170), (.jasmineRice, 220), (.saladWithVinaigrette, 100)]
                default: dinner = [(.chickenBreast, 160), (.jasmineRice, 200), (.roastedBroccoli, 150)]
                }
                meals.append((18.5, dinner))
                if random.next() < 0.6 {
                    // The apple is rare: its label lists no protein or fat.
                    let snack: Plate = random.next() < 0.05 ? [(.apple, 180)] : [(.greekYogurt, 170), (.almonds, 25)]
                    meals.append((15.5, snack))
                }
                if random.next() < 0.1 {
                    meals.append((20.5, [(.iceCream, 150)]))
                }
            }

            for meal in meals {
                let record = Meal(timestamp: start.addingTimeInterval(meal.hour * 3600), timeZone: timeZone)
                context.insert(record)
                for (sample, grams) in meal.plate {
                    let entry = try FoodEntry.make(food: food[sample]!, amount: .grams((grams * random.next(in: 0.85...1.2)).rounded()))
                    context.insert(entry)
                    entry.meal = record
                }
            }
        }
        try context.save()
    }
}

/// Common foods with approximate label values per 100 g.
private enum SampleFood: CaseIterable, Hashable {
    case oats, blueberries, greekYogurt, wholeWheatToast, peanutButter, banana
    case chickenBreast, saladWithVinaigrette, lentilSoup, salmon, jasmineRice, roastedBroccoli
    case apple, almonds, pizza, iceCream

    var name: String {
        switch self {
        case .oats: "Large Flake Oats"
        case .blueberries: "Wild Blueberries"
        case .greekYogurt: "Plain Greek Yogurt 2%"
        case .wholeWheatToast: "Whole Wheat Bread"
        case .peanutButter: "Natural Peanut Butter"
        case .banana: "Banana"
        case .chickenBreast: "Grilled Chicken Breast"
        case .saladWithVinaigrette: "Garden Salad with Vinaigrette"
        case .lentilSoup: "Hearty Lentil Soup"
        case .salmon: "Baked Atlantic Salmon"
        case .jasmineRice: "Steamed Jasmine Rice"
        case .roastedBroccoli: "Roasted Broccoli"
        case .apple: "Gala Apple"
        case .almonds: "Roasted Almonds"
        case .pizza: "Margherita Pizza"
        case .iceCream: "Vanilla Ice Cream"
        }
    }

    var per100Grams: [Nutrient: Double] {
        switch self {
        case .oats: [.energy: 379, .protein: 13.2, .totalCarbohydrate: 67.7, .totalFat: 6.5, .dietaryFiber: 10.1]
        case .blueberries: [.energy: 57, .protein: 0.7, .totalCarbohydrate: 14.5, .totalFat: 0.3]
        case .greekYogurt: [.energy: 73, .protein: 9.9, .totalCarbohydrate: 3.9, .totalFat: 2]
        case .wholeWheatToast: [.energy: 247, .protein: 13, .totalCarbohydrate: 41, .totalFat: 3.4]
        case .peanutButter: [.energy: 588, .protein: 25, .totalCarbohydrate: 20, .totalFat: 50]
        case .banana: [.energy: 89, .protein: 1.1, .totalCarbohydrate: 22.8, .totalFat: 0.3]
        case .chickenBreast: [.energy: 165, .protein: 31, .totalCarbohydrate: 0, .totalFat: 3.6]
        case .saladWithVinaigrette: [.energy: 90, .protein: 1.5, .totalCarbohydrate: 6, .totalFat: 7]
        case .lentilSoup: [.energy: 66, .protein: 4.2, .totalCarbohydrate: 10, .totalFat: 1.1]
        case .salmon: [.energy: 206, .protein: 22, .totalCarbohydrate: 0, .totalFat: 12.4]
        case .jasmineRice: [.energy: 129, .protein: 2.7, .totalCarbohydrate: 28, .totalFat: 0.3]
        case .roastedBroccoli: [.energy: 55, .protein: 3.7, .totalCarbohydrate: 7, .totalFat: 2.1]
        // The apple's label lists no protein or fat, so days with one show
        // the incomplete-data marker.
        case .apple: [.energy: 52, .totalCarbohydrate: 14]
        case .almonds: [.energy: 598, .protein: 21, .totalCarbohydrate: 21, .totalFat: 52]
        case .pizza: [.energy: 266, .protein: 11, .totalCarbohydrate: 33, .totalFat: 10]
        case .iceCream: [.energy: 207, .protein: 3.5, .totalCarbohydrate: 24, .totalFat: 11]
        }
    }
}

/// SplitMix64: a small, fixed pseudo-random sequence.
private struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// A value in 0..<1.
    mutating func next() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }

    mutating func next(in range: ClosedRange<Double>) -> Double {
        range.lowerBound + next() * (range.upperBound - range.lowerBound)
    }
}

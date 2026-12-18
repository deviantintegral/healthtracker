import Foundation
import HealthCore
import HealthStore
import SwiftData

/// The weight goal screens' sample data. Like the rest of `UITestSeed`, it
/// is honoured only together with `AppStore.uiTestingArgument`, which also
/// gives an in-memory store, so it can't touch real data. Every date is
/// relative to today, so the learned maintenance and the projection stay
/// the same from run to run.
extension UITestSeed {
    /// `-seed-weight-goal <variant>`. Every variant but `sparse` has about
    /// six weeks of meals (every ninth day unlogged, so at least 21 of the
    /// last 28 days count), weigh-ins on five days in seven trending from
    /// 82 to 79 kg, Active Energy and a profile (a 35-year-old woman,
    /// 165 cm).
    static let seedWeightGoalKey = "seed-weight-goal"

    enum WeightGoalVariant: String {
        /// A 75 kg goal with a target date 120 days out, and a 2,000 kcal
        /// Daily Goal: Settings recommends a daily goal.
        case full
        /// As `full`, with no weight goal yet.
        case noGoal
        /// As `full`, with no target date and a 1,800 kcal Daily Goal: Settings
        /// projects when the goal is reached.
        case noDate
        /// As `noDate`, with a 1,100 kcal Daily Goal, below the floor.
        case lowGoal
        /// A goal of 80 kg, which the trend (about 79 kg) has passed, and a
        /// 2,000 kcal Daily Goal: Goal Reached.
        case reached
        /// No profile and almost no data: one weigh-in two days ago and
        /// yesterday's lunch, with a 75 kg goal and a target date. Nothing
        /// can be estimated.
        case sparse
        /// As `full`, with a 74 kg goal 45 days out: the recommendation is
        /// under the floor and too fast, and a later target date clears it.
        case steep
        /// As `full`, with a 70 kg goal 30 days out: no daily goal above
        /// zero reaches it, so there is no recommendation, only a later date.
        case outOfReach
        /// For the welcome: only an Apple Health weigh-in yesterday morning
        /// (84.2 kg), as if Health had just been connected. No goals, no
        /// profile.
        case healthWeighIn
        /// As `healthWeighIn`, with a profile (born 1988, female, 172 cm), so
        /// the welcome's Weight Goal page can recommend a daily goal.
        case healthWeighInWithProfile
    }

    @MainActor
    static func seedWeightGoalIfRequested(_ container: ModelContainer) {
        guard isUITesting,
              let name = UserDefaults.standard.string(forKey: seedWeightGoalKey),
              let variant = WeightGoalVariant(rawValue: name)
        else { return }
        let context = container.mainContext
        do {
            try seedWeightGoal(variant, in: context)
            try context.save()
        } catch {
            fatalError("Could not seed UI test data: \(error)")
        }
    }

    private static let weightGoalWeeks = 6

    @MainActor
    private static func seedWeightGoal(_ variant: WeightGoalVariant, in context: ModelContext) throws {
        let timeZone = TimeZone.current
        let today = LoggedDay(date: .now, timeZone: timeZone)
        let calendar = Calendar.current

        func food(_ name: String, serving: String, grams: Double, _ nutrients: [Nutrient: Double]) -> (food: Food, serving: String) {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return (food, serving)
        }
        let oats = food("Rolled oats with milk", serving: "1 bowl (300 g)", grams: 300, [.energy: 450, .protein: 18, .totalCarbohydrate: 62, .totalFat: 14])
        let chicken = food("Chicken and rice bowl", serving: "1 bowl (450 g)", grams: 450, [.energy: 650, .protein: 42, .totalCarbohydrate: 70, .totalFat: 20])
        let salmon = food("Baked salmon with potatoes", serving: "1 plate (400 g)", grams: 400, [.energy: 700, .protein: 38, .totalCarbohydrate: 55, .totalFat: 34])
        let pasta = food("Whole wheat pasta with tomato sauce", serving: "1 plate (400 g)", grams: 400, [.energy: 680, .protein: 24, .totalCarbohydrate: 112, .totalFat: 14])
        let yogurt = food("Greek yogurt with berries", serving: "1 cup (200 g)", grams: 200, [.energy: 150, .protein: 15, .totalCarbohydrate: 14, .totalFat: 4])

        func log(_ plate: (food: Food, serving: String), as type: MealType, hour: Double, on day: LoggedDay) throws {
            let meal = Meal(timestamp: day.start(in: timeZone).addingTimeInterval(hour * 3600), timeZone: timeZone, mealType: type)
            context.insert(meal)
            let entry = try FoodEntry.make(food: plate.food, amount: .servings(1, servingName: plate.serving))
            context.insert(entry)
            entry.meal = meal
            entry.createdAt = meal.timestamp
        }

        if variant == .healthWeighIn || variant == .healthWeighInWithProfile {
            let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: .now)) ?? .now
            try WeightEntry.upsertFromHealth(
                sampleUUID: UUID(), date: yesterday.addingTimeInterval(7 * 3600), kilograms: 84.2,
                sourceName: "Health", in: context)
            if variant == .healthWeighInWithProfile {
                try UserProfile.update(in: context) {
                    $0.birthDate = calendar.date(from: DateComponents(year: 1988, month: 4, day: 12))
                    $0.sex = .female
                    $0.heightCentimetres = 172
                }
            }
            return
        }

        if variant == .sparse {
            try log(chicken, as: .lunch, hour: 12.5, on: today.adding(days: -1))
            let when = calendar.date(byAdding: .day, value: -2, to: calendar.startOfDay(for: .now)) ?? .now
            context.insert(WeightEntry(timestamp: when.addingTimeInterval(7 * 3600), kilograms: 80.4))
            try WeightGoal.set(goalKilograms: 75, trendKilograms: 80.4, targetDay: today.adding(days: 120), in: context)
            return
        }

        let days = weightGoalWeeks * 7
        for offset in -days...0 {
            let day = today.adding(days: offset)
            let start = day.start(in: timeZone)

            // Five weigh-ins in seven, before breakfast, easing from 82 to
            // 79 kg with a little day-to-day wobble. Always one today.
            if offset == 0 || offset.magnitude % 7 < 5 {
                let progress = Double(offset + days) / Double(days)
                let kilograms = 82 - 3 * progress + 0.25 * sin(Double(offset) * 1.7)
                context.insert(WeightEntry(timestamp: start.addingTimeInterval(6.75 * 3600), kilograms: (kilograms * 10).rounded() / 10))
            }
            _ = try DailyActivityStore.upsert(
                day: day, timeZone: timeZone,
                activeKilocalories: offset == 0 ? 120 : Double(250 + Int(offset.magnitude % 5) * 25),
                in: context
            )

            // Every ninth day is left unlogged; today has breakfast and
            // lunch so far.
            if offset != 0, offset.magnitude % 9 == 4 { continue }
            try log(oats, as: .breakfast, hour: 7.5, on: day)
            try log(chicken, as: .lunch, hour: 12.5, on: day)
            if offset != 0 {
                try log(offset.magnitude % 2 == 0 ? salmon : pasta, as: .dinner, hour: 18.5, on: day)
                try log(yogurt, as: .snack, hour: 15.5, on: day)
            }
        }

        try UserProfile.update(in: context) {
            $0.birthDate = calendar.date(byAdding: .year, value: -35, to: .now)
            $0.sex = .female
            $0.heightCentimetres = 165
        }

        let dailyGoal: Double
        switch variant {
        case .full, .noGoal, .reached, .steep, .outOfReach: dailyGoal = 2000
        case .noDate: dailyGoal = 1800
        case .lowGoal: dailyGoal = 1100
        case .sparse, .healthWeighIn, .healthWeighInWithProfile: return
        }
        _ = try CalorieGoal.set(kilocalories: dailyGoal, from: today.adding(days: -days), timeZone: timeZone, in: context)

        switch variant {
        case .full: try WeightGoal.set(goalKilograms: 75, trendKilograms: 82, targetDay: today.adding(days: 120), in: context)
        case .noDate, .lowGoal: try WeightGoal.set(goalKilograms: 75, trendKilograms: 82, targetDay: nil, in: context)
        case .reached: try WeightGoal.set(goalKilograms: 80, trendKilograms: 82, targetDay: nil, in: context)
        case .steep: try WeightGoal.set(goalKilograms: 74, trendKilograms: 82, targetDay: today.adding(days: 45), in: context)
        case .outOfReach: try WeightGoal.set(goalKilograms: 70, trendKilograms: 82, targetDay: today.adding(days: 30), in: context)
        case .noGoal, .sparse, .healthWeighIn, .healthWeighInWithProfile: break
        }
    }
}

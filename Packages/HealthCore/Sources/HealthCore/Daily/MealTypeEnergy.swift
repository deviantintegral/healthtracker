import Foundation

/// A day's energy for one meal type, as Today's Meals section shows it.
/// Two meals of a type (a second snack) are added together.
public struct MealTypeEnergy: Equatable, Sendable, Identifiable {
    public enum Energy: Equatable, Sendable {
        /// No meal of the type, or only meals with no entries.
        case nothingLogged
        /// Entries are logged, but none of them lists energy.
        case unknown
        /// The summed energy. `atLeast` when some entries don't list it, so
        /// the total is a lower bound (shown with "≥", as Today's nutrients
        /// are).
        case kilocalories(Double, atLeast: Bool)
    }

    /// One of the day's saved meals: its type and its entries' nutrients.
    public struct LoggedMeal: Sendable {
        public let mealType: MealType
        public let entries: [LoggedNutrition]

        public init(mealType: MealType, entries: [LoggedNutrition]) {
            self.mealType = mealType
            self.entries = entries
        }
    }

    public let mealType: MealType
    public let energy: Energy

    public var id: MealType { mealType }

    /// One row per meal type, in `MealType.allCases` order, from the day's
    /// meals. Sums through `DailyNutrition`, so a row agrees with the day's
    /// Energy total.
    public static func rows(for meals: [LoggedMeal]) -> [MealTypeEnergy] {
        MealType.allCases.map { type in
            let entries = meals.filter { $0.mealType == type }.flatMap(\.entries)
            guard !entries.isEmpty else { return MealTypeEnergy(mealType: type, energy: .nothingLogged) }
            let total = DailyNutrition.total(logged: entries)
            guard let kilocalories = total.totals[.energy] else { return MealTypeEnergy(mealType: type, energy: .unknown) }
            return MealTypeEnergy(mealType: type, energy: .kilocalories(kilocalories, atLeast: total.incomplete.contains(.energy)))
        }
    }
}

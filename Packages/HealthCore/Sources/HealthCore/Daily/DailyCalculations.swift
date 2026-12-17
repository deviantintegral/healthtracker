import Foundation

/// A day's summed nutrients. Totals are always computed, never stored, so
/// synced devices can't disagree about them.
public struct DailyNutritionTotal: Equatable, Sendable {
    public let totals: NutrientValues
    /// Nutrients known for some of the day's entries but not all, so their
    /// totals are lower bounds.
    public let incomplete: Set<Nutrient>
}

/// One logged entry's nutrients, with the nutrients it already knows are
/// partial sums (a logged recipe portion whose ingredients didn't all state
/// them).
public struct LoggedNutrition: Equatable, Sendable {
    public var nutrients: NutrientValues
    public var incomplete: Set<Nutrient>

    public init(nutrients: NutrientValues, incomplete: Set<Nutrient> = []) {
        self.nutrients = nutrients
        self.incomplete = incomplete
    }
}

public enum DailyNutrition {
    public static func total(of entries: [NutrientValues]) -> DailyNutritionTotal {
        total(logged: entries.map { LoggedNutrition(nutrients: $0) })
    }

    /// A nutrient is incomplete when some entries don't state it, or when an
    /// entry records it as incomplete.
    public static func total(logged entries: [LoggedNutrition]) -> DailyNutritionTotal {
        let totals = entries.map(\.nutrients).reduce(NutrientValues(), +)
        let incomplete = Set(totals.knownNutrients.filter { nutrient in
            entries.contains { $0.nutrients[nutrient] == nil || $0.incomplete.contains(nutrient) }
        })
        return DailyNutritionTotal(totals: totals, incomplete: incomplete)
    }
}

/// A calorie goal and the day it takes effect.
public struct GoalRecord: Equatable, Sendable {
    public let effectiveFrom: LoggedDay
    public let kilocalories: Double
    /// Breaks ties between goals for the same day (for example, created on
    /// two devices): the most recently recorded wins.
    public let recordedAt: Date

    public init(effectiveFrom: LoggedDay, kilocalories: Double, recordedAt: Date) {
        self.effectiveFrom = effectiveFrom
        self.kilocalories = kilocalories
        self.recordedAt = recordedAt
    }
}

public enum CalorieGoalSelector {
    /// The goal with the latest effective day on or before `day`, or `nil`
    /// when no goal had started yet. Past days keep the goal they had.
    public static func goal(for day: LoggedDay, in goals: [GoalRecord]) -> GoalRecord? {
        goals
            .filter { $0.effectiveFrom <= day }
            .max { ($0.effectiveFrom, $0.recordedAt) < ($1.effectiveFrom, $1.recordedAt) }
    }
}

/// Calories left for the day: goal − food eaten + Active Energy.
///
/// Resting energy is deliberately not used: the goal already assumes it, and
/// an Apple Watch leaves gaps in it while charging.
public enum RemainingCalories: Equatable, Sendable {
    case noGoal
    case kilocalories(Double)

    public static func compute(goal: Double?, eaten: Double, active: Double?) -> RemainingCalories {
        guard let goal else { return .noGoal }
        return .kilocalories(goal - eaten + (active ?? 0))
    }

    /// How Today shows the figure: calories remaining, or how far over the
    /// goal the day is, so a large negative number never has to be read.
    public enum Display: Equatable, Sendable {
        case noGoal
        /// Zero or more left. Exactly at the goal counts as remaining, as
        /// does less than half a kilocalorie over, which would show as 0.
        case remaining(Double)
        /// The positive amount over the goal.
        case over(Double)
    }

    public var display: Display {
        switch self {
        case .noGoal: .noGoal
        case .kilocalories(let value) where value <= -0.5: .over(-value)
        case .kilocalories(let value): .remaining(max(value, 0))
        }
    }
}

/// Today's calorie bar: food eaten as a share of the day's budget, the goal
/// plus Active Energy, by the same rule as `RemainingCalories` (budget −
/// eaten = remaining).
public struct CalorieBudget: Equatable, Sendable {
    /// The goal plus Active Energy (the goal alone without activity data);
    /// `nil` without a goal.
    public let budgetKilocalories: Double?
    /// Food eaten, 0…1 of the budget: 1 when over; `nil` without a goal.
    /// A budget of zero or less is full once anything is eaten.
    public let eatenShare: Double?

    public init(goal: Double?, eaten: Double, active: Double?) {
        guard let goal else {
            budgetKilocalories = nil
            eatenShare = nil
            return
        }
        let budget = goal + (active ?? 0)
        budgetKilocalories = budget
        if budget <= 0 {
            eatenShare = eaten > 0 ? 1 : 0
        } else {
            eatenShare = min(max(eaten / budget, 0), 1)
        }
    }
}

extension EnergyUnit {
    /// An energy with its sign, for a sum's rows: "−882 kcal", "+616 kcal",
    /// in this unit. Zero has no sign. Uses the minus sign (U+2212), not a
    /// hyphen.
    public func signedText(kilocalories: Double, locale: Locale = .current) -> String {
        let rounded = value(fromKilocalories: kilocalories).rounded()
        let number = abs(rounded).formatted(.number.precision(.fractionLength(0)).locale(locale))
        let sign = rounded < 0 ? "\u{2212}" : rounded > 0 ? "+" : ""
        return "\(sign)\(number) \(rawValue)"
    }
}

/// The Log's one-line calorie summary for a day: what was eaten, and how
/// much of the goal is left or how far over it the day is. The figures
/// match Today's (`RemainingCalories.display`); the app words each case as
/// one sentence ("616 kcal eaten · 1,734 kcal left").
public enum CalorieSummaryLine: Equatable, Sendable {
    /// No goal for the day: only what was eaten.
    case eaten(Double)
    case eatenAndLeft(eaten: Double, left: Double)
    case eatenAndOver(eaten: Double, over: Double)

    public init(eaten: Double, remaining: RemainingCalories) {
        switch remaining.display {
        case .noGoal: self = .eaten(eaten)
        case .remaining(let left): self = .eatenAndLeft(eaten: eaten, left: left)
        case .over(let over): self = .eatenAndOver(eaten: eaten, over: over)
        }
    }
}

public enum MealType: String, CaseIterable, Codable, Sendable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case snack

    public var id: Self { self }

    public var name: String {
        switch self {
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .snack: "Snack"
        }
    }

    /// The default meal type for a local hour (0–23):
    /// 04:00–10:59 breakfast, 11:00–14:59 lunch, 17:00–20:59 dinner,
    /// anything else (late night, mid-afternoon) a snack.
    public static func `default`(forHour hour: Int) -> MealType {
        switch hour {
        case 4...10: .breakfast
        case 11...14: .lunch
        case 17...20: .dinner
        default: .snack
        }
    }
}

import Foundation
import HealthCore
import SwiftData

/// Everything the Today screen shows for a day, computed from stored records.
public struct DaySummary: Equatable, Sendable {
    public let day: LoggedDay
    public let nutrition: DailyNutritionTotal
    public let goalKilocalories: Double?
    /// `nil` when there's no activity data for the day.
    public let activeKilocalories: Double?
    /// The day's entries, with the meal each belongs to. `nutrition` is their total.
    public let entries: [DayEntry]
    /// The day the goal in effect started on; `nil` when there's no goal.
    public let goalEffectiveFrom: LoggedDay?
    /// How the goal in effect was set; `nil` when there's no goal.
    public let goalSource: CalorieGoalSource?
    /// When the day's Active Energy was last updated; `nil` when there's none.
    public let activityUpdatedAt: Date?
    /// The nutrient goals in effect, each with the day it started on. A
    /// cleared one isn't here.
    public let nutrientGoals: [Nutrient: NutrientGoalRecord]

    public var eatenKilocalories: Double { nutrition.totals[.energy] ?? 0 }

    public var remaining: RemainingCalories {
        RemainingCalories.compute(goal: goalKilocalories, eaten: eatenKilocalories, active: activeKilocalories)
    }

    /// Where the day's total of `nutrient` came from.
    public func breakdown(of nutrient: Nutrient) -> NutrientBreakdown {
        NutrientBreakdown.compute(nutrient, entries: entries)
    }

    /// Where the day's total of `nutrient` stands against its goal; `nil`
    /// when it has none.
    public func nutrientProgress(_ nutrient: Nutrient) -> NutrientGoalProgress? {
        guard let kind = NutrientGoalRule.kind(for: nutrient), let goal = nutrientGoals[nutrient]?.amount else { return nil }
        return NutrientGoalProgress(
            nutrient: nutrient, kind: kind, goal: goal, total: nutrition.totals[nutrient],
            isIncomplete: nutrition.incomplete.contains(nutrient))
    }

    public static func load(day: LoggedDay, in context: ModelContext) throws -> DaySummary {
        let entries = try Meal.on(day, in: context).flatMap { meal in
            meal.sortedEntries.map { entry in
                DayEntry(
                    id: entry.syncID, name: entry.name, brand: entry.brand,
                    mealType: meal.mealType, mealTime: meal.timestamp,
                    amount: entry.amount, nutrition: entry.loggedNutrition)
            }
        }
        let goal = try CalorieGoal.inEffect(on: day, in: context)
        let nutrientGoals = try context.fetch(NutrientGoal.history).map(\.record)
        let activity = try DailyActivityStore.activity(for: day, in: context)
        return DaySummary(
            day: day,
            nutrition: DailyNutrition.total(logged: entries.map(\.nutrition)),
            goalKilocalories: goal?.kilocalories,
            activeKilocalories: activity?.activeKilocalories,
            entries: entries,
            goalEffectiveFrom: goal?.effectiveDay,
            goalSource: goal?.source,
            activityUpdatedAt: activity?.updatedAt,
            nutrientGoals: NutrientGoalSelector.goals(on: day, in: nutrientGoals)
        )
    }
}

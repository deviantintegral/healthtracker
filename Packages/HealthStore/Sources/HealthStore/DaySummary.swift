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

    public var eatenKilocalories: Double { nutrition.totals[.energy] ?? 0 }

    public var remaining: RemainingCalories {
        RemainingCalories.compute(goal: goalKilocalories, eaten: eatenKilocalories, active: activeKilocalories)
    }

    public static func load(day: LoggedDay, in context: ModelContext) throws -> DaySummary {
        let entries = try Meal.on(day, in: context).flatMap { $0.entries ?? [] }
        return DaySummary(
            day: day,
            nutrition: DailyNutrition.total(logged: entries.map(\.loggedNutrition)),
            goalKilocalories: try CalorieGoal.inEffect(on: day, in: context)?.kilocalories,
            activeKilocalories: try DailyActivityStore.activity(for: day, in: context)?.activeKilocalories
        )
    }
}

import Foundation
import HealthCore
import SwiftData

/// Everything the weight-goal screens and the watch need, assembled once from
/// the store: the maintenance estimate (also with no goal, for Settings' Daily
/// Goal warning), the current trend weight, and the planner's result and
/// summary when a goal is set. Read-only; the rules live in HealthCore
/// (`MaintenanceEstimator`, `WeightGoalPlanner`, `WeightGoalSummary`).
public struct WeightGoalStatus: Equatable, Sendable {
    public let maintenance: MaintenanceResult
    /// The smoothed weight on `today`; `nil` before the first weigh-in.
    public let trendKilograms: Double?
    public let sex: BodySex
    /// The daily calorie goal in effect on `today`.
    public let calorieGoal: Double?
    /// `nil` when no goal is set, or when it has no start weight and there's no trend yet.
    public let goal: WeightGoalRecord?
    /// `nil` when `goal` is.
    public let plan: WeightGoalPlan?
    /// `nil` when `goal` is.
    public let summary: WeightGoalSummary?

    /// - Parameters:
    ///   - today: the day the estimate and plan are for; the learning window
    ///     is the 28 complete days before it.
    ///   - timeZone: assigns weigh-ins, which record no time zone, to days.
    public static func load(today: LoggedDay, timeZone: TimeZone = .current, in context: ModelContext) throws -> WeightGoalStatus {
        let profile = try UserProfile.bodyProfile(in: context)
        // All weigh-ins, deduplicated as the Trends chart does, so the
        // trend here is the chart's trend.
        let weights = TrendLoader.deduplicated(try context.fetch(FetchDescriptor<WeightEntry>()))
        let weighIns = weights.map { WeighIn(date: $0.timestamp, kilograms: $0.kilograms) }
        let first = today.adding(days: -GoalConstants.learningWindowDays)
        let last = today.adding(days: -1)
        let maintenance = MaintenanceEstimator.estimate(
            foodKilocalories: try foodKilocalories(from: first, through: last, in: context),
            activeKilocalories: try DailyActivityStore.activity(from: first, through: last, in: context),
            weighIns: weighIns,
            profile: profile,
            today: today,
            timeZone: timeZone
        )
        let series = WeightSeries.make(buckets: [], weighIns: weighIns, today: today, timeZone: timeZone)
        let trend = series.trendKilograms(on: today)
        let calorieGoal = try CalorieGoal.inEffect(on: today, in: context)?.kilocalories

        var record: WeightGoalRecord?
        var plan: WeightGoalPlan?
        var summary: WeightGoalSummary?
        if let goal = try WeightGoal.current(in: context),
           let goalRecord = goal.record(fallbackStartKilograms: startFallback(for: goal, weighIns: weighIns, series: series, timeZone: timeZone)) {
            let result = WeightGoalPlanner.plan(
                goal: goalRecord, trendKilograms: trend, maintenance: maintenance,
                calorieGoal: calorieGoal, sex: profile.sex, today: today
            )
            record = goalRecord
            plan = result
            summary = WeightGoalSummary.make(goal: goalRecord, plan: result, trendKilograms: trend)
        }
        return WeightGoalStatus(
            maintenance: maintenance, trendKilograms: trend, sex: profile.sex,
            calorieGoal: calorieGoal, goal: record, plan: plan, summary: summary
        )
    }

    /// Each day's food energy from `first` through `last`, computed from the
    /// day's entries the way Today totals them (`DaySummary.load`). One range
    /// fetch; days with no entries are absent.
    static func foodKilocalories(from first: LoggedDay, through last: LoggedDay, in context: ModelContext) throws -> [LoggedDay: Double] {
        let (start, end) = DayWindow.bounds(from: first, through: last)
        let meals = try context.fetch(FetchDescriptor<Meal>(predicate: #Predicate { $0.timestamp >= start && $0.timestamp < end }))
        var logged: [LoggedDay: [LoggedNutrition]] = [:]
        for meal in meals {
            let day = meal.loggedDay
            guard first <= day, day <= last else { continue }
            logged[day, default: []] += (meal.entries ?? []).map(\.loggedNutrition)
        }
        return logged.mapValues { DailyNutrition.total(logged: $0).totals[.energy] ?? 0 }
    }

    /// The start weight for a goal saved without one (before any weigh-in, or
    /// before the trend had loaded): the trend on the day the goal was set, or
    /// on the first weigh-in day after it. Fixed in time, so the goal keeps its
    /// direction once the trend passes it, where today's trend would not.
    static func startFallback(for goal: WeightGoal, weighIns: [WeighIn], series: WeightSeries, timeZone: TimeZone) -> Double? {
        let setDay = LoggedDay(date: goal.createdAt, timeZone: timeZone)
        if let trend = series.trendKilograms(on: setDay) {
            return trend
        }
        let firstAfter = weighIns.map { LoggedDay(date: $0.date, timeZone: timeZone) }.filter { $0 >= setDay }.min()
        return firstAfter.flatMap { series.trendKilograms(on: $0) }
    }
}

import Foundation
import HealthCore
import SwiftData

/// Loads the Trends charts' data for a range. Read-only: it fetches the
/// range's meals, every goal, the range's Active Energy and every weight,
/// and leaves all the maths to HealthCore's `TrendReport`.
public enum TrendLoader {
    /// - Parameters:
    ///   - today: the last day of the range.
    ///   - firstWeekday: the locale's first day of the week (1 = Sunday).
    ///   - timeZone: assigns weigh-ins, which record no time zone, to days.
    public static func report(
        range: TrendRange,
        today: LoggedDay,
        firstWeekday: Int,
        timeZone: TimeZone = .current,
        in context: ModelContext
    ) throws -> TrendReport {
        let days = range.days(endingOn: today, firstWeekday: firstWeekday)
        guard let first = days.first, let last = days.last else {
            return TrendReport.make(range: range, today: today, firstWeekday: firstWeekday, days: [], weighIns: [], timeZone: timeZone)
        }

        let (start, end) = DayWindow.bounds(from: first, through: last)
        let meals = try context.fetch(FetchDescriptor<Meal>(predicate: #Predicate { $0.timestamp >= start && $0.timestamp < end }))
        var entries: [LoggedDay: [NutrientValues]] = [:]
        for meal in meals {
            let day = meal.loggedDay
            guard first <= day, day <= last else { continue }
            entries[day, default: []] += (meal.entries ?? []).map(\.nutrients)
        }

        let inputs = TrendDayInput.make(
            days: days,
            entries: entries,
            goals: try context.fetch(FetchDescriptor<CalorieGoal>()).map(\.record),
            activity: try DailyActivityStore.activity(from: first, through: last, in: context)
        )
        // All weights, not just the range's: the trend is seeded from
        // earlier history. A weight history is small.
        let weighIns = try context.fetch(FetchDescriptor<WeightEntry>()).map {
            WeighIn(date: $0.timestamp, kilograms: $0.kilograms)
        }
        return TrendReport.make(range: range, today: today, firstWeekday: firstWeekday, days: inputs, weighIns: weighIns, timeZone: timeZone)
    }
}

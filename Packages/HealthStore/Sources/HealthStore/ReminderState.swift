import Foundation
import HealthCore
import SwiftData

/// What's already logged, so the reminder planner skips reminders that have
/// nothing left to remind about.
public enum ReminderLoggedState {
    /// What's logged on each of `days` local days from `first`: meal types
    /// with at least one entry (each meal on its own logged day) and whether
    /// any weight exists (any origin, by its local day in `timeZone`). Days
    /// with nothing logged are left out.
    public static func load(from first: LoggedDay, days: Int, timeZone: TimeZone = .current, in context: ModelContext) throws -> [LoggedDay: DayLogStatus] {
        guard days > 0 else { return [:] }
        let last = first.adding(days: days - 1)
        var state: [LoggedDay: DayLogStatus] = [:]

        let (mealStart, mealEnd) = DayWindow.bounds(from: first, through: last)
        let meals = try context.fetch(FetchDescriptor<Meal>(
            predicate: #Predicate { $0.timestamp >= mealStart && $0.timestamp < mealEnd }
        ))
        for meal in meals where !(meal.entries ?? []).isEmpty {
            let day = meal.loggedDay
            guard first <= day, day <= last else { continue }
            state[day, default: DayLogStatus()].loggedMeals.insert(meal.mealType)
        }

        let weightStart = first.start(in: timeZone)
        let weightEnd = first.adding(days: days).start(in: timeZone)
        for weight in try context.fetch(WeightEntry.between(weightStart, and: weightEnd)) {
            state[LoggedDay(date: weight.timestamp, timeZone: timeZone), default: DayLogStatus()].hasWeight = true
        }

        return state
    }
}

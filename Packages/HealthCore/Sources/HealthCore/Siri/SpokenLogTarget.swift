import Foundation

/// Where a spoken log ("log a banana for lunch yesterday") goes: the day,
/// the meal type, the timestamp of a new meal, and whether the entries join
/// an existing meal.
public struct SpokenLogTarget<MealID: Hashable & Sendable>: Hashable, Sendable {
    public let day: LoggedDay
    public let mealType: MealType
    /// When a new meal happens. Entries joining an existing meal keep that
    /// meal's time.
    public let timestamp: Date
    public let meal: LogAgainTarget<MealID>

    /// Picks the target for a spoken log.
    ///
    /// - The day defaults to today and the meal type to the one the current
    ///   hour suggests (`MealType.default(forHour:)`).
    /// - The entries join the latest existing meal of that type on that day,
    ///   or a new meal is made, as Log Again does.
    /// - With no meal named (or the one the hour suggests), the timestamp is
    ///   the current time of day on that day: `now` for today. Another meal
    ///   type uses its usual time on that day, but never later than `now`.
    public static func make(meal: MealType?, day: LoggedDay?, now: Date, timeZone: TimeZone, existingMeals: [MealSlot<MealID>]) -> SpokenLogTarget {
        let today = LoggedDay(date: now, timeZone: timeZone)
        let day = day ?? today
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let suggested = MealType.default(forHour: calendar.component(.hour, from: now))
        let mealType = meal ?? suggested

        let timestamp: Date
        if mealType == suggested {
            timestamp = PasteRule.timestamp(of: now, sourceTimeZone: timeZone, onto: day, timeZone: timeZone)
        } else {
            let time = usualTime(of: mealType)
            let components = DateComponents(year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute)
            // A time skipped by a daylight saving change resolves to the
            // next valid time.
            let usual = calendar.date(from: components) ?? day.start(in: timeZone)
            timestamp = day == today ? min(usual, now) : usual
        }

        let sameType = existingMeals.filter { $0.day == day && $0.mealType == mealType }
        let target: LogAgainTarget<MealID> = sameType.max { $0.timestamp < $1.timestamp }.map { .existing($0.id) } ?? .newMeal(mealType)

        return SpokenLogTarget(day: day, mealType: mealType, timestamp: timestamp, meal: target)
    }

    /// Usual local time for a meal type: breakfast 08:00, lunch 12:30, dinner 18:30, snack 15:00.
    public static func usualTime(of mealType: MealType) -> (hour: Int, minute: Int) {
        switch mealType {
        case .breakfast: (8, 0)
        case .lunch: (12, 30)
        case .dinner: (18, 30)
        case .snack: (15, 0)
        }
    }
}

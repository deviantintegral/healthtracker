import Foundation

/// Rules for the Log's empty meals: meals shown so food can be added
/// straight away, but not stored until their first food is.
///
/// A day shows one empty meal for each meal type it hasn't logged, and any
/// extra meals the user added with + (also unsaved). Today an empty meal
/// follows the clock, so the saved meal gets the minute its first food was
/// added; on other days it sits at the type's typical time.
public enum EmptyMeals {
    /// A local time of day.
    public struct TimeOfDay: Hashable, Sendable {
        public let hour: Int
        public let minute: Int

        public init(hour: Int, minute: Int) {
            self.hour = hour
            self.minute = minute
        }
    }

    /// When a meal of `type` is usually eaten: Breakfast 8:00, Lunch 12:00,
    /// Snack 15:00, Dinner 18:00.
    public static func typicalTime(of type: MealType) -> TimeOfDay {
        switch type {
        case .breakfast: TimeOfDay(hour: 8, minute: 0)
        case .lunch: TimeOfDay(hour: 12, minute: 0)
        case .snack: TimeOfDay(hour: 15, minute: 0)
        case .dinner: TimeOfDay(hour: 18, minute: 0)
        }
    }

    /// The meal types that need an empty meal, in `MealType.allCases`
    /// order: those with neither a saved meal (`saved`, even one with no
    /// foods) nor an unsaved one the user added (`unsaved`).
    public static func missingTypes(saved: some Sequence<MealType>, unsaved: some Sequence<MealType>) -> [MealType] {
        let present = Set(saved).union(unsaved)
        return MealType.allCases.filter { !present.contains($0) }
    }

    /// The saved meal that the first food for a type's empty meal goes
    /// into: the latest of `meals` (the day's saved meals) of `type`. One
    /// may have been logged since the empty meal was shown (in another
    /// window, or through iCloud). `nil` means a new meal is saved.
    ///
    /// Only for the empty meal standing in for a missing type: a meal the
    /// user added with + is always saved as its own meal.
    public static func savedMeal<ID>(for type: MealType, among meals: [(id: ID, type: MealType, time: Date)]) -> ID? {
        meals.filter { $0.type == type }.max { $0.time < $1.time }?.id
    }

    /// An empty meal's time: `fixed` if the user set one; otherwise the
    /// current minute when `day` is today in `timeZone`; otherwise the
    /// type's typical time on `day`.
    public static func time(
        for type: MealType,
        on day: LoggedDay,
        now: Date,
        timeZone: TimeZone,
        fixed: Date? = nil
    ) -> Date {
        if let fixed { return fixed }
        if LoggedDay(date: now, timeZone: timeZone) == day {
            return calendar(timeZone).dateInterval(of: .minute, for: now)?.start ?? now
        }
        return time(typicalTime(of: type), on: day, in: timeZone)
    }

    /// `time` on `day` in `timeZone`. A time that doesn't exist that day
    /// (skipped by a daylight-saving change) moves to the next one that
    /// does.
    public static func time(_ time: TimeOfDay, on day: LoggedDay, in timeZone: TimeZone) -> Date {
        let start = day.start(in: timeZone)
        return calendar(timeZone).date(
            bySettingHour: time.hour,
            minute: time.minute,
            second: 0,
            of: start,
            matchingPolicy: .nextTime,
            repeatedTimePolicy: .first,
            direction: .forward
        ) ?? start.addingTimeInterval(TimeInterval(time.hour * 3600 + time.minute * 60))
    }

    private static func calendar(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

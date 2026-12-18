import Foundation

/// Rules for the Log's empty meals: meals shown so food can be added
/// straight away, but not stored until their first food is.
///
/// A day shows one empty meal for each meal type it hasn't logged, and any
/// extra meals the user added with + (also unsaved). Today an empty meal
/// follows the clock, so the saved meal gets the minute its first food was
/// added; on other days it sits at the type's typical time.
///
/// The Log lists a day's meals in `displayOrder`: saved meals by their
/// time, and empty ones at their type's typical time (or the time the user
/// set), so a 3 pm snack shows above a 6 pm dinner.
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
    /// order (the Log shows them in `displayOrder`): those with neither a saved meal (`saved`, even one with no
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

    /// A saved meal, as `displayOrder` sorts it.
    public struct SavedMeal<ID: Hashable>: Hashable {
        public let id: ID
        public let type: MealType
        public let time: Date

        public init(id: ID, type: MealType, time: Date) {
            self.id = id
            self.type = type
            self.time = time
        }
    }

    /// An empty (unsaved) meal, as `displayOrder` sorts it.
    public struct UnsavedMeal<ID: Hashable>: Hashable {
        public let id: ID
        public let type: MealType
        /// The time the user set (Edit Meal…), if any.
        public let fixedTime: Date?

        public init(id: ID, type: MealType, fixedTime: Date? = nil) {
            self.id = id
            self.type = type
            self.fixedTime = fixedTime
        }
    }

    /// The order the Log lists `day`'s meals in. A saved meal sorts by its
    /// time, whatever its type. An empty meal sorts by the time the user
    /// set, else its type's typical time on `day` in `timeZone`, never the
    /// clock: today's empty meals show the current minute, but sorting by
    /// it would move them as the minutes pass. At equal times saved meals
    /// come first, then `MealType.allCases` order, then the order given.
    public static func displayOrder<ID: Hashable>(
        saved: [SavedMeal<ID>],
        empty: [UnsavedMeal<ID>],
        on day: LoggedDay,
        timeZone: TimeZone
    ) -> [ID] {
        let typeOrder = Dictionary(uniqueKeysWithValues: MealType.allCases.enumerated().map { ($1, $0) })
        typealias Key = (time: Date, unsaved: Int, type: Int, index: Int)
        var keyed: [(key: Key, id: ID)] = []
        for (index, meal) in saved.enumerated() {
            keyed.append(((meal.time, 0, typeOrder[meal.type]!, index), meal.id))
        }
        for (index, meal) in empty.enumerated() {
            let time = meal.fixedTime ?? Self.time(typicalTime(of: meal.type), on: day, in: timeZone)
            keyed.append(((time, 1, typeOrder[meal.type]!, saved.count + index), meal.id))
        }
        return keyed.sorted { $0.key < $1.key }.map(\.id)
    }

    /// The unsaved meal a food moved to `type` fills (the logged-food
    /// editor's Meal and Date fields): the first of `unsaved` (the target
    /// day's meals added with + or changed with Edit Meal…) of that type
    /// in the Log's order, so the day doesn't get a second meal beside it.
    /// `nil` with none. A saved meal of the type comes first
    /// (`MealDestinationRule`).
    public static func unsavedMeal<ID: Hashable>(
        for type: MealType,
        among unsaved: [UnsavedMeal<ID>],
        on day: LoggedDay,
        timeZone: TimeZone
    ) -> ID? {
        displayOrder(saved: [], empty: unsaved.filter { $0.type == type }, on: day, timeZone: timeZone).first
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

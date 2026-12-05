import Foundation

// Logging reminders: which local notifications to schedule, and when. The
// iOS app stores the settings, gathers each day's logged state and hands
// the plan to the notification center; every decision is made here.

/// A daily reminder to log something.
public enum Reminder: String, CaseIterable, Codable, Sendable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case weight

    public var id: Self { self }

    /// The meal this reminder is about, or `nil` for the weight reminder.
    public var mealType: MealType? {
        switch self {
        case .breakfast: .breakfast
        case .lunch: .lunch
        case .dinner: .dinner
        case .weight: nil
        }
    }

    /// The reminder for a meal type, or `nil` for snacks, which have none.
    public init?(mealType: MealType) {
        switch mealType {
        case .breakfast: self = .breakfast
        case .lunch: self = .lunch
        case .dinner: self = .dinner
        case .snack: return nil
        }
    }

    public var name: String {
        switch self {
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .weight: "Weight"
        }
    }

    /// The time of day a reminder starts with.
    public var defaultTime: ReminderTime {
        switch self {
        case .breakfast: ReminderTime(hour: 9, minute: 0)
        case .lunch: ReminderTime(hour: 13, minute: 0)
        case .dinner: ReminderTime(hour: 19, minute: 0)
        case .weight: ReminderTime(hour: 8, minute: 0)
        }
    }
}

/// A local time of day.
public struct ReminderTime: Hashable, Codable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }
}

/// Whether one reminder is on, and when it fires.
public struct ReminderSetting: Hashable, Codable, Sendable {
    public var isOn: Bool
    public var time: ReminderTime

    public init(isOn: Bool, time: ReminderTime) {
        self.isOn = isOn
        self.time = time
    }
}

/// Every reminder's setting. Stored on the device as one value; decoding
/// falls back to the defaults for anything missing, so older or partial
/// values still load.
public struct ReminderSettings: Hashable, Codable, Sendable {
    private var settings: [Reminder: ReminderSetting]

    /// Every reminder off, at its default time.
    public static let `default` = ReminderSettings(settings: [:])

    private init(settings: [Reminder: ReminderSetting]) {
        self.settings = settings
    }

    public subscript(_ reminder: Reminder) -> ReminderSetting {
        get { settings[reminder] ?? ReminderSetting(isOn: false, time: reminder.defaultTime) }
        set { settings[reminder] = newValue }
    }

    /// Whether any reminder is on.
    public var anyOn: Bool {
        Reminder.allCases.contains { self[$0].isOn }
    }

    public static func == (lhs: ReminderSettings, rhs: ReminderSettings) -> Bool {
        Reminder.allCases.allSatisfy { lhs[$0] == rhs[$0] }
    }

    public func hash(into hasher: inout Hasher) {
        for reminder in Reminder.allCases {
            hasher.combine(self[reminder])
        }
    }

    private struct Key: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    private enum SettingKey: String, CodingKey {
        case isOn
        case time
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        var settings: [Reminder: ReminderSetting] = [:]
        for reminder in Reminder.allCases {
            let key = Key(stringValue: reminder.rawValue)
            guard container.contains(key) else { continue }
            let setting = try container.nestedContainer(keyedBy: SettingKey.self, forKey: key)
            settings[reminder] = ReminderSetting(
                isOn: try setting.decodeIfPresent(Bool.self, forKey: .isOn) ?? false,
                time: try setting.decodeIfPresent(ReminderTime.self, forKey: .time) ?? reminder.defaultTime
            )
        }
        self.init(settings: settings)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: Key.self)
        for reminder in Reminder.allCases {
            try container.encode(self[reminder], forKey: Key(stringValue: reminder.rawValue))
        }
    }
}

/// What a day already has logged, as the planner sees it.
public struct DayLogStatus: Hashable, Sendable {
    /// Meal types with at least one entry.
    public var loggedMeals: Set<MealType>
    /// Whether the day has any weight, from the app or Apple Health.
    public var hasWeight: Bool

    public init(loggedMeals: Set<MealType> = [], hasWeight: Bool = false) {
        self.loggedMeals = loggedMeals
        self.hasWeight = hasWeight
    }

    /// Whether `reminder` has nothing left to remind about.
    public func satisfies(_ reminder: Reminder) -> Bool {
        if let mealType = reminder.mealType {
            return loggedMeals.contains(mealType)
        }
        return hasWeight
    }
}

/// One notification to schedule.
public struct PlannedReminder: Hashable, Sendable {
    public var identifier: String
    public var reminder: Reminder
    /// The local day it reminds about.
    public var day: LoggedDay
    public var fireDate: Date
    public var title: String
    public var body: String

    public init(identifier: String, reminder: Reminder, day: LoggedDay, fireDate: Date, title: String, body: String) {
        self.identifier = identifier
        self.reminder = reminder
        self.day = day
        self.fireDate = fireDate
        self.title = title
        self.body = body
    }
}

public enum ReminderPlanner {
    /// How many local days, starting today, are planned ahead.
    public static let windowDays = 7

    /// The start of every reminder notification's identifier.
    public static let identifierPrefix = "reminder."

    /// A stable identifier for a reminder on a day:
    /// `reminder.<kind>.<yyyy-MM-dd>`.
    public static func identifier(for reminder: Reminder, on day: LoggedDay) -> String {
        "\(identifierPrefix)\(reminder.rawValue).\(day)"
    }

    /// The reminder kind in an identifier made by `identifier(for:on:)`, or
    /// `nil` if it isn't one.
    public static func reminder(fromIdentifier identifier: String) -> Reminder? {
        guard identifier.hasPrefix(identifierPrefix) else { return nil }
        let parts = identifier.dropFirst(identifierPrefix.count).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        return Reminder(rawValue: String(parts[0]))
    }

    public static func title(for reminder: Reminder) -> String {
        "Log \(subject(of: reminder))"
    }

    public static func body(for reminder: Reminder) -> String {
        "You haven't logged \(subject(of: reminder)) today."
    }

    private static func subject(of reminder: Reminder) -> String {
        switch reminder {
        case .breakfast: "breakfast"
        case .lunch: "lunch"
        case .dinner: "dinner"
        case .weight: "your weight"
        }
    }

    /// The notifications to schedule for `days` local days starting today
    /// in `calendar.timeZone`, sorted by fire date. Leaves out reminders
    /// that are off, fire dates at or before `now`, and days whose meal (or
    /// weight) is already logged. A day missing from `loggedState` has
    /// nothing logged. A time skipped by a daylight saving change resolves
    /// to the next valid time.
    public static func plan(
        settings: ReminderSettings,
        loggedState: [LoggedDay: DayLogStatus],
        now: Date,
        calendar: Calendar,
        days: Int = windowDays
    ) -> [PlannedReminder] {
        let today = LoggedDay(date: now, timeZone: calendar.timeZone)
        var planned: [PlannedReminder] = []
        for offset in 0..<max(days, 0) {
            let day = today.adding(days: offset)
            let status = loggedState[day] ?? DayLogStatus()
            for reminder in Reminder.allCases {
                let setting = settings[reminder]
                guard setting.isOn, !status.satisfies(reminder) else { continue }
                guard let fireDate = fireDate(of: setting.time, on: day, calendar: calendar), fireDate > now else { continue }
                planned.append(PlannedReminder(
                    identifier: identifier(for: reminder, on: day),
                    reminder: reminder,
                    day: day,
                    fireDate: fireDate,
                    title: title(for: reminder),
                    body: body(for: reminder)
                ))
            }
        }
        return planned.sorted { ($0.fireDate, $0.identifier) < ($1.fireDate, $1.identifier) }
    }

    private static func fireDate(of time: ReminderTime, on day: LoggedDay, calendar: Calendar) -> Date? {
        let components = DateComponents(year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute)
        if let date = calendar.date(from: components) {
            return date
        }
        // Fall back to the next matching time after the day starts, moving
        // forward past a skipped hour.
        let start = calendar.startOfDay(for: day.start(in: calendar.timeZone))
        return calendar.nextDate(
            after: start.addingTimeInterval(-1),
            matching: DateComponents(hour: time.hour, minute: time.minute),
            matchingPolicy: .nextTime
        )
    }
}

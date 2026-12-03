import Foundation

/// A calendar day as the user lived it: the local date in the time zone
/// recorded when something was logged. A day's meals stay together after
/// the user travels.
public struct LoggedDay: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(date: Date, timeZone: TimeZone) {
        let components = Self.calendar(timeZone).dateComponents([.year, .month, .day], from: date)
        self.init(year: components.year!, month: components.month!, day: components.day!)
    }

    /// Midnight at the start of this day in `timeZone`.
    public func start(in timeZone: TimeZone) -> Date {
        Self.calendar(timeZone).date(from: DateComponents(year: year, month: month, day: day))!
    }

    public func adding(days: Int) -> LoggedDay {
        let utc = TimeZone(identifier: "UTC")!
        let date = Self.calendar(utc).date(byAdding: .day, value: days, to: start(in: utc))!
        return LoggedDay(date: date, timeZone: utc)
    }

    public static func < (lhs: LoggedDay, rhs: LoggedDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    private static func calendar(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

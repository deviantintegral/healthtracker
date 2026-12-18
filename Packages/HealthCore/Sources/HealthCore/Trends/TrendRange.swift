import Foundation

/// A time range the Trends charts show. Every range ends today.
///
/// Week and Month are drawn per day (Month is the last 30 days, not a
/// calendar month). 6 Months and Year are drawn as weekly buckets, the last
/// of which is the current, partial week. Lengths are fixed so bars line up.
public enum TrendRange: String, CaseIterable, Codable, Sendable, Identifiable {
    case week
    case month
    case sixMonths
    case year

    public var id: Self { self }

    /// Whether the range is drawn as weekly buckets rather than days.
    public var isWeekly: Bool {
        switch self {
        case .week, .month: false
        case .sixMonths, .year: true
        }
    }

    /// Days for a daily range, weeks for a weekly one.
    public var bucketCount: Int {
        switch self {
        case .week: 7
        case .month: 30
        case .sixMonths: 26
        case .year: 52
        }
    }

    /// The range's buckets, oldest first. `firstWeekday` is the locale's
    /// first day of the week (1 = Sunday … 7 = Saturday, as `Calendar`).
    public func buckets(endingOn today: LoggedDay, firstWeekday: Int) -> [TrendBucket] {
        guard isWeekly else {
            return (0..<bucketCount).reversed().map { back in
                let day = today.adding(days: -back)
                return TrendBucket(start: day, end: day, isWeek: false)
            }
        }
        let currentWeek = today.startOfWeek(firstWeekday: firstWeekday)
        return (0..<bucketCount).reversed().map { back in
            let start = currentWeek.adding(days: -7 * back)
            return TrendBucket(start: start, end: back == 0 ? today : start.adding(days: 6), isWeek: true)
        }
    }

    /// The fewest buckets the charts draw when the user's history starts
    /// inside the range: 7 days on Month, 4 weeks on 6 Months and Year, so a
    /// new history isn't two bars stretched across the width. `nil` for
    /// Week, which always draws all 7 days.
    public var minimumVisibleBuckets: Int? {
        switch self {
        case .week: nil
        case .month: 7
        case .sixMonths, .year: 4
        }
    }

    /// The buckets the charts draw: all of `buckets`, unless the user's
    /// history starts inside the range. Then they start at the bucket
    /// holding `firstDayWithData` (the first weigh-in or day with logged
    /// food, in all history), or earlier to keep `minimumVisibleBuckets`.
    /// No data at all, or data on or before the range's first day, draws
    /// every bucket.
    public func visibleBuckets(of buckets: [TrendBucket], firstDayWithData: LoggedDay?) -> [TrendBucket] {
        guard let minimum = minimumVisibleBuckets,
              let firstDayWithData,
              let first = buckets.first, firstDayWithData > first.end
        else { return buckets }
        // A first day after the last bucket (food logged ahead for a later
        // day) leaves the minimum.
        let holding = buckets.firstIndex { $0.contains(firstDayWithData) } ?? buckets.endIndex - 1
        let start = max(0, min(holding, buckets.count - minimum))
        return Array(buckets[start...])
    }

    /// Every day the range covers, oldest first.
    public func days(endingOn today: LoggedDay, firstWeekday: Int) -> [LoggedDay] {
        guard let first = buckets(endingOn: today, firstWeekday: firstWeekday).first else { return [] }
        return TrendBucket(start: first.start, end: today, isWeek: false).days
    }
}

/// A day, or a week of days, that a chart draws as one mark.
public struct TrendBucket: Hashable, Sendable, Identifiable {
    public let start: LoggedDay
    /// The last day, inclusive. Today for the current week.
    public let end: LoggedDay
    /// Whether the bucket is a week of a weekly range. The current week
    /// is still a week on its first day, when it holds only today.
    public let isWeek: Bool

    public init(start: LoggedDay, end: LoggedDay, isWeek: Bool) {
        self.start = start
        self.end = end
        self.isWeek = isWeek
    }

    public var id: LoggedDay { start }

    /// Whether the bucket is one day of a daily range. Decided by the
    /// range's granularity, never by the bucket's length.
    public var isSingleDay: Bool { !isWeek }

    public var days: [LoggedDay] {
        (0...max(0, start.days(to: end))).map { start.adding(days: $0) }
    }

    public func contains(_ day: LoggedDay) -> Bool {
        start <= day && day <= end
    }
}

extension LoggedDay {
    /// Day of the week: 1 = Sunday … 7 = Saturday.
    public var weekday: Int {
        Self.utcCalendar.component(.weekday, from: start(in: Self.utc))
    }

    /// Whole days from this day to `other`; negative when `other` is earlier.
    /// Computed in UTC, so daylight saving time never shortens a day.
    public func days(to other: LoggedDay) -> Int {
        Int((other.start(in: Self.utc).timeIntervalSince(start(in: Self.utc)) / 86_400).rounded())
    }

    /// The first day of the week containing this day.
    public func startOfWeek(firstWeekday: Int) -> LoggedDay {
        adding(days: -((weekday - firstWeekday + 7) % 7))
    }

    private static let utc = TimeZone(identifier: "UTC")!

    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar
    }()
}

extension Array where Element == Double {
    /// The arithmetic mean, or `nil` when empty.
    var mean: Double? {
        isEmpty ? nil : reduce(0, +) / Double(count)
    }
}

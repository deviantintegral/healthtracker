import Foundation

/// One day's Active Energy total to store as that day's `DailyActivity`.
public struct ActivityUpsert: Equatable, Hashable, Sendable {
    public let day: LoggedDay
    /// The importing device's time zone, which defined the day's bounds.
    public let timeZoneIdentifier: String
    public let kilocalories: Double

    public init(day: LoggedDay, timeZoneIdentifier: String, kilocalories: Double) {
        self.day = day
        self.timeZoneIdentifier = timeZoneIdentifier
        self.kilocalories = kilocalories
    }
}

/// The Active Energy import rules. Health is the source of truth: each day's
/// total replaces the stored one. Pure: callers apply the upserts.
public enum ActivityReconciler {
    /// Health → app. One upsert per day, in day order.
    ///
    /// - Parameters:
    ///   - statistics: daily buckets from a statistics collection anchored at
    ///     local midnight in `timeZone`; `date` is each bucket's start.
    ///   - timeZone: the importing device's time zone.
    ///
    /// Each bucket's day is the local date of its start, so 23- and 25-hour
    /// DST days map to the right day. Buckets that land on the same day are
    /// summed.
    public static func upserts(
        statistics: [(date: Date, kilocalories: Double)],
        timeZone: TimeZone
    ) -> [ActivityUpsert] {
        var totals: [LoggedDay: Double] = [:]
        for bucket in statistics {
            totals[LoggedDay(date: bucket.date, timeZone: timeZone), default: 0] += bucket.kilocalories
        }
        return totals
            .sorted { $0.key < $1.key }
            .map { ActivityUpsert(day: $0.key, timeZoneIdentifier: timeZone.identifier, kilocalories: $0.value) }
    }
}

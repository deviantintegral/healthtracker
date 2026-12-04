import Foundation

/// Everything the Trends section draws for one range. Views only draw it;
/// every number comes from here.
public struct TrendReport: Equatable, Sendable {
    public let range: TrendRange
    public let today: LoggedDay
    public let buckets: [TrendBucket]
    public let calories: CalorieSeries
    public let macros: MacroSeries
    public let weight: WeightSeries

    /// Whether anything was logged in the range (today included).
    public var hasLoggedDays: Bool { macros.points.contains(where: \.isLogged) }

    /// The bucket a selected day falls in, if it's in the range.
    public func bucket(containing day: LoggedDay) -> TrendBucket? {
        buckets.first { $0.contains(day) }
    }

    /// - Parameters:
    ///   - days: inputs for the range's days (see `TrendRange.days`).
    ///   - weighIns: all weigh-ins, including history before the range.
    ///   - timeZone: assigns weigh-ins to days. Weights record no time zone,
    ///     so this is the device's current zone.
    public static func make(
        range: TrendRange,
        today: LoggedDay,
        firstWeekday: Int,
        days: [TrendDayInput],
        weighIns: [WeighIn],
        timeZone: TimeZone
    ) -> TrendReport {
        let buckets = range.buckets(endingOn: today, firstWeekday: firstWeekday)
        return TrendReport(
            range: range,
            today: today,
            buckets: buckets,
            calories: CalorieSeries.make(buckets: buckets, days: days, today: today),
            macros: MacroSeries.make(buckets: buckets, days: days, today: today),
            weight: WeightSeries.make(buckets: buckets, weighIns: weighIns, today: today, timeZone: timeZone)
        )
    }
}

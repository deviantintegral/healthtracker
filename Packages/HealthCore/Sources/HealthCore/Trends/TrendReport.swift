import Foundation

/// Everything the Trends section draws for one range. Views only draw it;
/// every number comes from here.
public struct TrendReport: Equatable, Sendable {
    public let range: TrendRange
    public let today: LoggedDay
    public let buckets: [TrendBucket]
    /// The buckets the charts draw and the inspector steps through: a suffix
    /// of `buckets`, shorter only when the user's history starts inside the
    /// range (see `TrendRange.visibleBuckets`). Every series and summary
    /// still covers all of `buckets`, so no number depends on it.
    public let visibleBuckets: [TrendBucket]
    public let calories: CalorieSeries
    public let macros: MacroSeries
    public let weight: WeightSeries

    /// What each bucket is: days, weeks or (All over a long history) months.
    public var granularity: TrendGranularity { buckets.first?.granularity ?? .day }

    /// What there is to draw of the food logged in the range.
    public let loggedFood: LoggedFood

    public enum LoggedFood: Equatable, Sendable {
        /// Nothing was logged in the range.
        case nothing
        /// Only today was logged, and the range is drawn as weekly or monthly
        /// averages, which leave today out until it's over.
        case onlyToday
        /// At least one bucket has food to draw.
        case drawn
    }

    /// The first day the charts' x-axis shows.
    public var chartStart: LoggedDay { visibleBuckets.first?.start ?? today }

    /// Whether the charts draw `bucket`, one of the range's buckets.
    public func isVisible(_ bucket: TrendBucket) -> Bool {
        bucket.start >= chartStart
    }

    /// The drawn bucket a selected day falls in, if any.
    public func bucket(containing day: LoggedDay) -> TrendBucket? {
        visibleBuckets.first { $0.contains(day) }
    }

    /// The bucket the Trends inspector shows: `selected` when it's one of the drawn buckets, else the latest.
    public func inspectedBucket(_ selected: TrendBucket?) -> TrendBucket? {
        if let selected, visibleBuckets.contains(selected) { return selected }
        return visibleBuckets.last
    }

    /// The drawn bucket before `bucket`; nil for the first drawn or one that isn't drawn.
    public func bucket(before bucket: TrendBucket) -> TrendBucket? {
        guard let index = visibleBuckets.firstIndex(of: bucket), index > visibleBuckets.startIndex else { return nil }
        return visibleBuckets[index - 1]
    }

    /// The bucket after `bucket`; nil for the last or one that isn't drawn.
    public func bucket(after bucket: TrendBucket) -> TrendBucket? {
        guard let index = visibleBuckets.firstIndex(of: bucket), index < visibleBuckets.endIndex - 1 else { return nil }
        return visibleBuckets[index + 1]
    }

    /// - Parameters:
    ///   - days: inputs for the range's days (see `TrendRange.days`).
    ///   - weighIns: all weigh-ins, including history before the range.
    ///   - timeZone: assigns weigh-ins to days. Weights record no time zone,
    ///     so this is the device's current zone.
    ///   - goalKilograms: the weight goal, carried on the weight section for the chart.
    ///   - firstLoggedDay: the first day any food was logged, in all history
    ///     (not only the range). With the earliest weigh-in it decides where
    ///     the charts start; it changes no number.
    public static func make(
        range: TrendRange,
        today: LoggedDay,
        firstWeekday: Int,
        days: [TrendDayInput],
        weighIns: [WeighIn],
        timeZone: TimeZone,
        goalKilograms: Double? = nil,
        firstLoggedDay: LoggedDay? = nil
    ) -> TrendReport {
        let firstDayWithData = firstDayWithData(weighIns: weighIns, firstLoggedDay: firstLoggedDay, today: today, timeZone: timeZone)
        let buckets = range.buckets(endingOn: today, firstWeekday: firstWeekday, firstDayWithData: firstDayWithData)
        var weight = WeightSeries.make(buckets: buckets, weighIns: weighIns, today: today, timeZone: timeZone)
        weight.goalKilograms = goalKilograms
        let macros = MacroSeries.make(buckets: buckets, days: days, today: today)
        let loggedFood: LoggedFood = if macros.points.contains(where: \.isLogged) {
            .drawn
        } else if days.contains(where: { $0.day == today && $0.isLogged }) {
            .onlyToday
        } else {
            .nothing
        }
        return TrendReport(
            range: range,
            today: today,
            buckets: buckets,
            visibleBuckets: range.visibleBuckets(of: buckets, firstDayWithData: firstDayWithData),
            calories: CalorieSeries.make(buckets: buckets, days: days, today: today),
            macros: macros,
            weight: weight,
            loggedFood: loggedFood
        )
    }

    /// The first weigh-in (up to `today`) or day with logged food, in all
    /// history: where the charts start when history is shorter than the
    /// range, and where All starts. Calorie goals and Active Energy exist
    /// before anything is logged, so they don't count as data.
    public static func firstDayWithData(weighIns: [WeighIn], firstLoggedDay: LoggedDay?, today: LoggedDay, timeZone: TimeZone) -> LoggedDay? {
        let firstWeighInDay = weighIns
            .map { LoggedDay(date: $0.date, timeZone: timeZone) }
            .filter { $0 <= today }
            .min()
        return [firstWeighInDay, firstLoggedDay].compactMap { $0 }.min()
    }
}

import Foundation

/// A body weight measurement, for the trend.
public struct WeighIn: Equatable, Sendable {
    public let date: Date
    public let kilograms: Double

    public init(date: Date, kilograms: Double) {
        self.date = date
        self.kilograms = kilograms
    }
}

/// A raw weight drawn as a point: one weigh-in (daily ranges) or the mean
/// of a week's or month's weigh-ins (weekly and monthly ranges).
public struct WeightReading: Equatable, Sendable, Identifiable {
    public let id: Int
    public let bucket: TrendBucket
    public let kilograms: Double
}

/// The smoothed trend at a bucket.
public struct WeightTrendPoint: Equatable, Sendable, Identifiable {
    public let bucket: TrendBucket
    public let kilograms: Double

    public var id: LoggedDay { bucket.id }
}

/// What a selected day or week shows.
public struct WeightSelection: Equatable, Sendable {
    /// The day's raw weigh-ins, or the week's mean.
    public let weighIns: [Double]
    /// The trend at the end of the bucket; `nil` before the first weigh-in.
    public let trendKilograms: Double?
}

/// The edge of the weight chart a Goal Weight left off the y-axis lies beyond.
public enum WeightGoalEdge: Equatable, Sendable {
    case above
    case below
}

/// Weigh-ins and their smoothed trend over a range.
///
/// Weigh-ins are averaged per day, then smoothed with a time-weighted
/// exponential moving average: a new day moves the trend by
/// `1 − 0.9^d` of the difference, where `d` is the days since the previous
/// weigh-in, so missed days neither stall nor jump the line. The trend is
/// computed over all history, so a range starts at the true trend.
public struct WeightSeries: Equatable, Sendable {
    /// Per-day smoothing factor.
    public static let smoothing = 0.1

    public let readings: [WeightReading]
    public let trend: [WeightTrendPoint]
    /// The trend's change from the range start (or its first point in the
    /// range when history is shorter) to today, in kg.
    public let change: Double?
    public let hasAnyWeighIns: Bool
    /// The weight goal in kg; nil when there's no goal. Drawn as a flat line
    /// when the y-axis includes it (`chartRangeKilograms`), else named at
    /// the edge it lies beyond (`goalEdge`).
    public var goalKilograms: Double?

    /// The least span, in kg, the data counts as when deciding whether a
    /// daily range's y-axis includes the goal, so one weigh-in near the goal
    /// still shows it.
    public static let minimumDataSpanKilograms = 1.0
    /// A daily range's y-axis includes the goal only when the span with it
    /// is at most this many times the data's span.
    public static let goalSpanLimit = 2.0

    /// Whether the series was built from weekly or monthly buckets
    /// (6 Months, Year, All).
    private let isWeekly: Bool
    private let today: LoggedDay
    /// The smoothed trend after each day with weigh-ins, oldest first.
    private let smoothed: [DayValue]

    private struct DayValue: Equatable, Sendable {
        let day: LoggedDay
        let kilograms: Double
    }

    public var hasWeighInsInRange: Bool { !readings.isEmpty }

    /// The y-axis range in kg when there's a goal, with a margin so nothing
    /// sits on the edge. `nil` without a goal (the chart then fits the data)
    /// or without data.
    ///
    /// Weekly and monthly ranges (6 Months, Year, All) span every reading, trend point and
    /// the goal, to show the full gap. Daily ranges (Week, Month) show
    /// detail: they span the data, and the goal only when that at most
    /// doubles the data's span (`goalSpanLimit`, `minimumDataSpanKilograms`).
    /// Otherwise the goal is left out and `goalEdge` says where it lies.
    public var chartRangeKilograms: ClosedRange<Double>? {
        guard let goalKilograms, let data = dataRangeKilograms else { return nil }
        let low = includesGoal ? min(data.lowerBound, goalKilograms) : data.lowerBound
        let high = includesGoal ? max(data.upperBound, goalKilograms) : data.upperBound
        let margin = max((high - low) * 0.08, 0.5)
        return (low - margin)...(high + margin)
    }

    /// The edge the goal lies beyond when `chartRangeKilograms` leaves it
    /// out; `nil` when the goal is on the chart, or without a goal or data.
    public var goalEdge: WeightGoalEdge? {
        guard let goalKilograms, let data = dataRangeKilograms, !includesGoal else { return nil }
        return goalKilograms < data.lowerBound ? .below : .above
    }

    /// The lowest and highest reading or trend point; `nil` without data.
    private var dataRangeKilograms: ClosedRange<Double>? {
        let values = readings.map(\.kilograms) + trend.map(\.kilograms)
        guard let low = values.min(), let high = values.max() else { return nil }
        return low...high
    }

    /// Whether the y-axis includes the goal. True without a goal or data,
    /// when there is nothing to leave out.
    private var includesGoal: Bool {
        guard !isWeekly, let goalKilograms, let data = dataRangeKilograms else { return true }
        let dataSpan = max(data.upperBound - data.lowerBound, Self.minimumDataSpanKilograms)
        let spanWithGoal = max(data.upperBound, goalKilograms) - min(data.lowerBound, goalKilograms)
        return spanWithGoal <= Self.goalSpanLimit * dataSpan
    }

    public func selection(for bucket: TrendBucket) -> WeightSelection {
        WeightSelection(
            weighIns: readings.filter { $0.bucket == bucket }.map(\.kilograms),
            trendKilograms: trend(on: min(bucket.end, today))
        )
    }

    /// The trend in effect on `day`: the last smoothed value on or before it.
    private func trend(on day: LoggedDay) -> Double? {
        smoothed.last { $0.day <= day }?.kilograms
    }

    /// The chart's own smoothed trend weight on `day` (the last value on or
    /// before it, so a day without a weigh-in carries the previous trend).
    /// `nil` before the first weigh-in. Weigh-ins after the series' `today`
    /// are ignored, so later days carry today's trend.
    public func trendKilograms(on day: LoggedDay) -> Double? {
        trend(on: day)
    }

    /// The days with weigh-ins from `start` through `end`, oldest first.
    func weighInDays(from start: LoggedDay, through end: LoggedDay) -> [LoggedDay] {
        smoothed.map(\.day).filter { $0 >= start && $0 <= end }
    }

    public static func make(buckets: [TrendBucket], weighIns: [WeighIn], today: LoggedDay, timeZone: TimeZone) -> WeightSeries {
        let dated = weighIns
            .map { (day: LoggedDay(date: $0.date, timeZone: timeZone), weighIn: $0) }
            .filter { $0.day <= today }
            .sorted { $0.weighIn.date < $1.weighIn.date }

        var smoothed: [DayValue] = []
        for (day, group) in Dictionary(grouping: dated, by: \.day).sorted(by: { $0.key < $1.key }) {
            let mean = group.map(\.weighIn.kilograms).mean!
            if let previous = smoothed.last {
                let weight = 1 - pow(1 - smoothing, Double(previous.day.days(to: day)))
                smoothed.append(DayValue(day: day, kilograms: previous.kilograms + weight * (mean - previous.kilograms)))
            } else {
                smoothed.append(DayValue(day: day, kilograms: mean))
            }
        }

        var series = WeightSeries(readings: [], trend: [], change: nil, hasAnyWeighIns: !dated.isEmpty, isWeekly: !(buckets.first?.isSingleDay ?? true), today: today, smoothed: smoothed)
        guard let first = buckets.first else { return series }

        var readings: [WeightReading] = []
        var trend: [WeightTrendPoint] = []
        for bucket in buckets {
            let inBucket = dated.filter { bucket.contains($0.day) }.map(\.weighIn.kilograms)
            if bucket.isSingleDay {
                for kilograms in inBucket {
                    readings.append(WeightReading(id: readings.count, bucket: bucket, kilograms: kilograms))
                }
                // Daily ranges draw the trend at each weigh-in day, and at
                // the range start so the line begins at the seeded trend.
                if (!inBucket.isEmpty || bucket == first), let value = series.trend(on: bucket.end) {
                    trend.append(WeightTrendPoint(bucket: bucket, kilograms: value))
                }
            } else {
                if let mean = inBucket.mean {
                    readings.append(WeightReading(id: readings.count, bucket: bucket, kilograms: mean))
                }
                if let value = series.trend(on: min(bucket.end, today)) {
                    trend.append(WeightTrendPoint(bucket: bucket, kilograms: value))
                }
            }
        }

        let start = series.trend(on: first.start) ?? trend.first?.kilograms
        let end = series.trend(on: today)
        let change = readings.isEmpty ? nil : start.flatMap { start in end.map { $0 - start } }
        series = WeightSeries(readings: readings, trend: trend, change: change, hasAnyWeighIns: series.hasAnyWeighIns, isWeekly: series.isWeekly, today: today, smoothed: smoothed)
        return series
    }
}

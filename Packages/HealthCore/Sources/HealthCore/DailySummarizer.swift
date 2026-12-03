import Foundation

public struct HealthSample: Equatable, Sendable {
    public let date: Date
    public let value: Double

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

public struct DailySummary: Equatable, Sendable {
    public let day: DateComponents
    public let count: Int
    public let total: Double
    public let minimum: Double
    public let maximum: Double
    public var average: Double { total / Double(count) }

    public init(day: DateComponents, count: Int, total: Double, minimum: Double, maximum: Double) {
        self.day = day
        self.count = count
        self.total = total
        self.minimum = minimum
        self.maximum = maximum
    }
}

public enum DailySummarizer {
    /// Groups samples by calendar day (in `calendar.timeZone`) and returns one
    /// summary per day, sorted by day ascending.
    public static func summarize(_ samples: [HealthSample], calendar: Calendar) -> [DailySummary] {
        let byDay = Dictionary(grouping: samples) { sample in
            calendar.dateComponents([.year, .month, .day], from: sample.date)
        }

        let summaries = byDay.map { day, daySamples in
            let values = daySamples.map(\.value)
            return DailySummary(
                day: day,
                count: values.count,
                total: values.reduce(0, +),
                minimum: values.min()!,
                maximum: values.max()!
            )
        }

        return summaries.sorted { lhs, rhs in
            calendar.date(from: lhs.day)! < calendar.date(from: rhs.day)!
        }
    }
}

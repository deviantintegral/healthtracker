import Foundation
import Testing
import HealthCore

struct WeightTrendTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!
    // Thursday 3 December 2026.
    private let today = LoggedDay(year: 2026, month: 12, day: 3)

    /// A weigh-in at 07:00 Toronto time, `daysAgo` days before today.
    private func weighIn(_ daysAgo: Int, _ kilograms: Double, hour: Int = 7) -> WeighIn {
        let date = today.adding(days: -daysAgo).start(in: toronto).addingTimeInterval(Double(hour) * 3600)
        return WeighIn(date: date, kilograms: kilograms)
    }

    private func series(_ range: TrendRange, _ weighIns: [WeighIn]) -> WeightSeries {
        WeightSeries.make(
            buckets: range.buckets(endingOn: today, firstWeekday: 1),
            weighIns: weighIns,
            today: today,
            timeZone: toronto
        )
    }

    @Test func oneWeighInIsItsOwnTrend() {
        let result = series(.week, [weighIn(2, 80)])
        #expect(result.readings.map(\.kilograms) == [80])
        #expect(result.trend.map(\.kilograms) == [80])
        #expect(result.change == 0)
        #expect(result.hasAnyWeighIns)
        #expect(result.hasWeighInsInRange)
    }

    @Test func weighInsOnOneDayAreAveragedBeforeSmoothing() {
        // Two on the day before yesterday (mean 80), then 79 yesterday.
        let result = series(.week, [weighIn(2, 79.6), weighIn(2, 80.4, hour: 21), weighIn(1, 79)])
        // Every raw weigh-in is drawn.
        #expect(result.readings.count == 3)
        // 80 + 0.1 × (79 − 80) after a one-day gap.
        #expect(close(result.trend.last?.kilograms, 79.9))
        #expect(close(result.change, -0.1))
        let selected = result.selection(for: TrendBucket(start: today.adding(days: -2), end: today.adding(days: -2), isWeek: false))
        #expect(selected.weighIns == [79.6, 80.4])
        #expect(close(selected.trendKilograms, 80))
    }

    @Test func gapsWeighTheNextDayByElapsedTime() {
        // A three-day gap weighs the new day 1 − 0.9³ = 0.271.
        let result = series(.week, [weighIn(5, 80), weighIn(2, 77)])
        #expect(close(result.trend.last?.kilograms, 80 + 0.271 * (77 - 80)))
        // Days without a weigh-in keep the last trend.
        let quiet = result.selection(for: TrendBucket(start: today, end: today, isWeek: false))
        #expect(quiet.weighIns.isEmpty)
        #expect(close(quiet.trendKilograms, 80 + 0.271 * (77 - 80)))
    }

    @Test func trendIsSeededFromHistoryBeforeTheRange() {
        // A month at 90 kg, then a single 80 kg weigh-in inside the week.
        let history = (10...40).map { weighIn($0, 90) }
        let result = series(.week, history + [weighIn(1, 80)])
        // The range's readings are only the weigh-in inside it.
        #expect(result.readings.map(\.kilograms) == [80])
        // The line starts at the true trend (90 at the range start), not at
        // the first visible weigh-in.
        #expect(result.trend.first?.bucket.start == today.adding(days: -6))
        #expect(close(result.trend.first?.kilograms, 90))
        // 90 + (1 − 0.9⁹) × (80 − 90) after a nine-day gap.
        let expected = 90 + (1 - pow(0.9, 9.0) as Double) * (80 - 90)
        #expect(close(result.trend.last?.kilograms, expected))
        #expect(close(result.change, expected - 90))
    }

    @Test func weeklyBucketsShowTheWeeksMeanAndTheTrendAtItsEnd() {
        // Previous week (22–28 Nov) and the current week (29 Nov – 3 Dec).
        let result = series(.sixMonths, [weighIn(11, 82), weighIn(9, 81), weighIn(4, 80), weighIn(0, 79)])
        #expect(result.readings.map(\.kilograms) == [81.5, 79.5])
        let previous = result.selection(for: result.readings[0].bucket)
        #expect(previous.weighIns == [81.5])
        // Trend at Saturday 28 Nov is the trend after 24 Nov's weigh-in.
        let after24 = 82 + 0.19 * (81 - 82)
        #expect(close(previous.trendKilograms, after24))
        #expect(result.trend.count == 2)
        #expect(result.trend[0].bucket.start == LoggedDay(year: 2026, month: 11, day: 22))
    }

    @Test func emptyAndOutOfRangeHistories() {
        let none = series(.month, [])
        #expect(!none.hasAnyWeighIns)
        #expect(none.change == nil)
        #expect(none.trend.isEmpty)

        let old = series(.week, [weighIn(60, 85)])
        #expect(old.hasAnyWeighIns)
        #expect(!old.hasWeighInsInRange)
    }
}

struct TrendReportTests {
    @Test func reportCombinesTheSeriesForTheRange() {
        let utc = TimeZone(identifier: "UTC")!
        let today = LoggedDay(year: 2026, month: 12, day: 3)
        let days = TrendRange.month.days(endingOn: today, firstWeekday: 2)
        var energy = NutrientValues()
        energy[.energy] = 1900
        let inputs = TrendDayInput.make(days: days, entries: [today.adding(days: -1): [energy]], goals: [], activity: [:])
        let report = TrendReport.make(
            range: .month,
            today: today,
            firstWeekday: 2,
            days: inputs,
            weighIns: [WeighIn(date: today.start(in: utc), kilograms: 70)],
            timeZone: utc
        )
        #expect(report.buckets.count == 30)
        #expect(report.loggedFood == .drawn)
        #expect(report.calories.summary.averageEatenKilocalories == 1900)
        #expect(!report.calories.hasGoal)
        #expect(report.weight.readings.count == 1)
        #expect(report.bucket(containing: today.adding(days: -3))?.start == today.adding(days: -3))
        #expect(report.bucket(containing: today.adding(days: -40)) == nil)
    }
}

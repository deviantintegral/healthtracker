import Foundation
import Testing
import HealthCore

/// Thursday 3 December 2026. Weeks start on Sunday, so the current week
/// starts on 29 November and Year's first week on 7 December 2025.
private let today = LoggedDay(year: 2026, month: 12, day: 3)
private let yearStart = LoggedDay(year: 2025, month: 12, day: 7)
private let utc = TimeZone(identifier: "UTC")!

private func day(_ year: Int, _ month: Int, _ day: Int) -> LoggedDay {
    LoggedDay(year: year, month: month, day: day)
}

private func weighIn(_ day: LoggedDay, _ kilograms: Double = 80) -> WeighIn {
    WeighIn(date: day.start(in: utc).addingTimeInterval(8 * 3600), kilograms: kilograms)
}

private func logged(_ day: LoggedDay, energy: Double, goal: Double? = nil) -> TrendDayInput {
    var values = NutrientValues()
    values[.energy] = energy
    return TrendDayInput(day: day, nutrition: DailyNutrition.total(of: [values]), goalKilocalories: goal, activeKilocalories: nil)
}

private func report(
    _ range: TrendRange,
    today: LoggedDay = today,
    days: [TrendDayInput] = [],
    weighIns: [WeighIn] = [],
    goalKilograms: Double? = nil,
    firstLoggedDay: LoggedDay? = nil
) -> TrendReport {
    TrendReport.make(
        range: range, today: today, firstWeekday: 1, days: days, weighIns: weighIns, timeZone: utc,
        goalKilograms: goalKilograms, firstLoggedDay: firstLoggedDay
    )
}

/// The All range: Year while the history fits in it, calendar months past
/// that.
struct TrendAllRangeTests {
    @Test func aHistoryThatFitsInYearIsExactlyYear() {
        #expect(TrendRange.year.buckets(endingOn: today, firstWeekday: 1).first?.start == yearStart)

        let days = [logged(today.adding(days: -40), energy: 2000, goal: 1900), logged(today.adding(days: -3), energy: 1800, goal: 1900)]
        let weighIns = [weighIn(today.adding(days: -60), 84), weighIn(today.adding(days: -2), 82)]
        // Nothing at all, a new history, and one starting on Year's very
        // first day.
        let histories: [(days: [TrendDayInput], weighIns: [WeighIn], first: LoggedDay?)] = [
            ([], [], nil),
            (days, weighIns, today.adding(days: -40)),
            (days, weighIns + [weighIn(yearStart, 90)], yearStart),
        ]
        for history in histories {
            let all = report(.all, days: history.days, weighIns: history.weighIns, goalKilograms: 75, firstLoggedDay: history.first)
            let year = report(.year, days: history.days, weighIns: history.weighIns, goalKilograms: 75, firstLoggedDay: history.first)
            #expect(all.granularity == .week)
            #expect(all.buckets == year.buckets)
            #expect(all.visibleBuckets == year.visibleBuckets)
            #expect(all.calories == year.calories)
            #expect(all.macros == year.macros)
            #expect(all.weight == year.weight)
        }

        // A new history keeps Year's four-week minimum.
        #expect(report(.all, firstLoggedDay: today.adding(days: -2)).visibleBuckets.count == 4)
        #expect(TrendRange.all.minimumVisibleBuckets == TrendRange.year.minimumVisibleBuckets)
        #expect(TrendRange.all.days(endingOn: today, firstWeekday: 1) == TrendRange.year.days(endingOn: today, firstWeekday: 1))
    }

    @Test func aHistoryStartingBeforeYearIsDrawnByCalendarMonth() {
        // One day before Year's first week.
        let first = yearStart.adding(days: -1)
        let buckets = TrendRange.all.buckets(endingOn: today, firstWeekday: 1, firstDayWithData: first)
        #expect(buckets.count == 13)
        #expect(buckets.allSatisfy { $0.granularity == .month && !$0.isSingleDay && !$0.isWeek })
        #expect(buckets.first == TrendBucket(start: day(2025, 12, 1), end: day(2025, 12, 31), granularity: .month))
        #expect(buckets[2] == TrendBucket(start: day(2026, 2, 1), end: day(2026, 2, 28), granularity: .month))
        // The current month is partial: it ends today.
        #expect(buckets.last == TrendBucket(start: day(2026, 12, 1), end: today, granularity: .month))
        // Months follow one another with no gap or overlap.
        for (earlier, later) in zip(buckets, buckets.dropFirst()) {
            #expect(earlier.end.adding(days: 1) == later.start)
            #expect(later.start.day == 1)
        }

        let days = TrendRange.all.days(endingOn: today, firstWeekday: 1, firstDayWithData: first)
        #expect(days.first == day(2025, 12, 1))
        #expect(days.last == today)
        #expect(days.count == buckets.reduce(0) { $0 + $1.days.count })
    }

    @Test func monthsSpanSeveralYearsAndLeapFebruary() {
        let buckets = TrendRange.all.buckets(endingOn: today, firstWeekday: 1, firstDayWithData: day(2024, 2, 10))
        // February 2024 to December 2026.
        #expect(buckets.count == 35)
        #expect(buckets.first == TrendBucket(start: day(2024, 2, 1), end: day(2024, 2, 29), granularity: .month))
        #expect(buckets[11] == TrendBucket(start: day(2025, 1, 1), end: day(2025, 1, 31), granularity: .month))
    }

    @Test func theChartsStartAtTheEarlierOfTheFirstWeighInAndTheFirstLoggedDay() {
        let weighedFirst = report(.all, weighIns: [weighIn(day(2024, 6, 20)), weighIn(today)], firstLoggedDay: day(2026, 3, 1))
        #expect(weighedFirst.granularity == .month)
        #expect(weighedFirst.chartStart == day(2024, 6, 1))
        // Nothing is clamped: the months already start at the data.
        #expect(weighedFirst.visibleBuckets == weighedFirst.buckets)

        let loggedFirst = report(.all, weighIns: [weighIn(today)], firstLoggedDay: day(2025, 1, 15))
        #expect(loggedFirst.chartStart == day(2025, 1, 1))

        // Weigh-ins after today and food logged ahead don't count.
        let ahead = report(.all, weighIns: [weighIn(today.adding(days: 3))], firstLoggedDay: today.adding(days: 2))
        #expect(ahead.granularity == .week)
        #expect(ahead.visibleBuckets.count == 4)
    }

    @Test func otherRangesIgnoreTheFirstDayWithData() {
        for range in TrendRange.allCases where range != .all {
            #expect(range.buckets(endingOn: today, firstWeekday: 1, firstDayWithData: day(2020, 1, 1))
                == range.buckets(endingOn: today, firstWeekday: 1))
            #expect(range.fixedFirstDay(endingOn: today, firstWeekday: 1) == range.buckets(endingOn: today, firstWeekday: 1).first?.start)
            #expect(range.bucketCount == range.buckets(endingOn: today, firstWeekday: 1).count)
        }
        #expect(TrendRange.all.fixedFirstDay(endingOn: today, firstWeekday: 1) == nil)
        #expect(TrendRange.all.bucketCount == nil)
    }

    @Test func aMonthAveragesItsLoggedDaysAndLeavesTodayOut() {
        let days = [
            logged(day(2025, 10, 5), energy: 2000, goal: 1800),
            logged(day(2025, 10, 20), energy: 1600, goal: 1800),
            logged(day(2026, 12, 1), energy: 2200, goal: 1800),
            logged(today, energy: 400, goal: 1800),
        ]
        let all = report(.all, days: days, firstLoggedDay: day(2025, 10, 5))
        #expect(all.granularity == .month)
        #expect(all.buckets.count == 15)
        #expect(close(all.calories.points.first?.eatenKilocalories, 1800))
        // A month with nothing logged is a gap.
        #expect(all.calories.points[1].eatenKilocalories == nil)
        #expect(!all.macros.points[1].isLogged)
        // The current month leaves today out; so does the summary.
        #expect(close(all.calories.points.last?.eatenKilocalories, 2200))
        #expect(close(all.calories.summary.averageEatenKilocalories, (2000 + 1600 + 2200) / 3))
        #expect(all.calories.summary.daysWithBudget == 3)
        #expect(all.calories.summary.daysOnBudget == 1)
        #expect(all.loggedFood == .drawn)
    }

    /// Weekly and monthly averages leave today out, so a first day of
    /// logging has nothing to draw there, but it isn't "nothing logged".
    @Test func onlyTodayLoggedIsNotNothingLogged() {
        let days = [logged(today, energy: 736)]
        for range in [TrendRange.week, .month] {
            #expect(report(range, days: days, firstLoggedDay: today).loggedFood == .drawn)
        }
        for range in [TrendRange.sixMonths, .year, .all] {
            #expect(report(range, days: days, firstLoggedDay: today).loggedFood == .onlyToday)
            #expect(report(range, days: [], firstLoggedDay: nil).loggedFood == .nothing)
            // One finished day is enough to draw.
            let two = days + [logged(today.adding(days: -1), energy: 1800)]
            #expect(report(range, days: two, firstLoggedDay: today.adding(days: -1)).loggedFood == .drawn)
        }
    }

    @Test func onTheFirstOfAMonthTheCurrentMonthHoldsOnlyToday() {
        let first = day(2026, 12, 1)
        let all = report(.all, today: first, days: [logged(first, energy: 500)], firstLoggedDay: day(2025, 6, 1))
        #expect(all.buckets.last == TrendBucket(start: first, end: first, granularity: .month))
        // Still a month, so today is left out of its average.
        #expect(all.calories.points.last?.eatenKilocalories == nil)
    }

    @Test func weightIsAMonthlyAverageWithTheTrendAtEachMonthEnd() {
        let weighIns = [
            weighIn(day(2025, 3, 10), 90), weighIn(day(2025, 3, 20), 88),
            weighIn(day(2026, 11, 30), 81), weighIn(today, 80),
        ]
        let all = report(.all, weighIns: weighIns, goalKilograms: 60)
        let weight = all.weight
        // March 2025 and November and December 2026.
        #expect(weight.readings.map(\.bucket.start) == [day(2025, 3, 1), day(2026, 11, 1), day(2026, 12, 1)])
        #expect(close(weight.readings.first?.kilograms, 89))
        // The trend carries through months without weigh-ins.
        #expect(weight.trend.count == all.buckets.count)
        #expect(weight.trend[1].kilograms == weight.trend[0].kilograms)
        // The change runs from the first month's trend to today's.
        let end = weight.trendKilograms(on: today)
        #expect(close(weight.change, end! - weight.trend[0].kilograms))

        // Like the weekly ranges, the y-axis shows the whole gap to a far goal.
        #expect(weight.goalEdge == nil)
        #expect(weight.chartRangeKilograms?.contains(60) == true)

        // A chosen month: its average and the trend at its end.
        let march = weight.selection(for: all.buckets[0])
        #expect(march.weighIns.count == 1)
        #expect(close(march.weighIns.first, 89))
        #expect(march.trendKilograms == weight.trendKilograms(on: day(2025, 3, 31)))
    }

    @Test func theInspectorStepsByMonth() throws {
        let all = report(.all, firstLoggedDay: day(2025, 8, 15))
        let latest = try #require(all.inspectedBucket(nil))
        #expect(latest.start == day(2026, 12, 1))
        #expect(all.bucket(after: latest) == nil)
        let november = try #require(all.bucket(before: latest))
        #expect(november == TrendBucket(start: day(2026, 11, 1), end: day(2026, 11, 30), granularity: .month))
        #expect(all.bucket(after: november) == latest)
        #expect(all.bucket(before: all.buckets[0]) == nil)
        #expect(all.bucket(containing: day(2025, 8, 31)) == all.buckets[0])
        // A week kept from another range isn't one of All's buckets.
        #expect(all.inspectedBucket(TrendBucket(start: day(2026, 11, 22), end: day(2026, 11, 28), granularity: .week)) == latest)
    }
}

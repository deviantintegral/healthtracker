import Foundation
import Testing
import HealthCore

/// Thursday 3 December 2026. Weeks start on Sunday, so the current week
/// starts on 29 November.
private let today = LoggedDay(year: 2026, month: 12, day: 3)
private let utc = TimeZone(identifier: "UTC")!

private func weighIn(_ day: LoggedDay, _ kilograms: Double = 80) -> WeighIn {
    WeighIn(date: day.start(in: utc).addingTimeInterval(8 * 3600), kilograms: kilograms)
}

private func report(
    _ range: TrendRange,
    days: [TrendDayInput] = [],
    weighIns: [WeighIn] = [],
    firstLoggedDay: LoggedDay? = nil
) -> TrendReport {
    TrendReport.make(
        range: range, today: today, firstWeekday: 1, days: days, weighIns: weighIns, timeZone: utc,
        firstLoggedDay: firstLoggedDay
    )
}

/// Where the charts start when the user's history starts inside the range.
struct TrendClampTests {
    @Test func historyBeforeTheRangeOrNoDataDrawsEveryBucket() {
        let empty = report(.year)
        #expect(empty.visibleBuckets == empty.buckets)

        let weighedEarlier = report(.month, weighIns: [weighIn(today.adding(days: -200))], firstLoggedDay: today.adding(days: -3))
        #expect(weighedEarlier.visibleBuckets == weighedEarlier.buckets)

        // The range's first day itself is not "inside" it.
        let month = report(.month, firstLoggedDay: today.adding(days: -29))
        #expect(month.visibleBuckets == month.buckets)
        #expect(month.chartStart == month.buckets.first?.start)

        // Anywhere in a weekly range's first week counts the same.
        let sixMonths = report(.sixMonths)
        let inFirstWeek = report(.sixMonths, firstLoggedDay: sixMonths.buckets[0].start.adding(days: 4))
        #expect(inFirstWeek.visibleBuckets == inFirstWeek.buckets)
    }

    @Test func startsAtTheEarlierOfTheFirstWeighInAndTheFirstLoggedDay() {
        let weighedFirst = report(.month, weighIns: [weighIn(today.adding(days: -20)), weighIn(today)], firstLoggedDay: today.adding(days: -12))
        #expect(weighedFirst.chartStart == today.adding(days: -20))
        #expect(weighedFirst.visibleBuckets.count == 21)
        #expect(weighedFirst.visibleBuckets == Array(weighedFirst.buckets.suffix(21)))

        let loggedFirst = report(.month, weighIns: [weighIn(today.adding(days: -12))], firstLoggedDay: today.adding(days: -20))
        #expect(loggedFirst.chartStart == today.adding(days: -20))

        let onlyWeighIns = report(.month, weighIns: [weighIn(today.adding(days: -9))])
        #expect(onlyWeighIns.chartStart == today.adding(days: -9))
    }

    @Test func goalsAndActiveEnergyAloneDoNotCount() {
        // A goal and Active Energy on every day, food and a weigh-in only
        // from ten days ago.
        let month = TrendRange.month.days(endingOn: today, firstWeekday: 1)
        let days = month.map { TrendDayInput(day: $0, nutrition: nil, goalKilocalories: 2000, activeKilocalories: 300) }
        let clamped = report(.month, days: days, firstLoggedDay: today.adding(days: -10))
        #expect(clamped.chartStart == today.adding(days: -10))

        let nothingLogged = report(.month, days: days)
        #expect(nothingLogged.visibleBuckets == nothingLogged.buckets)
    }

    @Test func keepsAMinimumSpan() {
        // Two days of history: Month still draws 7 days, the weekly ranges 4 weeks.
        let month = report(.month, firstLoggedDay: today.adding(days: -1))
        #expect(month.visibleBuckets.count == 7)
        #expect(month.chartStart == today.adding(days: -6))

        for range in [TrendRange.sixMonths, .year] {
            let weekly = report(range, firstLoggedDay: today.adding(days: -1))
            #expect(weekly.visibleBuckets.count == 4)
            #expect(weekly.chartStart == LoggedDay(year: 2026, month: 11, day: 8))
            #expect(weekly.visibleBuckets.last == weekly.buckets.last)
        }

        // Food logged ahead for a later day is still a new history.
        let ahead = report(.year, firstLoggedDay: today.adding(days: 2))
        #expect(ahead.visibleBuckets.count == 4)

        #expect(TrendRange.week.minimumVisibleBuckets == nil)
        #expect(TrendRange.month.minimumVisibleBuckets == 7)
        #expect(TrendRange.sixMonths.minimumVisibleBuckets == 4)
        #expect(TrendRange.year.minimumVisibleBuckets == 4)
    }

    @Test func aWeeklyRangeStartsAtTheWeekHoldingTheFirstDay() {
        // Wednesday 9 September 2026 is in the week of Sunday 6 September.
        let year = report(.year, firstLoggedDay: LoggedDay(year: 2026, month: 9, day: 9))
        #expect(year.chartStart == LoggedDay(year: 2026, month: 9, day: 6))
        #expect(year.visibleBuckets.first?.isWeek == true)
        #expect(year.visibleBuckets.count == 13)
        #expect(year.buckets.count == 52)
    }

    @Test func weekIsNeverClamped() {
        let week = report(.week, weighIns: [weighIn(today)], firstLoggedDay: today)
        #expect(week.visibleBuckets == week.buckets)
        #expect(week.visibleBuckets.count == 7)
    }

    @Test func theInspectorStepsThroughTheDrawnBucketsOnly() throws {
        let year = report(.year, firstLoggedDay: today.adding(days: -60))
        let visible = year.visibleBuckets
        let firstVisible = try #require(visible.first)
        let hidden = try #require(year.buckets.first)
        #expect(hidden != firstVisible)

        #expect(year.bucket(before: firstVisible) == nil)
        #expect(year.bucket(after: firstVisible) == visible[1])
        #expect(year.bucket(before: visible[1]) == firstVisible)
        // A bucket before the start is never inspected, stepped from or chosen.
        #expect(year.inspectedBucket(hidden) == visible.last)
        #expect(year.bucket(after: hidden) == nil)
        #expect(year.bucket(containing: hidden.start) == nil)
        #expect(year.bucket(containing: firstVisible.end) == firstVisible)
        #expect(!year.isVisible(hidden))
        #expect(year.isVisible(firstVisible))
    }

    @Test func clampingChangesNoNumber() {
        var eaten = NutrientValues()
        eaten[.energy] = 1900
        eaten[.protein] = 90
        eaten[.totalCarbohydrate] = 210
        eaten[.totalFat] = 70
        let first = today.adding(days: -40)
        let days = TrendRange.year.days(endingOn: today, firstWeekday: 1).map { day in
            TrendDayInput(
                day: day,
                nutrition: day >= first ? DailyNutrition.total(of: [eaten]) : nil,
                goalKilocalories: 2000,
                activeKilocalories: 250
            )
        }
        let weighIns = [weighIn(today.adding(days: -30), 82), weighIn(today.adding(days: -10), 81), weighIn(today, 80.4)]

        for range in TrendRange.allCases {
            let plain = report(range, days: days, weighIns: weighIns)
            let clamped = report(range, days: days, weighIns: weighIns, firstLoggedDay: first)
            #expect(clamped.buckets == plain.buckets)
            #expect(clamped.calories == plain.calories)
            #expect(clamped.macros == plain.macros)
            #expect(clamped.weight == plain.weight)
            #expect(clamped.calories.summary == plain.calories.summary)
            #expect(clamped.macros.shares == plain.macros.shares)
            #expect(clamped.weight.change == plain.weight.change)
        }
        // The first logged day is what moved the start (the first weigh-in is later).
        #expect(report(.year, days: days, weighIns: weighIns, firstLoggedDay: first).chartStart
            < report(.year, days: days, weighIns: weighIns).chartStart)
    }
}

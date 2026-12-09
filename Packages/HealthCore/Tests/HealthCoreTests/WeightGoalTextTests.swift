import Foundation
import Testing
import HealthCore

struct WeightGoalTextTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let locale = Locale(identifier: "en_CA")
    private let today = LoggedDay(year: 2026, month: 12, day: 9)

    private func text(
        _ kilograms: Double?, _ date: WeightGoalSummary.DisplayDate? = nil, reached: Bool = false,
        unreachable: WeightGoalSummary.Unreachable? = nil, unit: SiriAnswers.WeightUnit = .kilograms,
        style: WeightGoalText.Style = .compact
    ) -> String? {
        WeightGoalText.progress(
            weightToGoKilograms: kilograms, date: date, isReached: reached, unreachable: unreachable,
            unit: unit, today: today, style: style, timeZone: toronto, locale: locale
        )
    }

    @Test func targetDateIsPrefixedWithBy() {
        let date = WeightGoalSummary.DisplayDate.target(LoggedDay(year: 2026, month: 12, day: 31))
        #expect(text(2.4, date) == "2.4 kg to go · by Dec 31")
    }

    @Test func projectedDateIsLabelled() {
        let date = WeightGoalSummary.DisplayDate.projected(LoggedDay(year: 2026, month: 12, day: 30))
        #expect(text(2.4, date) == "2.4 kg to go · Projected Dec 30")
    }

    @Test func aDateInAnotherYearShowsTheYear() {
        let date = WeightGoalSummary.DisplayDate.projected(LoggedDay(year: 2027, month: 3, day: 12))
        #expect(text(2.4, date) == "2.4 kg to go · Projected Mar 12, 2027")
    }

    @Test func poundsConvert() {
        let date = WeightGoalSummary.DisplayDate.projected(LoggedDay(year: 2026, month: 12, day: 30))
        #expect(text(1.0, date, unit: .pounds) == "2.2 lb to go · Projected Dec 30")
    }

    @Test func reachedIgnoresTheRest() {
        #expect(text(0.2, reached: true) == "Goal Reached")
    }

    @Test func noDateOrReason() {
        #expect(text(2.4) == "2.4 kg to go")
        #expect(text(2.4, unreachable: .notMovingTowardsGoal) == "2.4 kg to go · No projected date")
        #expect(text(2.4, unreachable: .moreThanTwoYears) == "2.4 kg to go · Over 2 years away")
    }

    @Test func nothingWithoutADistance() {
        #expect(text(nil) == nil)
    }

    @Test func spokenStyleUsesWordsAndCommas() {
        let target = WeightGoalSummary.DisplayDate.target(LoggedDay(year: 2027, month: 3, day: 12))
        #expect(text(2.4, target, style: .spoken) == "2.4 kilograms to go, by March 12, 2027")
        let projected = WeightGoalSummary.DisplayDate.projected(LoggedDay(year: 2026, month: 12, day: 30))
        #expect(text(1.0, projected, unit: .pounds, style: .spoken) == "2.2 pounds to go, projected December 30")
        #expect(text(0, reached: true, style: .spoken) == "Goal reached")
    }

    @Test func summaryConvenience() {
        let summary = WeightGoalSummary(
            goalKilograms: 70, weightToGoKilograms: 2.4,
            date: .target(LoggedDay(year: 2026, month: 12, day: 31)), isReached: false
        )
        #expect(WeightGoalText.progress(summary, unit: .kilograms, today: today, timeZone: toronto, locale: locale) == "2.4 kg to go · by Dec 31")
    }

    @Test func goalWeightText() {
        #expect(WeightGoalText.goal(70, unit: .kilograms, locale: locale) == "70.0 kg")
    }
}

struct WeightChartRangeTests {
    private let today = LoggedDay(year: 2026, month: 12, day: 3)
    private let toronto = TimeZone(identifier: "America/Toronto")!

    private func series(goal: Double?) -> WeightSeries {
        let date = today.adding(days: -1).start(in: toronto).addingTimeInterval(7 * 3600)
        var result = WeightSeries.make(
            buckets: TrendRange.week.buckets(endingOn: today, firstWeekday: 1),
            weighIns: [WeighIn(date: date, kilograms: 80)], today: today, timeZone: toronto
        )
        result.goalKilograms = goal
        return result
    }

    @Test func noRangeWithoutAGoal() {
        #expect(series(goal: nil).chartRangeKilograms == nil)
    }

    @Test func rangeSpansDataAndGoalWithMargin() throws {
        let range = try #require(series(goal: 70).chartRangeKilograms)
        #expect(range.lowerBound < 70)
        #expect(range.upperBound > 80)
    }

    @Test func aGoalInsideTheDataStillGetsARange() throws {
        let range = try #require(series(goal: 80.2).chartRangeKilograms)
        #expect(range.contains(80) && range.contains(80.2))
    }
}

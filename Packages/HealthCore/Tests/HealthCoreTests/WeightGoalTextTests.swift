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

    private func trendText(
        _ kilograms: Double?, _ date: WeightGoalSummary.DisplayDate? = nil, reached: Bool = false,
        unreachable: WeightGoalSummary.Unreachable? = nil, trend: Double = 79.6,
        unit: SiriAnswers.WeightUnit = .kilograms, style: WeightGoalText.Style = .compact
    ) -> String? {
        WeightGoalText.progress(
            weightToGoKilograms: kilograms, date: date, isReached: reached, unreachable: unreachable,
            trendKilograms: trend, unit: unit, today: today, style: style, timeZone: toronto, locale: locale
        )
    }

    @Test func progressNamesTheTrendWeightInEveryState() {
        let target = WeightGoalSummary.DisplayDate.target(LoggedDay(year: 2027, month: 3, day: 12))
        let projected = WeightGoalSummary.DisplayDate.projected(LoggedDay(year: 2026, month: 12, day: 30))
        #expect(trendText(4.6, target) == "Trend 79.6 kg · 4.6 kg to go · by Mar 12, 2027")
        #expect(trendText(4.6, projected) == "Trend 79.6 kg · 4.6 kg to go · Projected Dec 30")
        #expect(trendText(4.6) == "Trend 79.6 kg · 4.6 kg to go")
        #expect(trendText(4.6, unreachable: .notMovingTowardsGoal) == "Trend 79.6 kg · 4.6 kg to go · No projected date")
        #expect(trendText(0.2, reached: true, trend: 75.2) == "Goal Reached · Trend 75.2 kg")
        #expect(trendText(1.0, projected, trend: 80, unit: .pounds) == "Trend 176.4 lb · 2.2 lb to go · Projected Dec 30")
        #expect(trendText(nil) == nil)

        #expect(trendText(4.6, target, style: .spoken) == "Trend weight 79.6 kilograms, 4.6 kilograms to go, by March 12, 2027")
        #expect(trendText(0.2, reached: true, trend: 75.2, style: .spoken) == "Goal reached, trend weight 75.2 kilograms")
    }

    @Test func summaryIncludesTheTrendUnlessAskedNotTo() {
        let summary = WeightGoalSummary(
            goalKilograms: 75, weightToGoKilograms: 4.6,
            date: .target(LoggedDay(year: 2026, month: 12, day: 31)), isReached: false,
            startKilograms: 82, trendKilograms: 79.6
        )
        #expect(WeightGoalText.progress(summary, unit: .kilograms, today: today, timeZone: toronto, locale: locale)
            == "Trend 79.6 kg · 4.6 kg to go · by Dec 31")
        #expect(WeightGoalText.progress(summary, unit: .kilograms, today: today, includesTrend: false, timeZone: toronto, locale: locale)
            == "4.6 kg to go · by Dec 31")
    }

    @Test func changeLineFromTheStartWeight() {
        func change(_ start: Double, _ trend: Double, unit: SiriAnswers.WeightUnit = .kilograms, style: WeightGoalText.Style = .compact) -> String {
            WeightGoalText.change(fromKilograms: start, toKilograms: trend, unit: unit, style: style, locale: locale)
        }
        #expect(change(82, 79.6) == "Down 2.4 kg from 82.0 kg")
        #expect(change(82, 82.8) == "Up 0.8 kg from 82.0 kg")
        #expect(change(82, 82.02) == "No change from 82.0 kg")
        #expect(change(82, 79.6, style: .spoken) == "Down 2.4 kilograms from 82.0 kilograms")
        // 82 kg = 180.8 lb, 79.6 kg = 175.5 lb: the difference of the shown values.
        #expect(change(82, 79.6, unit: .pounds) == "Down 5.3 lb from 180.8 lb")

        let summary = WeightGoalSummary(goalKilograms: 75, weightToGoKilograms: 4.6, date: nil, isReached: false, startKilograms: 82, trendKilograms: 79.6)
        #expect(WeightGoalText.change(summary, unit: .kilograms, locale: locale) == "Down 2.4 kg from 82.0 kg")
        let noTrend = WeightGoalSummary(goalKilograms: 75, weightToGoKilograms: nil, date: nil, isReached: false, startKilograms: 82)
        #expect(WeightGoalText.change(noTrend, unit: .kilograms, locale: locale) == nil)
    }

    @Test func goalWeightText() {
        #expect(WeightGoalText.goal(70, unit: .kilograms, locale: locale) == "70.0 kg")
    }
}

/// The weight chart's y-axis: detail on Week and Month, the full gap to the
/// Goal Weight on 6 Months and Year.
struct WeightChartRangeTests {
    private let today = LoggedDay(year: 2026, month: 12, day: 3)
    private let toronto = TimeZone(identifier: "America/Toronto")!

    /// Weigh-ins `daysAgo` days back, oldest first.
    private func series(_ range: TrendRange = .month, weighIns: [(daysAgo: Int, kilograms: Double)] = [(1, 80)], goal: Double?) -> WeightSeries {
        var result = WeightSeries.make(
            buckets: range.buckets(endingOn: today, firstWeekday: 1),
            weighIns: weighIns.map {
                WeighIn(date: today.adding(days: -$0.daysAgo).start(in: toronto).addingTimeInterval(7 * 3600), kilograms: $0.kilograms)
            },
            today: today, timeZone: toronto
        )
        result.goalKilograms = goal
        return result
    }

    /// 82 kg down to 79 kg over three weeks, as the Weight Goal UI seed.
    private let losing: [(daysAgo: Int, kilograms: Double)] = [(21, 82), (14, 81), (7, 80), (0, 79)]

    @Test func noRangeOrEdgeWithoutAGoal() {
        for range in TrendRange.allCases {
            #expect(series(range, weighIns: losing, goal: nil).chartRangeKilograms == nil)
            #expect(series(range, weighIns: losing, goal: nil).goalEdge == nil)
        }
        // Nor without data to draw.
        #expect(series(weighIns: [], goal: 75).chartRangeKilograms == nil)
        #expect(series(weighIns: [], goal: 75).goalEdge == nil)
    }

    @Test func aNearGoalOnADailyRangeIsOnTheChart() throws {
        // Data spans 3 kg (79 to 82); a 77 kg goal makes it 5, under twice.
        let inAWeek: [(daysAgo: Int, kilograms: Double)] = [(6, 82), (3, 80.5), (0, 79)]
        for (range, weighIns) in [(TrendRange.week, inAWeek), (.month, losing)] {
            let near = series(range, weighIns: weighIns, goal: 77)
            let axis = try #require(near.chartRangeKilograms)
            #expect(axis.contains(77) && axis.contains(82))
            #expect(axis.lowerBound < 77 && axis.upperBound > 82)
            #expect(near.goalEdge == nil)
        }
        // Exactly twice the span is still on the chart.
        #expect(series(weighIns: [(7, 82), (0, 79)], goal: 76).goalEdge == nil)
    }

    @Test func aFarGoalOnADailyRangeIsLeftOutAndNamedAtItsEdge() throws {
        // 75 kg makes the span 7, more than twice 3.
        let below = series(weighIns: losing, goal: 75)
        let axis = try #require(below.chartRangeKilograms)
        #expect(below.goalEdge == .below)
        #expect(!axis.contains(75))
        // The data fits with a margin: 79 to 82, plus at least 0.5 kg.
        #expect(axis.lowerBound <= 78.5 && axis.lowerBound > 77.5)
        #expect(axis.upperBound >= 82.5 && axis.upperBound < 83.5)

        let above = series(weighIns: [(21, 60), (14, 60.5), (0, 61)], goal: 68)
        #expect(above.goalEdge == .above)
        #expect(try #require(above.chartRangeKilograms).upperBound < 68)
    }

    @Test func weeklyRangesAlwaysSpanDataAndGoal() throws {
        for range in [TrendRange.sixMonths, .year] {
            let far = series(range, weighIns: losing, goal: 60)
            let axis = try #require(far.chartRangeKilograms)
            #expect(axis.lowerBound < 60 && axis.upperBound > 82)
            #expect(far.goalEdge == nil)
        }
    }

    @Test func oneWeighInCountsAsAOneKilogramSpan() throws {
        // Within 2 kg of the only weigh-in: shown.
        let near = series(goal: 78.5)
        #expect(near.goalEdge == nil)
        #expect(try #require(near.chartRangeKilograms).contains(78.5))

        let far = series(goal: 70)
        #expect(far.goalEdge == .below)
        let axis = try #require(far.chartRangeKilograms)
        #expect(axis.contains(80) && !axis.contains(70))
        #expect(axis.lowerBound < axis.upperBound)
    }

    @Test func aGoalInsideTheDataIsOnTheChart() throws {
        let inside = series(weighIns: losing, goal: 80.2)
        #expect(inside.goalEdge == nil)
        let axis = try #require(inside.chartRangeKilograms)
        #expect(axis.contains(79) && axis.contains(82))
    }
}

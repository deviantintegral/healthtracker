import Foundation
import Testing
import HealthCore

private func day(_ year: Int, _ month: Int, _ day: Int) -> LoggedDay {
    LoggedDay(year: year, month: month, day: day)
}

private func logged(energy: Double? = nil, protein: Double? = nil) -> DailyNutritionTotal {
    var values = NutrientValues()
    values[.energy] = energy
    values[.protein] = protein
    return DailyNutrition.total(of: [values])
}

/// Today is the locale's first weekday, so the current week holds only
/// today. It is still a week, not a day: the bucket's length alone can't
/// tell them apart.
struct FirstWeekdayTrendTests {
    private let utc = TimeZone(identifier: "UTC")!

    /// Sunday 29 November 2026 with Sunday-first weeks, and Monday
    /// 30 November 2026 with Monday-first weeks.
    static let cases: [(today: LoggedDay, firstWeekday: Int)] = [
        (day(2026, 11, 29), 1),
        (day(2026, 11, 30), 2),
    ]

    @Test(arguments: [0, 1])
    func currentWeekIsAWeek(_ index: Int) {
        let (today, firstWeekday) = Self.cases[index]
        #expect(today.weekday == firstWeekday)
        for range in [TrendRange.sixMonths, .year] {
            let current = range.buckets(endingOn: today, firstWeekday: firstWeekday).last!
            #expect(current.start == today)
            #expect(current.end == today)
            #expect(current.isWeek)
            #expect(!current.isSingleDay)
        }
        #expect(TrendRange.week.buckets(endingOn: today, firstWeekday: firstWeekday).allSatisfy { $0.isSingleDay })
    }

    @Test(arguments: [0, 1])
    func todaysPartialLogIsNotTheWeeksAverage(_ index: Int) {
        let (today, firstWeekday) = Self.cases[index]
        let buckets = TrendRange.sixMonths.buckets(endingOn: today, firstWeekday: firstWeekday)
        let days = [
            TrendDayInput(day: today.adding(days: -1), nutrition: logged(energy: 2000), goalKilocalories: 2000, activeKilocalories: nil),
            TrendDayInput(day: today, nutrition: logged(energy: 300), goalKilocalories: 2000, activeKilocalories: nil),
        ]
        let series = CalorieSeries.make(buckets: buckets, days: days, today: today)
        // The current week has no complete day yet: a gap, not a 300 kcal dip.
        #expect(series.points.last?.eatenKilocalories == nil)
        #expect(series.point(containing: today.adding(days: -1))?.eatenKilocalories == 2000)
    }

    @Test(arguments: [0, 1])
    func weightDrawsTheWeekAndTheTrendThroughToday(_ index: Int) {
        let (today, firstWeekday) = Self.cases[index]
        let buckets = TrendRange.sixMonths.buckets(endingOn: today, firstWeekday: firstWeekday)
        let midnight = today.start(in: utc)
        let weighIns = [
            WeighIn(date: midnight.addingTimeInterval(-3 * 86_400 + 7 * 3600), kilograms: 82),
            WeighIn(date: midnight.addingTimeInterval(7 * 3600), kilograms: 80),
            WeighIn(date: midnight.addingTimeInterval(20 * 3600), kilograms: 81),
        ]
        let series = WeightSeries.make(buckets: buckets, weighIns: weighIns, today: today, timeZone: utc)
        let current = buckets.last!
        // One weekly average, not each weigh-in.
        #expect(series.readings.filter { $0.bucket == current }.map(\.kilograms) == [80.5])
        // The trend line reaches the current week: a three-day gap weighs
        // today's mean 1 − 0.9³.
        #expect(series.trend.last?.bucket == current)
        #expect(close(series.trend.last?.kilograms, 82 + (1 - pow(0.9, 3.0) as Double) * (80.5 - 82)))
    }
}

struct MissingEnergyTests {
    private let today = day(2026, 12, 3)

    @Test func aDayWithoutEnergyIsUnknownNotZero() {
        let buckets = TrendRange.week.buckets(endingOn: today, firstWeekday: 1)
        let days = [
            // Logged, but no entry listed energy.
            TrendDayInput(day: day(2026, 12, 1), nutrition: logged(protein: 30), goalKilocalories: 2000, activeKilocalories: nil),
            TrendDayInput(day: day(2026, 12, 2), nutrition: logged(energy: 2500), goalKilocalories: 2000, activeKilocalories: nil),
        ]
        #expect(days[0].isLogged)
        #expect(days[0].eatenKilocalories == nil)
        let series = CalorieSeries.make(buckets: buckets, days: days, today: today)
        #expect(series.point(containing: day(2026, 12, 1))?.eatenKilocalories == nil)
        #expect(series.summary.averageEatenKilocalories == 2500)
        // The unknown day is neither on nor over budget.
        #expect(series.summary.daysOnBudget == 0)
        #expect(series.summary.daysWithBudget == 1)
    }
}

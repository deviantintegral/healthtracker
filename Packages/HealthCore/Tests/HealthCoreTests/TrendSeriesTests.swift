import Foundation
import Testing
import HealthCore

private func day(_ year: Int, _ month: Int, _ day: Int) -> LoggedDay {
    LoggedDay(year: year, month: month, day: day)
}

private func nutrition(energy: Double? = nil, protein: Double? = nil, carbohydrate: Double? = nil, fat: Double? = nil) -> NutrientValues {
    var values = NutrientValues()
    values[.energy] = energy
    values[.protein] = protein
    values[.totalCarbohydrate] = carbohydrate
    values[.totalFat] = fat
    return values
}

/// Whether `value` is within a rounding error of `expected`.
func close(_ value: Double?, _ expected: Double) -> Bool {
    guard let value else { return false }
    return abs(value - expected) < 1e-9
}

struct TrendRangeTests {
    // Thursday 3 December 2026.
    private let today = day(2026, 12, 3)

    @Test func dailyRangesEndTodayWithOneBucketPerDay() {
        let week = TrendRange.week.buckets(endingOn: today, firstWeekday: 1)
        #expect(week.count == 7)
        #expect(week.first?.start == day(2026, 11, 27))
        #expect(week.last == TrendBucket(start: today, end: today, isWeek: false))
        #expect(week.allSatisfy { $0.start == $0.end })

        let month = TrendRange.month.buckets(endingOn: today, firstWeekday: 1)
        #expect(month.count == 30)
        #expect(month.first?.start == day(2026, 11, 4))
        #expect(TrendRange.month.days(endingOn: today, firstWeekday: 1).count == 30)
    }

    @Test func weeklyRangesEndWithTheCurrentPartialWeek() {
        let sixMonths = TrendRange.sixMonths.buckets(endingOn: today, firstWeekday: 1)
        #expect(sixMonths.count == 26)
        // Weeks start on Sunday: the current week is Sunday 29 Nov to today.
        #expect(sixMonths.last == TrendBucket(start: day(2026, 11, 29), end: today, isWeek: true))
        #expect(sixMonths.last?.days.count == 5)
        #expect(sixMonths[24] == TrendBucket(start: day(2026, 11, 22), end: day(2026, 11, 28), isWeek: true))
        #expect(sixMonths.first?.start == day(2026, 6, 7))
        #expect(sixMonths.first?.start.weekday == 1)

        let year = TrendRange.year.buckets(endingOn: today, firstWeekday: 1)
        #expect(year.count == 52)
        let days = TrendRange.year.days(endingOn: today, firstWeekday: 1)
        #expect(days.first == year.first?.start)
        #expect(days.last == today)
        #expect(days.count == 51 * 7 + 5)
    }

    @Test func mondayFirstWeeksAndAWeekAcrossTheYearBoundary() {
        // Friday 1 January 2027; with Monday-first weeks the week began on
        // Monday 28 December 2026.
        let newYear = day(2027, 1, 1)
        let buckets = TrendRange.sixMonths.buckets(endingOn: newYear, firstWeekday: 2)
        #expect(buckets.last == TrendBucket(start: day(2026, 12, 28), end: newYear, isWeek: true))
        #expect(buckets[24] == TrendBucket(start: day(2026, 12, 21), end: day(2026, 12, 27), isWeek: true))
        #expect(buckets.allSatisfy { $0.start.weekday == 2 })
        // A Monday is the first day of its own week.
        let monday = day(2027, 1, 4)
        #expect(TrendRange.sixMonths.buckets(endingOn: monday, firstWeekday: 2).last == TrendBucket(start: monday, end: monday, isWeek: true))
    }

    @Test func dayArithmetic() {
        #expect(day(2026, 12, 3).weekday == 5)  // Thursday
        #expect(day(2026, 12, 28).days(to: day(2027, 1, 3)) == 6)
        #expect(day(2027, 1, 3).days(to: day(2026, 12, 28)) == -6)
        // Spans a DST change in most zones; computed in UTC, so exact.
        #expect(day(2026, 3, 1).days(to: day(2026, 4, 1)) == 31)
    }
}

struct CalorieSeriesTests {
    private let today = day(2026, 12, 3)

    private func input(_ d: LoggedDay, eaten: Double?, goal: Double? = 2000, active: Double? = nil) -> TrendDayInput {
        TrendDayInput(
            day: d,
            nutrition: eaten.map { DailyNutrition.total(of: [nutrition(energy: $0)]) },
            goalKilocalories: goal,
            activeKilocalories: active
        )
    }

    @Test func dailyPointsHaveEatenBudgetAndGoal() {
        let buckets = TrendRange.week.buckets(endingOn: today, firstWeekday: 1)
        let days = [
            input(day(2026, 11, 27), eaten: 1800, active: 400),
            input(day(2026, 11, 28), eaten: nil, active: 300),   // nothing logged
            input(day(2026, 11, 29), eaten: 2100, goal: nil),    // no goal yet
            input(day(2026, 11, 30), eaten: 1900),               // no activity
            input(today, eaten: 600, active: 100),
        ]
        let series = CalorieSeries.make(buckets: buckets, days: days, today: today)
        #expect(series.points.count == 7)
        let first = series.points[0]
        #expect(first.eatenKilocalories == 1800)
        #expect(first.budgetKilocalories == 2400)
        #expect(first.goalKilocalories == 2000)
        // Unlogged: a gap, never zero. The budget still exists.
        #expect(series.points[1].eatenKilocalories == nil)
        #expect(series.points[1].budgetKilocalories == 2300)
        // No goal: no budget.
        #expect(series.points[2].budgetKilocalories == nil)
        // Missing activity counts as 0.
        #expect(series.points[3].budgetKilocalories == 2000)
        // Today's bar is drawn.
        #expect(series.point(containing: today)?.eatenKilocalories == 600)
        #expect(series.hasGoal)
    }

    @Test func summarySkipsUnloggedDaysAndToday() {
        let buckets = TrendRange.week.buckets(endingOn: today, firstWeekday: 1)
        let days = [
            input(day(2026, 11, 27), eaten: 1800, active: 400),  // budget 2400, on
            input(day(2026, 11, 28), eaten: nil, active: 300),   // budget 2300, unlogged
            input(day(2026, 11, 29), eaten: 2100, goal: nil),    // logged, no goal
            input(day(2026, 11, 30), eaten: 2200),               // budget 2000, over
            input(day(2026, 12, 1), eaten: 2000),                // budget 2000, on (equal)
            input(today, eaten: 600, active: 100),               // today: ignored
        ]
        let summary = CalorieSeries.make(buckets: buckets, days: days, today: today).summary
        #expect(close(summary.averageEatenKilocalories, (1800 + 2100 + 2200 + 2000) / 4.0))
        #expect(close(summary.averageBudgetKilocalories, (2400 + 2300 + 2000 + 2000) / 4.0))
        #expect(summary.daysOnBudget == 2)
        #expect(summary.daysWithBudget == 3)
    }

    @Test func goalChangeMidRangeAppliesFromItsDay() {
        let goals = [
            GoalRecord(effectiveFrom: day(2026, 1, 1), kilocalories: 2000, recordedAt: .distantPast),
            GoalRecord(effectiveFrom: day(2026, 12, 1), kilocalories: 1800, recordedAt: .distantPast),
        ]
        let rangeDays = TrendRange.week.days(endingOn: today, firstWeekday: 1)
        let inputs = TrendDayInput.make(
            days: rangeDays,
            entries: [day(2026, 11, 30): [nutrition(energy: 1500)], day(2026, 12, 1): [nutrition(energy: 700), nutrition(energy: 900)]],
            goals: goals,
            activity: [day(2026, 12, 1): 250]
        )
        let series = CalorieSeries.make(buckets: TrendRange.week.buckets(endingOn: today, firstWeekday: 1), days: inputs, today: today)
        #expect(series.point(containing: day(2026, 11, 30))?.goalKilocalories == 2000)
        #expect(series.point(containing: day(2026, 12, 1))?.goalKilocalories == 1800)
        #expect(series.point(containing: day(2026, 12, 1))?.budgetKilocalories == 2050)
        #expect(series.point(containing: day(2026, 12, 1))?.eatenKilocalories == 1600)
        #expect(series.point(containing: day(2026, 12, 2))?.eatenKilocalories == nil)
    }

    @Test func weeklyBucketsAverageLoggedDaysAndLeaveTodayOut() {
        let buckets = TrendRange.sixMonths.buckets(endingOn: today, firstWeekday: 1)
        let days = [
            // Previous week (22–28 Nov): two logged days, three days with a goal.
            input(day(2026, 11, 22), eaten: 1800, active: 200),
            input(day(2026, 11, 23), eaten: nil, goal: 2000, active: 400),
            input(day(2026, 11, 24), eaten: 2000, goal: 1800),
            // Current week (29 Nov – today).
            input(day(2026, 11, 29), eaten: 1900),
            input(today, eaten: 300, goal: 1000, active: 900),
        ]
        let series = CalorieSeries.make(buckets: buckets, days: days, today: today)
        let previous = series.point(containing: day(2026, 11, 25))!
        #expect(previous.eatenKilocalories == 1900)
        #expect(close(previous.budgetKilocalories, (2200 + 2400 + 1800) / 3.0))
        #expect(close(previous.goalKilocalories, (2000 + 2000 + 1800) / 3.0))
        let current = series.point(containing: today)!
        #expect(current.bucket.start == day(2026, 11, 29))
        #expect(current.eatenKilocalories == 1900)
        #expect(current.budgetKilocalories == 2000)
        // Weeks without anything are gaps.
        #expect(series.points.first?.eatenKilocalories == nil)
        #expect(series.points.first?.budgetKilocalories == nil)
    }
}

struct MacroSeriesTests {
    private let today = day(2026, 12, 3)

    private func input(_ d: LoggedDay, _ entries: [NutrientValues]) -> TrendDayInput {
        TrendDayInput(day: d, nutrition: entries.isEmpty ? nil : DailyNutrition.total(of: entries), goalKilocalories: nil, activeKilocalories: nil)
    }

    @Test func dailyGramsWithIncompleteFlags() {
        let days = [
            input(day(2026, 11, 30), [nutrition(protein: 100, carbohydrate: 200, fat: 50)]),
            // Fat known for one entry but not the other; carbohydrate for none.
            input(day(2026, 12, 1), [nutrition(protein: 30, fat: 10), nutrition(protein: 20)]),
            input(today, [nutrition(protein: 10, carbohydrate: 10, fat: 10)]),
        ]
        let series = MacroSeries.make(buckets: TrendRange.week.buckets(endingOn: today, firstWeekday: 1), days: days, today: today)
        let complete = series.point(containing: day(2026, 11, 30))!
        #expect(complete.grams == [.protein: 100, .carbohydrate: 200, .fat: 50])
        #expect(complete.incomplete.isEmpty)
        let partial = series.point(containing: day(2026, 12, 1))!
        #expect(partial.grams == [.protein: 50, .carbohydrate: 0, .fat: 10])
        #expect(partial.incomplete == [.carbohydrate, .fat])
        #expect(series.point(containing: day(2026, 12, 2))?.isLogged == false)
        #expect(series.point(containing: today)?.grams[.protein] == 10)
    }

    @Test func sharesUseFourFourNineAndLeaveTodayOut() {
        let days = [
            // 100 g protein = 400 kcal, 150 g carbohydrate = 600 kcal,
            // 40 g fat = 360 kcal; label energy is ignored.
            input(day(2026, 11, 30), [nutrition(energy: 1500, protein: 60, carbohydrate: 100, fat: 20)]),
            input(day(2026, 12, 1), [nutrition(protein: 40, carbohydrate: 50, fat: 20)]),
            input(today, [nutrition(protein: 0, carbohydrate: 0, fat: 500)]),
        ]
        let series = MacroSeries.make(buckets: TrendRange.week.buckets(endingOn: today, firstWeekday: 1), days: days, today: today)
        let total = 400.0 + 600 + 360
        #expect(abs(series.shares[.protein]! - 400 / total) < 1e-9)
        #expect(abs(series.shares[.carbohydrate]! - 600 / total) < 1e-9)
        #expect(abs(series.shares[.fat]! - 360 / total) < 1e-9)
        #expect(abs(series.shares.values.reduce(0, +) - 1) < 1e-9)
    }

    @Test func noSharesWithoutMacroEnergy() {
        let days = [input(today, [nutrition(protein: 50)])]
        let series = MacroSeries.make(buckets: TrendRange.week.buckets(endingOn: today, firstWeekday: 1), days: days, today: today)
        #expect(series.shares.isEmpty)
    }

    @Test func weeklyMacroAveragesOverLoggedDaysExceptToday() {
        let days = [
            input(day(2026, 11, 22), [nutrition(protein: 100, carbohydrate: 200, fat: 60)]),
            input(day(2026, 11, 24), [nutrition(protein: 80, fat: 40)]),
            input(day(2026, 11, 30), [nutrition(protein: 90, carbohydrate: 180, fat: 70)]),
            input(today, [nutrition(protein: 10, carbohydrate: 10, fat: 10)]),
        ]
        let series = MacroSeries.make(buckets: TrendRange.year.buckets(endingOn: today, firstWeekday: 1), days: days, today: today)
        let previous = series.point(containing: day(2026, 11, 28))!
        #expect(previous.grams == [.protein: 90, .carbohydrate: 100, .fat: 50])
        #expect(previous.incomplete == [.carbohydrate])
        let current = series.point(containing: today)!
        #expect(current.grams == [.protein: 90, .carbohydrate: 180, .fat: 70])
        #expect(series.points.first?.isLogged == false)
    }
}

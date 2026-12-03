import Foundation
import Testing
import HealthCore

struct LoggedDayTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    @Test func dayDependsOnTheRecordedTimeZone() {
        // 23:30 in Toronto on 1 March is already 2 March in Tokyo.
        let instant = date("2026-03-02T04:30:00Z")
        #expect(LoggedDay(date: instant, timeZone: toronto) == LoggedDay(year: 2026, month: 3, day: 1))
        #expect(LoggedDay(date: instant, timeZone: tokyo) == LoggedDay(year: 2026, month: 3, day: 2))
    }

    @Test func daysSpanningADSTChangeStayIntact() {
        // Toronto springs forward on 8 March 2026: the day is 23 hours long.
        let earlyMorning = date("2026-03-08T05:30:00Z")  // 00:30 EST
        let lateEvening = date("2026-03-09T03:30:00Z")   // 23:30 EDT
        let day = LoggedDay(year: 2026, month: 3, day: 8)
        #expect(LoggedDay(date: earlyMorning, timeZone: toronto) == day)
        #expect(LoggedDay(date: lateEvening, timeZone: toronto) == day)
        #expect(day.start(in: toronto) == date("2026-03-08T05:00:00Z"))
        #expect(day.adding(days: 1) == LoggedDay(year: 2026, month: 3, day: 9))
        #expect(LoggedDay(year: 2026, month: 12, day: 31).adding(days: 1) == LoggedDay(year: 2027, month: 1, day: 1))
    }
}

struct DailyCalculationTests {
    @Test func totalsFlagNutrientsMissingFromSomeEntries() {
        let total = DailyNutrition.total(of: [
            NutrientValues([.energy: 150, .protein: 5]),
            NutrientValues([.energy: 200]),
            NutrientValues([.energy: 50, .protein: 1, .iron: 2]),
        ])
        #expect(total.totals == NutrientValues([.energy: 400, .protein: 6, .iron: 2]))
        #expect(total.incomplete == [.protein, .iron])
        #expect(DailyNutrition.total(of: []).totals.isEmpty)
    }

    @Test func goalInEffectIsTheLatestStartedOne() {
        let t0 = Date(timeIntervalSince1970: 0)
        let goals = [
            GoalRecord(effectiveFrom: LoggedDay(year: 2026, month: 1, day: 10), kilocalories: 2200, recordedAt: t0),
            GoalRecord(effectiveFrom: LoggedDay(year: 2026, month: 2, day: 1), kilocalories: 2000, recordedAt: t0),
            // Same day from another device, recorded later: wins the tie.
            GoalRecord(effectiveFrom: LoggedDay(year: 2026, month: 2, day: 1), kilocalories: 1900, recordedAt: t0.addingTimeInterval(60)),
        ]
        #expect(CalorieGoalSelector.goal(for: LoggedDay(year: 2026, month: 1, day: 9), in: goals) == nil)
        #expect(CalorieGoalSelector.goal(for: LoggedDay(year: 2026, month: 1, day: 10), in: goals)?.kilocalories == 2200)
        #expect(CalorieGoalSelector.goal(for: LoggedDay(year: 2026, month: 1, day: 31), in: goals)?.kilocalories == 2200)
        #expect(CalorieGoalSelector.goal(for: LoggedDay(year: 2026, month: 3, day: 1), in: goals)?.kilocalories == 1900)
    }

    @Test func remainingCalories() {
        #expect(RemainingCalories.compute(goal: nil, eaten: 500, active: 300) == .noGoal)
        #expect(RemainingCalories.compute(goal: 2000, eaten: 1500, active: nil) == .kilocalories(500))
        #expect(RemainingCalories.compute(goal: 2000, eaten: 1500, active: 350) == .kilocalories(850))
        #expect(RemainingCalories.compute(goal: 2000, eaten: 2600, active: 0) == .kilocalories(-600))
    }

    @Test func mealTypeDefaultsAtBoundaryHours() {
        let expected: [Int: MealType] = [
            3: .snack, 4: .breakfast, 10: .breakfast, 11: .lunch, 14: .lunch,
            15: .snack, 16: .snack, 17: .dinner, 20: .dinner, 21: .snack, 0: .snack,
        ]
        for (hour, type) in expected {
            #expect(MealType.default(forHour: hour) == type, "hour \(hour)")
        }
    }
}

import Foundation
import Testing
import HealthCore

struct EmptyMealsTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!

    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    @Test func anEmptyDayGetsEveryTypeInOrder() {
        #expect(EmptyMeals.missingTypes(saved: [], unsaved: []) == [.breakfast, .lunch, .dinner, .snack])
    }

    @Test func savedAndUnsavedMealsFillTheirTypesSlots() {
        // Breakfast and Lunch logged; an unsaved Snack added with +.
        #expect(EmptyMeals.missingTypes(saved: [.lunch, .breakfast, .lunch], unsaved: [.snack]) == [.dinner])
        #expect(EmptyMeals.missingTypes(saved: MealType.allCases, unsaved: []).isEmpty)
    }

    @Test func aTypeLoggedSinceTakesTheFirstFood() {
        let now = date("2026-12-04T17:41:37Z")
        let meals: [(id: Int, type: MealType, time: Date)] = [
            (1, .lunch, now.addingTimeInterval(-600)),
            (2, .breakfast, now.addingTimeInterval(-3600)),
            (3, .lunch, now.addingTimeInterval(-60)),
        ]
        #expect(EmptyMeals.savedMeal(for: .lunch, among: meals) == 3)
        #expect(EmptyMeals.savedMeal(for: .dinner, among: meals) == nil)
    }

    @Test func typicalTimes() {
        #expect(EmptyMeals.typicalTime(of: .breakfast) == EmptyMeals.TimeOfDay(hour: 8, minute: 0))
        #expect(EmptyMeals.typicalTime(of: .lunch) == EmptyMeals.TimeOfDay(hour: 12, minute: 0))
        #expect(EmptyMeals.typicalTime(of: .snack) == EmptyMeals.TimeOfDay(hour: 15, minute: 0))
        #expect(EmptyMeals.typicalTime(of: .dinner) == EmptyMeals.TimeOfDay(hour: 18, minute: 0))
    }

    @Test func todayFollowsTheCurrentMinute() {
        // 12:41:37 EST on 4 December 2026.
        let now = date("2026-12-04T17:41:37Z")
        let today = LoggedDay(year: 2026, month: 12, day: 4)
        let time = EmptyMeals.time(for: .breakfast, on: today, now: now, timeZone: toronto)
        #expect(time == date("2026-12-04T17:41:00Z"))
    }

    @Test func otherDaysUseTheTypicalTime() {
        let now = date("2026-12-04T17:41:37Z")
        let yesterday = LoggedDay(year: 2026, month: 12, day: 3)
        let tomorrow = LoggedDay(year: 2026, month: 12, day: 5)
        #expect(EmptyMeals.time(for: .breakfast, on: yesterday, now: now, timeZone: toronto) == date("2026-12-03T13:00:00Z"))
        #expect(EmptyMeals.time(for: .dinner, on: yesterday, now: now, timeZone: toronto) == date("2026-12-03T23:00:00Z"))
        #expect(EmptyMeals.time(for: .snack, on: tomorrow, now: now, timeZone: toronto) == date("2026-12-05T20:00:00Z"))
    }

    @Test func aFixedTimeWinsOverBothDefaults() {
        let now = date("2026-12-04T17:41:37Z")
        let fixed = date("2026-12-04T15:30:00Z")
        #expect(EmptyMeals.time(for: .lunch, on: LoggedDay(year: 2026, month: 12, day: 4), now: now, timeZone: toronto, fixed: fixed) == fixed)
        #expect(EmptyMeals.time(for: .lunch, on: LoggedDay(year: 2026, month: 12, day: 3), now: now, timeZone: toronto, fixed: fixed) == fixed)
    }

    @Test func typicalTimesHoldAcrossDaylightSavingChanges() {
        // Toronto springs forward on 8 March 2026 (EDT, UTC−4) and falls
        // back on 1 November 2026 (EST, UTC−5).
        let now = date("2026-12-04T17:41:37Z")
        #expect(EmptyMeals.time(for: .breakfast, on: LoggedDay(year: 2026, month: 3, day: 8), now: now, timeZone: toronto) == date("2026-03-08T12:00:00Z"))
        #expect(EmptyMeals.time(for: .breakfast, on: LoggedDay(year: 2026, month: 11, day: 1), now: now, timeZone: toronto) == date("2026-11-01T13:00:00Z"))
        // A local time inside the spring-forward gap moves to the next
        // valid time instead of failing.
        let gap = EmptyMeals.time(EmptyMeals.TimeOfDay(hour: 2, minute: 30), on: LoggedDay(year: 2026, month: 3, day: 8), in: toronto)
        #expect(LoggedDay(date: gap, timeZone: toronto) == LoggedDay(year: 2026, month: 3, day: 8))
        #expect(gap >= date("2026-03-08T07:00:00Z"))
        #expect(gap <= date("2026-03-08T07:30:00Z"))
    }
}

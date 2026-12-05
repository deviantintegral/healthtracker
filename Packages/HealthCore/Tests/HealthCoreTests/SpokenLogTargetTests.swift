import Foundation
import Testing
import HealthCore

private let toronto = TimeZone(identifier: "America/Toronto")!

/// A local time in Toronto, for example "2026-03-10 08:15".
private func local(_ text: String, in timeZone: TimeZone = toronto) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let parts = text.split(whereSeparator: { $0 == "-" || $0 == " " || $0 == ":" }).map { Int($0)! }
    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: parts[3], minute: parts[4]))!
}

private let march10 = LoggedDay(year: 2026, month: 3, day: 10)
private let march9 = LoggedDay(year: 2026, month: 3, day: 9)

struct SpokenLogTargetTests {
    @Test func noMealOrDayLogsANewMealOfTheHoursTypeNow() {
        let now = local("2026-03-10 08:15")
        let target = SpokenLogTarget<Int>.make(meal: nil, day: nil, now: now, timeZone: toronto, existingMeals: [])
        #expect(target.day == march10)
        #expect(target.mealType == .breakfast)
        #expect(target.timestamp == now)
        #expect(target.meal == .newMeal(.breakfast))
    }

    @Test func midnightBoundariesUseTheLocalDayNotUTC() {
        // 23:30 in Toronto is already the next day in UTC.
        let lateNight = local("2026-03-10 23:30")
        let late = SpokenLogTarget<Int>.make(meal: nil, day: nil, now: lateNight, timeZone: toronto, existingMeals: [])
        #expect(late.day == march10)
        #expect(late.mealType == .snack)
        #expect(late.timestamp == lateNight)

        let justAfter = local("2026-03-11 00:05")
        let early = SpokenLogTarget<Int>.make(meal: nil, day: nil, now: justAfter, timeZone: toronto, existingMeals: [])
        #expect(early.day == LoggedDay(year: 2026, month: 3, day: 11))
        #expect(early.timestamp == justAfter)
    }

    @Test func joinsTheLatestExistingMealOfThatTypeOnThatDay() {
        let now = local("2026-03-10 13:00")
        let meals = [
            MealSlot(id: 1, mealType: .lunch, timestamp: local("2026-03-10 12:00"), day: march10),
            MealSlot(id: 2, mealType: .lunch, timestamp: local("2026-03-10 12:45"), day: march10),
            MealSlot(id: 3, mealType: .lunch, timestamp: local("2026-03-09 12:30"), day: march9),
            MealSlot(id: 4, mealType: .breakfast, timestamp: local("2026-03-10 08:00"), day: march10),
        ]
        let today = SpokenLogTarget.make(meal: nil, day: nil, now: now, timeZone: toronto, existingMeals: meals)
        #expect(today.mealType == .lunch)
        #expect(today.meal == .existing(2))

        let yesterday = SpokenLogTarget.make(meal: .lunch, day: march9, now: now, timeZone: toronto, existingMeals: meals)
        #expect(yesterday.meal == .existing(3))

        let dinner = SpokenLogTarget.make(meal: .dinner, day: nil, now: now, timeZone: toronto, existingMeals: meals)
        #expect(dinner.meal == .newMeal(.dinner))
    }

    @Test func anotherMealTypeUsesItsUsualTimeButNeverLaterThanNow() {
        let now = local("2026-03-10 13:00")
        let breakfast = SpokenLogTarget<Int>.make(meal: .breakfast, day: nil, now: now, timeZone: toronto, existingMeals: [])
        #expect(breakfast.timestamp == local("2026-03-10 08:00"))

        // Dinner's usual 18:30 is still to come, so it's logged now.
        let dinner = SpokenLogTarget<Int>.make(meal: .dinner, day: nil, now: now, timeZone: toronto, existingMeals: [])
        #expect(dinner.timestamp == now)

        // On a past day the usual time applies even if it's later in the day.
        let pastDinner = SpokenLogTarget<Int>.make(meal: .dinner, day: march9, now: now, timeZone: toronto, existingMeals: [])
        #expect(pastDinner.day == march9)
        #expect(pastDinner.timestamp == local("2026-03-09 18:30"))
    }

    @Test func aPastDayWithNoMealUsesTheCurrentTimeOfDayOnThatDay() {
        let now = local("2026-03-10 13:20")
        let target = SpokenLogTarget<Int>.make(meal: nil, day: march9, now: now, timeZone: toronto, existingMeals: [])
        #expect(target.mealType == .lunch)
        #expect(target.timestamp == local("2026-03-09 13:20"))
        #expect(target.meal == .newMeal(.lunch))
    }

    @Test func usualTimes() {
        #expect(SpokenLogTarget<Int>.usualTime(of: .breakfast) == (8, 0))
        #expect(SpokenLogTarget<Int>.usualTime(of: .lunch) == (12, 30))
        #expect(SpokenLogTarget<Int>.usualTime(of: .snack) == (15, 0))
        #expect(SpokenLogTarget<Int>.usualTime(of: .dinner) == (18, 30))
    }
}

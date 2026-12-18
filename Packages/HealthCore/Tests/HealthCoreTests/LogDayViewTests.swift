import Foundation
import Testing
import HealthCore

/// The Log's day view: meal order, day label, summary line, Move To and the
/// editor's meal-and-day destination.
struct LogDayViewTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!

    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    // MARK: Meal order

    @Test func savedMealsSortByTimeAndEmptyOnesAtTheirTypicalTime() {
        let day = LoggedDay(year: 2026, month: 12, day: 15)
        // A 3 pm Snack and a 6 pm Dinner, saved in type order; two Lunches.
        let saved: [EmptyMeals.SavedMeal<String>] = [
            .init(id: "dinner", type: .dinner, time: date("2026-12-15T23:00:00Z")),
            .init(id: "snack", type: .snack, time: date("2026-12-15T20:00:00Z")),
            .init(id: "late lunch", type: .lunch, time: date("2026-12-15T18:30:00Z")),
            .init(id: "lunch", type: .lunch, time: date("2026-12-15T17:00:00Z")),
        ]
        let order = EmptyMeals.displayOrder(saved: saved, empty: [.init(id: "breakfast", type: .breakfast)], on: day, timeZone: toronto)
        #expect(order == ["breakfast", "lunch", "late lunch", "snack", "dinner"])

        // Nothing logged: Snack (15:00) before Dinner (18:00).
        let empty = MealType.allCases.map { EmptyMeals.UnsavedMeal(id: $0.rawValue, type: $0) }
        #expect(EmptyMeals.displayOrder(saved: [EmptyMeals.SavedMeal<String>](), empty: empty, on: day, timeZone: toronto)
            == ["breakfast", "lunch", "snack", "dinner"])

        // An empty meal with a set time sorts by it; at equal times the
        // saved meal comes first.
        let order2 = EmptyMeals.displayOrder(
            saved: [.init(id: "saved snack", type: .snack, time: date("2026-12-15T15:00:00Z"))],
            empty: [
                .init(id: "dinner", type: .dinner),
                .init(id: "early dinner", type: .dinner, fixedTime: date("2026-12-15T15:00:00Z")),
                .init(id: "lunch", type: .lunch),
            ],
            on: day,
            timeZone: toronto
        )
        #expect(order2 == ["saved snack", "early dinner", "lunch", "dinner"])
    }

    @Test func todaysEmptyMealsDontMoveWithTheClockAndDaylightSavingIsHandled() {
        // 8 March 2026: clocks go forward at 2:00 in Toronto. Typical times
        // still resolve, so an empty Breakfast sorts before a 9 am Lunch.
        let day = LoggedDay(year: 2026, month: 3, day: 8)
        let order = EmptyMeals.displayOrder(
            saved: [.init(id: "lunch", type: .lunch, time: date("2026-03-08T13:00:00Z"))],
            empty: [.init(id: "snack", type: .snack), .init(id: "breakfast", type: .breakfast)],
            on: day,
            timeZone: toronto
        )
        #expect(order == ["breakfast", "lunch", "snack"])
        // The order takes no clock: an empty Dinner stays after a saved
        // 3 pm Snack whatever the time is now (today included).
        let today = LoggedDay(year: 2026, month: 12, day: 16)
        let order2 = EmptyMeals.displayOrder(
            saved: [.init(id: "snack", type: .snack, time: date("2026-12-16T20:00:00Z"))],
            empty: [.init(id: "dinner", type: .dinner)],
            on: today,
            timeZone: toronto
        )
        #expect(order2 == ["snack", "dinner"])
    }

    // MARK: Day label

    @Test func dayLabels() {
        let today = LoggedDay(year: 2026, month: 12, day: 31)
        #expect(DayLabel(today, today: today) == .today)
        #expect(DayLabel(LoggedDay(year: 2026, month: 12, day: 30), today: today) == .yesterday)
        #expect(DayLabel(LoggedDay(year: 2027, month: 1, day: 1), today: today) == .tomorrow)
        #expect(DayLabel(LoggedDay(year: 2026, month: 12, day: 15), today: today) == .date(includesYear: false))
        #expect(DayLabel(LoggedDay(year: 2027, month: 1, day: 2), today: today) == .date(includesYear: true))
        #expect(DayLabel(LoggedDay(year: 2025, month: 12, day: 31), today: today) == .date(includesYear: true))
    }

    // MARK: Summary line

    @Test func summaryLineCases() {
        #expect(CalorieSummaryLine(eaten: 616, remaining: .compute(goal: nil, eaten: 616, active: 200)) == .eaten(616))
        #expect(CalorieSummaryLine(eaten: 616, remaining: .compute(goal: 2000, eaten: 616, active: 350)) == .eatenAndLeft(eaten: 616, left: 1734))
        #expect(CalorieSummaryLine(eaten: 2300, remaining: .compute(goal: 2000, eaten: 2300, active: nil)) == .eatenAndOver(eaten: 2300, over: 300))
        // At the goal it's 0 left, never "0 over".
        #expect(CalorieSummaryLine(eaten: 2000, remaining: .compute(goal: 2000, eaten: 2000, active: nil)) == .eatenAndLeft(eaten: 2000, left: 0))
    }

    // MARK: Move To

    @Test func moveToListsTheDaysMealsWithShortcutsOnTheMealANewFoodWouldJoin() {
        let t = date("2026-12-15T17:00:00Z")
        let meals: [MoveToMeal<String>] = [
            .init(id: "breakfast", type: .breakfast, time: t, isSaved: false),
            .init(id: "lunch", type: .lunch, time: t.addingTimeInterval(60), isSaved: true),
            .init(id: "late lunch", type: .lunch, time: t.addingTimeInterval(3600), isSaved: true),
            .init(id: "snack", type: .snack, time: t.addingTimeInterval(7200), isSaved: true),
            .init(id: "dinner", type: .dinner, time: t.addingTimeInterval(9000), isSaved: false),
            .init(id: "extra dinner", type: .dinner, time: t.addingTimeInterval(9600), isSaved: false),
        ]
        let targets = MoveToRule.targets(meals: meals, chosenMeals: ["lunch"])
        #expect(targets.map(\.meal.id) == meals.map(\.id))
        #expect(targets.filter(\.isCurrent).map(\.meal.id) == ["lunch"])
        // Times only where two meals share a name.
        #expect(targets.filter(\.showsTime).map(\.meal.id) == ["lunch", "late lunch", "dinner", "extra dinner"])
        // Latest saved Lunch; the first empty Dinner.
        #expect(targets.compactMap { t in t.shortcut.map { "\(t.meal.id):\($0.rawValue)" } }
            == ["breakfast:breakfast", "late lunch:lunch", "snack:snack", "dinner:dinner"])

        // Foods from two meals: no meal is current.
        #expect(MoveToRule.targets(meals: meals, chosenMeals: ["lunch", "snack"]).allSatisfy { !$0.isCurrent })
    }

    // MARK: Meal and day destination

    @Test func destinationForAChangedMealOrDay() {
        let tuesday = LoggedDay(year: 2026, month: 12, day: 15)
        let wednesday = LoggedDay(year: 2026, month: 12, day: 16)
        let now = date("2026-12-16T17:41:37Z") // 12:41 on Wednesday
        let lunchTime = date("2026-12-15T17:30:00Z") // 12:30 on Tuesday
        func destination(
            _ type: MealType,
            _ day: LoggedDay,
            meals: [(id: String, type: MealType, time: Date)] = [],
            unsaved: Date? = nil
        ) -> MealDestination<String> {
            MealDestinationRule.destination(
                type: type, day: day, dayMeals: meals,
                sourceType: .lunch, sourceTime: lunchTime, sourceTimeZone: toronto, sourceDay: tuesday,
                unsavedMealTime: unsaved, now: now, timeZone: toronto
            )
        }
        // Same type and day: no move, even with a later Lunch that day.
        #expect(destination(.lunch, tuesday, meals: [("later", .lunch, lunchTime.addingTimeInterval(3600))]) == .unchanged)
        // Joins the latest meal of the type.
        let dinners: [(id: String, type: MealType, time: Date)] = [
            ("early", .dinner, date("2026-12-15T22:00:00Z")),
            ("late", .dinner, date("2026-12-16T01:00:00Z")),
            ("lunch", .lunch, date("2026-12-15T17:00:00Z")),
        ]
        #expect(destination(.dinner, tuesday, meals: dinners) == .existing("late"))
        // Same type, other day, no meal there: the source's time of day.
        #expect(destination(.lunch, wednesday) == .newMeal(date("2026-12-16T17:30:00Z")))
        // Another type on today: the current minute.
        #expect(destination(.snack, wednesday) == .newMeal(date("2026-12-16T17:41:00Z")))
        // Another type on another day: its typical time.
        #expect(destination(.dinner, tuesday) == .newMeal(date("2026-12-15T23:00:00Z")))

        // An unsaved meal of the type on the day (issue #354): the new
        // meal is that one, at its time, on either day.
        let unsavedTime = date("2026-12-16T00:30:00Z") // 19:30 on Tuesday
        #expect(destination(.dinner, tuesday, unsaved: unsavedTime) == .newMeal(unsavedTime))
        #expect(destination(.lunch, wednesday, unsaved: date("2026-12-16T18:15:00Z")) == .newMeal(date("2026-12-16T18:15:00Z")))
        // A saved meal of the type still comes first, and an unchanged
        // type and day is still no move.
        #expect(destination(.dinner, tuesday, meals: dinners, unsaved: unsavedTime) == .existing("late"))
        #expect(destination(.lunch, tuesday, unsaved: unsavedTime) == .unchanged)
    }

    /// The unsaved meal a moved food fills: the first of its type in the
    /// Log's order.
    @Test func unsavedMealForAMovedFood() {
        let tuesday = LoggedDay(year: 2026, month: 12, day: 15)
        let unsaved = [
            EmptyMeals.UnsavedMeal(id: "late dinner", type: .dinner, fixedTime: date("2026-12-16T01:00:00Z")),
            EmptyMeals.UnsavedMeal(id: "snack", type: .snack, fixedTime: date("2026-12-15T20:00:00Z")),
            EmptyMeals.UnsavedMeal(id: "early dinner", type: .dinner, fixedTime: date("2026-12-15T22:00:00Z")),
        ]
        #expect(EmptyMeals.unsavedMeal(for: .dinner, among: unsaved, on: tuesday, timeZone: toronto) == "early dinner")
        #expect(EmptyMeals.unsavedMeal(for: .snack, among: unsaved, on: tuesday, timeZone: toronto) == "snack")
        #expect(EmptyMeals.unsavedMeal(for: .lunch, among: unsaved, on: tuesday, timeZone: toronto) == nil)
    }
}

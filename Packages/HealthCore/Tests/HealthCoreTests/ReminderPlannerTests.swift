import Foundation
import Testing
import HealthCore

struct ReminderPlannerTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = toronto
        return calendar
    }

    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    private func settings(_ on: [Reminder: ReminderTime?]) -> ReminderSettings {
        var settings = ReminderSettings.default
        for (reminder, time) in on {
            settings[reminder] = ReminderSetting(isOn: true, time: time ?? reminder.defaultTime)
        }
        return settings
    }

    private func plan(_ settings: ReminderSettings, logged: [LoggedDay: DayLogStatus] = [:], now: String, days: Int = ReminderPlanner.windowDays) -> [PlannedReminder] {
        ReminderPlanner.plan(settings: settings, loggedState: logged, now: date(now), calendar: calendar, days: days)
    }

    @Test func allOffPlansNothing() {
        #expect(!ReminderSettings.default.anyOn)
        #expect(plan(.default, now: "2026-05-10T12:00:00Z").isEmpty)
    }

    @Test func pastTimesTodayAreSkippedAndFutureOnesKept() {
        // 10:00 in Toronto (EDT): breakfast (9:00) has passed, lunch (13:00) hasn't.
        let planned = plan(settings([.breakfast: nil, .lunch: nil]), now: "2026-05-10T14:00:00Z", days: 1)
        #expect(planned.map(\.reminder) == [.lunch])
        #expect(planned.first?.fireDate == date("2026-05-10T17:00:00Z"))
        #expect(planned.first?.day == LoggedDay(year: 2026, month: 5, day: 10))
    }

    @Test func aReminderExactlyNowIsSkipped() {
        let planned = plan(settings([.breakfast: nil]), now: "2026-05-10T13:00:00Z", days: 1)
        #expect(planned.isEmpty)
    }

    @Test func plansEveryDayOfTheWindowSortedByFireDate() {
        // 07:00 local on May 10: everything today is still to come.
        let planned = plan(settings([.weight: nil, .dinner: nil]), now: "2026-05-10T11:00:00Z")
        #expect(planned.count == 14)
        #expect(planned.map(\.fireDate) == planned.map(\.fireDate).sorted())
        #expect(planned.first?.reminder == .weight)
        #expect(planned.first?.fireDate == date("2026-05-10T12:00:00Z"))
        #expect(planned.last?.reminder == .dinner)
        #expect(planned.last?.day == LoggedDay(year: 2026, month: 5, day: 16))
        #expect(planned.last?.fireDate == date("2026-05-16T23:00:00Z"))
        #expect(Set(planned.map(\.identifier)).count == 14)
    }

    @Test func daysWithTheMealOrAWeightLoggedAreSkipped() {
        let today = LoggedDay(year: 2026, month: 5, day: 10)
        let tomorrow = today.adding(days: 1)
        let logged: [LoggedDay: DayLogStatus] = [
            today: DayLogStatus(loggedMeals: [.breakfast, .snack], hasWeight: true),
            tomorrow: DayLogStatus(loggedMeals: [.lunch], hasWeight: false),
        ]
        let planned = plan(settings([.breakfast: nil, .lunch: nil, .weight: nil]), logged: logged, now: "2026-05-10T11:00:00Z", days: 2)
        let byDay = Dictionary(grouping: planned, by: \.day).mapValues { Set($0.map(\.reminder)) }
        // Today: breakfast and weight are logged; lunch has no entry yet.
        #expect(byDay[today] == [.lunch])
        // Tomorrow: only lunch is logged.
        #expect(byDay[tomorrow] == [.breakfast, .weight])
    }

    @Test func customTimesAreUsed() {
        let planned = plan(settings([.dinner: ReminderTime(hour: 18, minute: 45)]), now: "2026-05-10T11:00:00Z", days: 1)
        #expect(planned.map(\.fireDate) == [date("2026-05-10T22:45:00Z")])
    }

    @Test func springForwardKeepsLocalWallTimeAndResolvesASkippedTimeForward() {
        // Toronto moves from 2:00 EST to 3:00 EDT on 8 March 2026.
        let planned = plan(
            settings([.breakfast: nil, .weight: ReminderTime(hour: 2, minute: 30)]),
            now: "2026-03-07T05:00:00Z", // 00:00 EST on 7 March
            days: 2
        )
        let breakfasts = planned.filter { $0.reminder == .breakfast }.map(\.fireDate)
        #expect(breakfasts == [date("2026-03-07T14:00:00Z"), date("2026-03-08T13:00:00Z")])
        let weights = planned.filter { $0.reminder == .weight }.map(\.fireDate)
        // 2:30 doesn't exist on 8 March: it becomes 3:30 EDT.
        #expect(weights == [date("2026-03-07T07:30:00Z"), date("2026-03-08T07:30:00Z")])
    }

    @Test func fallBackKeepsLocalWallTime() {
        // Toronto moves from 2:00 EDT back to 1:00 EST on 1 November 2026.
        let planned = plan(settings([.breakfast: nil]), now: "2026-10-31T04:00:00Z", days: 2)
        #expect(planned.map(\.fireDate) == [date("2026-10-31T13:00:00Z"), date("2026-11-01T14:00:00Z")])
    }

    @Test func identifiersRoundTripToTheirReminder() {
        let day = LoggedDay(year: 2026, month: 3, day: 7)
        #expect(ReminderPlanner.identifier(for: .breakfast, on: day) == "reminder.breakfast.2026-03-07")
        for reminder in Reminder.allCases {
            let identifier = ReminderPlanner.identifier(for: reminder, on: day)
            #expect(identifier.hasPrefix(ReminderPlanner.identifierPrefix))
            #expect(ReminderPlanner.reminder(fromIdentifier: identifier) == reminder)
        }
        #expect(ReminderPlanner.reminder(fromIdentifier: "reminder.snack.2026-03-07") == nil)
        #expect(ReminderPlanner.reminder(fromIdentifier: "other.breakfast.2026-03-07") == nil)
        #expect(ReminderPlanner.reminder(fromIdentifier: "reminder.breakfast") == nil)
    }

    @Test func plannedRemindersCarryTheirText() {
        let planned = plan(settings([.lunch: nil, .weight: nil]), now: "2026-05-10T11:00:00Z", days: 1)
        let lunch = planned.first { $0.reminder == .lunch }
        #expect(lunch?.title == "Log lunch")
        #expect(lunch?.body == "You haven't logged lunch today.")
        #expect(lunch?.identifier == "reminder.lunch.2026-05-10")
        let weight = planned.first { $0.reminder == .weight }
        #expect(weight?.title == "Log your weight")
        #expect(weight?.body == "You haven't logged your weight today.")
        #expect(ReminderPlanner.title(for: .breakfast) == "Log breakfast")
        #expect(ReminderPlanner.body(for: .dinner) == "You haven't logged dinner today.")
    }

    @Test func remindersMapToMealTypes() {
        #expect(Reminder.breakfast.mealType == .breakfast)
        #expect(Reminder.weight.mealType == nil)
        #expect(Reminder(mealType: .dinner) == .dinner)
        #expect(Reminder(mealType: .snack) == nil)
        #expect(Reminder.allCases.map(\.defaultTime) == [
            ReminderTime(hour: 9, minute: 0),
            ReminderTime(hour: 13, minute: 0),
            ReminderTime(hour: 19, minute: 0),
            ReminderTime(hour: 8, minute: 0),
        ])
    }

    @Test func settingsDecodeFromPartialJSONWithDefaults() throws {
        let json = #"{"lunch":{"isOn":true,"time":{"hour":12,"minute":30}},"unknown":{"isOn":true}}"#
        let decoded = try JSONDecoder().decode(ReminderSettings.self, from: Data(json.utf8))
        #expect(decoded[.lunch] == ReminderSetting(isOn: true, time: ReminderTime(hour: 12, minute: 30)))
        #expect(decoded[.breakfast] == ReminderSetting(isOn: false, time: Reminder.breakfast.defaultTime))
        #expect(decoded[.weight] == ReminderSetting(isOn: false, time: Reminder.weight.defaultTime))
        #expect(decoded.anyOn)

        let empty = try JSONDecoder().decode(ReminderSettings.self, from: Data("{}".utf8))
        #expect(empty == .default)

        let roundTrip = try JSONDecoder().decode(ReminderSettings.self, from: JSONEncoder().encode(decoded))
        #expect(roundTrip == decoded)
    }
}

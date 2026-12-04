#if os(iOS)
import Foundation
import HealthCore
import HealthStore
import SwiftData
import Testing
@testable import HealthTracker

/// The scheduler against an in-memory notification center, at 10:00 today:
/// today's Lunch (13:00) is still ahead, today's Breakfast (9:00) has passed.
@MainActor
struct ReminderSchedulerTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let startOfToday = Calendar.current.startOfDay(for: .now)

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
        defaults = UserDefaults(suiteName: UUID().uuidString)!
    }

    private func today(hour: Int, minute: Int = 0) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: startOfToday)!
    }

    private func makeScheduler(_ center: InMemoryReminderCenter) -> ReminderScheduler {
        let tenAM = today(hour: 10)
        return ReminderScheduler(container: container, center: center, defaults: defaults, debounce: .zero, now: { tenAM })
    }

    private var todaysLunch: String {
        ReminderPlanner.identifier(for: .lunch, on: LoggedDay(date: today(hour: 10), timeZone: .current))
    }

    @Test func loggingTodaysMealRemovesOnlyTodaysReminderUntilItsDeleted() async throws {
        let center = InMemoryReminderCenter()
        let scheduler = makeScheduler(center)

        await scheduler.setEnabled(true, for: .lunch)

        #expect(center.requestCount == 1)
        #expect(scheduler.authorization == .allowed)
        #expect(scheduler.settings[.lunch].isOn)
        #expect(center.requests.count == ReminderPlanner.windowDays)
        #expect(center.requests.values.allSatisfy { $0.reminder == .lunch })
        #expect(center.requests[todaysLunch]?.fireDate == today(hour: 13))

        let context = container.mainContext
        let soup = Food(name: "Soup", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 50]))
        let lunch = Meal(timestamp: today(hour: 12), timeZone: .current, mealType: .lunch)
        context.insert(soup)
        context.insert(lunch)
        let entry = try FoodEntry.make(food: soup, amount: .grams(300))
        context.insert(entry)
        entry.meal = lunch
        try context.save()
        await scheduler.replanNow()

        #expect(center.requests.count == ReminderPlanner.windowDays - 1)
        #expect(center.requests[todaysLunch] == nil)

        HealthRecords.delete(entry, in: context)
        try context.save()
        await scheduler.replanNow()

        #expect(center.requests.count == ReminderPlanner.windowDays)
        #expect(center.requests[todaysLunch] != nil)
    }

    @Test func timesAndSwitchesAreStoredAndReplanned() async {
        let center = InMemoryReminderCenter()
        let scheduler = makeScheduler(center)
        await scheduler.setEnabled(true, for: .lunch)

        scheduler.setTime(ReminderTime(hour: 14, minute: 30), for: .lunch)
        await scheduler.replanNow()

        #expect(center.requests[todaysLunch]?.fireDate == today(hour: 14, minute: 30))
        #expect(center.requests.count == ReminderPlanner.windowDays)
        let relaunched = makeScheduler(InMemoryReminderCenter())
        #expect(relaunched.settings[.lunch] == ReminderSetting(isOn: true, time: ReminderTime(hour: 14, minute: 30)))

        await scheduler.setEnabled(false, for: .lunch)

        #expect(center.requests.isEmpty)
        #expect(!makeScheduler(InMemoryReminderCenter()).settings[.lunch].isOn)
    }

    @Test func denyingPermissionLeavesTheReminderOff() async {
        let center = InMemoryReminderCenter(grantsPermission: false)
        let scheduler = makeScheduler(center)

        await scheduler.setEnabled(true, for: .lunch)

        #expect(!scheduler.settings[.lunch].isOn)
        #expect(scheduler.authorization == .denied)
        #expect(center.requests.isEmpty)

        // Already denied: the system doesn't ask again.
        await scheduler.setEnabled(true, for: .lunch)
        #expect(center.requestCount == 1)
        #expect(!scheduler.settings[.lunch].isOn)
    }

    @Test func revokedPermissionKeepsTheSettingsAndSchedulesNothing() async {
        let center = InMemoryReminderCenter()
        let scheduler = makeScheduler(center)
        await scheduler.setEnabled(true, for: .breakfast)
        // Today's 9:00 has passed.
        #expect(center.requests.count == ReminderPlanner.windowDays - 1)

        center.status = .denied
        await scheduler.refreshAuthorization()
        await scheduler.replanNow()

        #expect(scheduler.settings[.breakfast].isOn)
        #expect(scheduler.authorization == .denied)
        #expect(center.requests.isEmpty)

        // Allowed again in iOS Settings: reminders resume.
        center.status = .allowed
        await scheduler.refreshAuthorization()
        await scheduler.replanNow()

        #expect(center.requests.count == ReminderPlanner.windowDays - 1)
    }

    @Test func settingsRestoredWithoutPermissionShowOffUntilTurnedOn() async {
        // A device backup restores the settings but not the permission.
        let allowed = InMemoryReminderCenter()
        await makeScheduler(allowed).setEnabled(true, for: .lunch)
        let restored = InMemoryReminderCenter()
        let scheduler = makeScheduler(restored)
        await scheduler.refreshAuthorization()
        await scheduler.replanNow()

        #expect(scheduler.settings[.lunch].isOn)
        #expect(!scheduler.showsOn(.lunch))
        #expect(restored.requests.isEmpty)

        await scheduler.setEnabled(true, for: .lunch)

        #expect(restored.requestCount == 1)
        #expect(scheduler.showsOn(.lunch))
        #expect(restored.requests.count == ReminderPlanner.windowDays)
    }

    @Test func uiTestLaunchArgumentsSeedSettingsAndStubPermission() async throws {
        let seeded = ReminderScheduler.make(
            container: container,
            arguments: ["HealthTracker", "-ui-testing", "YES", "-seed-reminders", "YES", "-reminder-permission", "revoked"],
            defaults: defaults
        )
        await seeded.refreshAuthorization()

        #expect(seeded.authorization == .denied)
        #expect(seeded.settings[.breakfast] == ReminderSetting(isOn: true, time: ReminderTime(hour: 8, minute: 30)))
        #expect(seeded.settings[.weight] == ReminderSetting(isOn: true, time: ReminderTime(hour: 7, minute: 15)))
        #expect(!seeded.settings[.lunch].isOn)

        // The seed argument does nothing outside UI tests.
        let otherDefaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let normal = ReminderScheduler.make(container: container, arguments: ["HealthTracker", "-seed-reminders", "YES"], defaults: otherDefaults)
        #expect(normal.settings == .default)
    }
}
#endif

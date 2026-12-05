#if os(iOS)
import CoreData
import Foundation
import HealthCore
import HealthStore
import Observation
import SwiftData

/// Owns logging reminders on iPhone and iPad: stores the settings in
/// `UserDefaults`, tracks notification permission and keeps the pending
/// reminder requests in step with `ReminderPlanner`'s plan. One scheduler
/// serves every window; the app puts it in the environment. The Mac has no
/// reminders.
///
/// Re-plans:
/// - at launch (`start()`) and when the app becomes active
///   (`sceneDidBecomeActive()`, which also re-reads the permission);
/// - shortly after any context saves a `Meal`, `FoodEntry` or
///   `WeightEntry` (logging, edits, undo, restore, Health imports);
/// - after iCloud changes are merged;
/// - when the time zone, the clock or the day changes;
/// - when a setting changes.
///
/// Permission is asked for only when a reminder is turned on.
@Observable
@MainActor
final class ReminderScheduler {
    /// Launch argument that, together with `AppStore.uiTestingArgument`,
    /// answers permission from a stub: `granted` (not asked yet, grants),
    /// `denied` (not asked yet, denies) or `revoked` (already denied).
    /// UI-test launches without it get `granted`; they never touch the
    /// system notification center.
    nonisolated static let permissionArgument = "-reminder-permission"

    /// Launch argument that, with `AppStore.uiTestingArgument` and `YES`,
    /// starts with Breakfast on at 8:30 and Weight on at 7:15.
    nonisolated static let seedArgument = "-seed-reminders"

    /// Every reminder's switch and time.
    private(set) var settings: ReminderSettings
    /// Whether reminders may be shown, or `nil` until first read. Refreshed
    /// at launch, on foreground and when a reminder is turned on.
    private(set) var authorization: ReminderAuthorization?

    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let center: any ReminderNotificationCenter
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var pendingReplan: Task<Void, Never>?
    @ObservationIgnored private var currentRun: Task<Void, Never>?
    @ObservationIgnored private var rerunRequested = false

    /// The app's scheduler: the system notification center, or an
    /// in-memory stub under `-ui-testing`.
    static func make(
        container: ModelContainer,
        arguments: [String] = ProcessInfo.processInfo.arguments,
        defaults: UserDefaults = .standard
    ) -> ReminderScheduler {
        guard arguments.contains(AppStore.uiTestingArgument) else {
            return ReminderScheduler(container: container, center: SystemReminderCenter(), defaults: defaults)
        }
        let seeded = argumentValue(seedArgument, in: arguments) == "YES"
        if seeded {
            var settings = ReminderSettings.default
            settings[.breakfast] = ReminderSetting(isOn: true, time: ReminderTime(hour: 8, minute: 30))
            settings[.weight] = ReminderSetting(isOn: true, time: ReminderTime(hour: 7, minute: 15))
            save(settings, to: defaults)
        }
        let center: InMemoryReminderCenter = switch argumentValue(permissionArgument, in: arguments) {
        case "denied": InMemoryReminderCenter(status: .notDetermined, grantsPermission: false)
        case "revoked": InMemoryReminderCenter(status: .denied, grantsPermission: false)
        // Reminders that start on were allowed when they were turned on.
        default: InMemoryReminderCenter(status: seeded ? .allowed : .notDetermined, grantsPermission: true)
        }
        return ReminderScheduler(container: container, center: center, defaults: defaults)
    }

    /// The value after `name` in the launch arguments.
    nonisolated static func argumentValue(_ name: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    /// - Parameters:
    ///   - debounce: how long to wait for more changes before re-planning.
    ///   - now: the current time; tests fix it.
    init(
        container: ModelContainer,
        center: any ReminderNotificationCenter,
        defaults: UserDefaults = .standard,
        debounce: Duration = .milliseconds(500),
        now: @escaping @MainActor () -> Date = { .now }
    ) {
        self.container = container
        self.center = center
        self.defaults = defaults
        self.debounce = debounce
        self.now = now
        self.settings = Self.loadSettings(from: defaults)
    }

    // MARK: Launch

    /// Call once at launch: installs the re-plan triggers, reads the
    /// permission and plans. Never asks for permission.
    func start() {
        guard observers.isEmpty else { return }
        let notifications = NotificationCenter.default

        // Any context, so the Health engine's imports and restores count.
        observers.append(notifications.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { [weak self] notification in
            guard ReminderScheduler.touchesLoggedModels(notification.userInfo) else { return }
            MainActor.assumeIsolated {
                self?.replanSoon()
            }
        })

        // iCloud merges, the time zone, the clock and the day. The last is
        // `UIApplication.significantTimeChangeNotification`, named by its
        // string so this file doesn't import UIKit; the Foundation day and
        // clock notifications cover midnight and clock changes anyway.
        let names: [Notification.Name] = [
            .NSPersistentStoreRemoteChange,
            .NSSystemTimeZoneDidChange,
            .NSSystemClockDidChange,
            .NSCalendarDayChanged,
            Notification.Name("UIApplicationSignificantTimeChangeNotification"),
        ]
        for name in names {
            observers.append(notifications.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.replanSoon()
                }
            })
        }

        Task {
            await refreshAuthorization()
            await replanNow()
        }
    }

    /// The app came to the foreground: permission may have changed in iOS
    /// Settings.
    func sceneDidBecomeActive() {
        Task {
            await refreshAuthorization()
            await replanNow()
        }
    }

    // MARK: Settings

    /// Turns a reminder on or off. Turning one on asks for permission if
    /// the user hasn't been asked yet; without permission it stays off.
    func setEnabled(_ isOn: Bool, for reminder: Reminder) async {
        guard isOn else {
            updateSettings { $0[reminder].isOn = false }
            await replanNow()
            return
        }
        await refreshAuthorization()
        if authorization == .notDetermined {
            _ = await center.requestAuthorization()
            await refreshAuthorization()
        }
        guard authorization == .allowed else { return }
        updateSettings { $0[reminder].isOn = true }
        await replanNow()
    }

    /// Changes when a reminder fires.
    func setTime(_ time: ReminderTime, for reminder: Reminder) {
        updateSettings { $0[reminder].time = time }
        replanSoon()
    }

    /// Whether `reminder`'s switch shows as on. A reminder stored on while
    /// the app has never been asked for permission (settings restored from
    /// a device backup, which doesn't carry the permission) shows as off,
    /// so turning it on asks. Revoked permission keeps the switch on.
    func showsOn(_ reminder: Reminder) -> Bool {
        settings[reminder].isOn && authorization != .notDetermined
    }

    // MARK: Planning

    /// Re-reads the notification permission.
    func refreshAuthorization() async {
        let current = await center.authorization()
        if authorization != current {
            authorization = current
        }
    }

    /// Re-plans once changes have been quiet for `debounce`.
    func replanSoon() {
        pendingReplan?.cancel()
        pendingReplan = Task {
            do {
                try await Task.sleep(for: debounce)
            } catch {
                return  // Cancelled by a later change.
            }
            await replanNow()
        }
    }

    /// Re-plans now, and returns when the pending requests match the plan.
    /// If a re-plan is already running, another runs after it (it may have
    /// read the store before the change that prompted this call).
    func replanNow() async {
        if let running = currentRun {
            rerunRequested = true
            await running.value
            return
        }
        let run = Task { await runReplans() }
        currentRun = run
        await run.value
    }

    private func runReplans() async {
        repeat {
            rerunRequested = false
            await replan()
        } while rerunRequested
        currentRun = nil
    }

    /// Removes pending reminder requests the plan doesn't have (or has at
    /// another time) and adds the planned ones that aren't pending. Without
    /// permission, or with every reminder off, removes them all and keeps
    /// the settings.
    private func replan() async {
        // Until permission is first read, leave what's pending alone.
        guard let authorization else { return }
        let pending = await center.pendingReminders()
        guard authorization == .allowed, settings.anyOn else {
            center.removePending(Array(pending.keys))
            return
        }

        let date = now()
        let calendar = Calendar.current
        let today = LoggedDay(date: date, timeZone: calendar.timeZone)
        // If the store can't be read, keep what's pending rather than
        // remind about meals that may already be logged.
        guard let loggedState = try? ReminderLoggedState.load(
            from: today,
            days: ReminderPlanner.windowDays,
            timeZone: calendar.timeZone,
            in: container.mainContext
        ) else { return }
        let plan = ReminderPlanner.plan(settings: settings, loggedState: loggedState, now: date, calendar: calendar)
        let planned = Dictionary(plan.map { ($0.identifier, $0) }, uniquingKeysWith: { first, _ in first })

        var stale: [String] = []
        for (identifier, fireDate) in pending {
            // Triggers match to the minute.
            if let reminder = planned[identifier], abs(reminder.fireDate.timeIntervalSince(fireDate)) <= 60 {
                continue
            }
            stale.append(identifier)
        }
        center.removePending(stale)
        // A reminder already shown today for something now logged would
        // be wrong in Notification Center.
        center.removeDelivered(Reminder.allCases
            .filter { loggedState[today]?.satisfies($0) ?? false }
            .map { ReminderPlanner.identifier(for: $0, on: today) })

        let kept = Set(pending.keys).subtracting(stale)
        let missing = plan.filter { !kept.contains($0.identifier) }
        if !missing.isEmpty {
            await center.add(missing)
        }
    }

    // MARK: Triggers

    /// Whether a `ModelContext.didSave` notification inserted, updated or
    /// deleted any model the planner reads.
    nonisolated static func touchesLoggedModels(_ userInfo: [AnyHashable: Any]?) -> Bool {
        guard let userInfo else { return false }
        let keys: [ModelContext.NotificationKey] = [.insertedIdentifiers, .updatedIdentifiers, .deletedIdentifiers]
        return keys.contains { key in
            let identifiers = userInfo[key.rawValue] as? [PersistentIdentifier] ?? []
            return identifiers.contains { loggedEntityNames.contains($0.entityName) }
        }
    }

    private nonisolated static let loggedEntityNames: Set<String> = [
        Schema.entityName(for: Meal.self),
        Schema.entityName(for: FoodEntry.self),
        Schema.entityName(for: WeightEntry.self),
    ]

    // MARK: Storage

    private func updateSettings(_ change: (inout ReminderSettings) -> Void) {
        var updated = settings
        change(&updated)
        guard updated != settings else { return }
        settings = updated
        Self.save(updated, to: defaults)
    }

    private static func loadSettings(from defaults: UserDefaults) -> ReminderSettings {
        guard
            let data = defaults.data(forKey: PreferenceKey.reminderSettings),
            let settings = try? JSONDecoder().decode(ReminderSettings.self, from: data)
        else { return .default }
        return settings
    }

    private static func save(_ settings: ReminderSettings, to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: PreferenceKey.reminderSettings)
    }
}
#endif

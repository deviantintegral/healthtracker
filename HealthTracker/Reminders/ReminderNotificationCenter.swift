#if os(iOS)
import Foundation
import HealthCore
import UserNotifications

/// Whether the app may show reminder notifications.
enum ReminderAuthorization: Equatable, Sendable {
    /// The user hasn't been asked yet.
    case notDetermined
    /// Alerts are allowed (including provisional and ephemeral delivery).
    case allowed
    /// The user turned notifications off for the app.
    case denied
}

/// The parts of the notification center the reminder scheduler uses. The
/// app uses `SystemReminderCenter`; UI tests and unit tests use
/// `InMemoryReminderCenter`, so they never show the system alert.
@MainActor
protocol ReminderNotificationCenter: AnyObject {
    func authorization() async -> ReminderAuthorization
    /// Asks for alert and sound permission. Returns whether it's allowed.
    func requestAuthorization() async -> Bool
    /// Pending reminder requests only (identifiers starting with
    /// `ReminderPlanner.identifierPrefix`), with their next fire dates.
    func pendingReminders() async -> [String: Date]
    func add(_ reminders: [PlannedReminder]) async
    func removePending(_ identifiers: [String])
    /// Removes delivered notifications from Notification Center.
    func removeDelivered(_ identifiers: [String])
}

/// `UNUserNotificationCenter`. The center is fetched in each method rather
/// than stored.
@MainActor
final class SystemReminderCenter: ReminderNotificationCenter {
    /// The `userInfo` key holding the reminder's raw value.
    nonisolated static let reminderKey = "reminder"

    func authorization() async -> ReminderAuthorization {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional, .ephemeral: return .allowed
        case .denied: return .denied
        case .notDetermined: return .notDetermined
        @unknown default: return .notDetermined
        }
    }

    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    func pendingReminders() async -> [String: Date] {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        var pending: [String: Date] = [:]
        for request in requests where request.identifier.hasPrefix(ReminderPlanner.identifierPrefix) {
            // A request without a next date (already delivered, or not a
            // calendar trigger) gets the distant past, so it never matches
            // a plan and is replaced.
            pending[request.identifier] = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() ?? .distantPast
        }
        return pending
    }

    func add(_ reminders: [PlannedReminder]) async {
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            content.userInfo = [Self.reminderKey: reminder.reminder.rawValue]
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger)
            // A failed add is retried by the next re-plan, which finds it
            // missing.
            try? await UNUserNotificationCenter.current().add(request)
        }
    }

    func removePending(_ identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func removeDelivered(_ identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}

/// Keeps requests in memory and answers permission from its properties.
/// Used by unit tests and by UI-test launches.
@MainActor
final class InMemoryReminderCenter: ReminderNotificationCenter {
    var status: ReminderAuthorization
    /// What the user answers when asked for permission.
    var grantsPermission: Bool
    private(set) var requests: [String: PlannedReminder] = [:]
    /// How many times permission was asked for.
    private(set) var requestCount = 0

    init(status: ReminderAuthorization = .notDetermined, grantsPermission: Bool = true) {
        self.status = status
        self.grantsPermission = grantsPermission
    }

    func authorization() async -> ReminderAuthorization {
        status
    }

    func requestAuthorization() async -> Bool {
        requestCount += 1
        // Like the system: only the first request shows an alert.
        if status == .notDetermined {
            status = grantsPermission ? .allowed : .denied
        }
        return status == .allowed
    }

    func pendingReminders() async -> [String: Date] {
        requests.mapValues(\.fireDate)
    }

    func add(_ reminders: [PlannedReminder]) async {
        for reminder in reminders {
            requests[reminder.identifier] = reminder
        }
    }

    func removePending(_ identifiers: [String]) {
        for identifier in identifiers {
            requests[identifier] = nil
        }
    }

    func removeDelivered(_ identifiers: [String]) {}
}
#endif

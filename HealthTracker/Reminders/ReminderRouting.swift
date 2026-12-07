#if os(iOS)
import Foundation
import HealthCore
import Observation
import UserNotifications

/// Holds a tapped reminder until a window handles it. Shared by every
/// window: the first active window takes the request, so only one opens
/// the form.
@Observable
@MainActor
final class ReminderRouter {
    /// Launch argument that, with `AppStore.uiTestingArgument`, delivers a
    /// tap on a reminder (`breakfast`, `lunch`, `dinner` or `weight`) at
    /// launch, through the same path as a real tap.
    nonisolated static let openArgument = "-open-reminder"

    /// The tapped reminder no window has handled yet.
    private(set) var pending: Reminder?
    /// Settings sheets on screen, in any window. A tap waits until they
    /// have closed (each closes itself when a tap arrives), because a
    /// section can't present its form over one.
    var openSettingsSheets = 0

    init(pending: Reminder? = nil) {
        self.pending = pending
    }

    /// A router holding the reminder a UI-test launch asks to open, if any.
    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> ReminderRouter {
        guard arguments.contains(AppStore.uiTestingArgument),
              let value = ReminderScheduler.argumentValue(openArgument, in: arguments)
        else { return ReminderRouter() }
        return ReminderRouter(pending: Reminder(rawValue: value))
    }

    /// Records a tap on `reminder`, replacing any request not yet handled.
    func open(_ reminder: Reminder) {
        pending = reminder
    }

    /// The pending request, cleared so no other window handles it.
    func take() -> Reminder? {
        defer { pending = nil }
        return pending
    }
}

/// The notification center's delegate: shows reminders that fire while the
/// app is on screen as banners, and hands taps to the router. Set at launch,
/// so a tap that launches the app is delivered.
final class ReminderNotificationDelegate: NSObject, UNUserNotificationCenterDelegate, Sendable {
    private let router: ReminderRouter

    init(router: ReminderRouter) {
        self.router = router
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let request = response.notification.request
        let rawValue = request.content.userInfo[SystemReminderCenter.reminderKey] as? String
        guard let reminder = rawValue.flatMap(Reminder.init(rawValue:))
            ?? ReminderPlanner.reminder(fromIdentifier: request.identifier)
        else { return }
        let router = router
        await MainActor.run {
            router.open(reminder)
        }
    }
}

extension Reminder {
    /// The form a tap on this reminder opens: Add Food for today's meal of
    /// its type, or a new weight entry.
    var newItem: NewItem {
        if let mealType { .addFood(mealType) } else { .weight }
    }
}
#endif
// scratch: exercises the single-class CI path; do not merge

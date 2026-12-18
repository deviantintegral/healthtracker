#if os(iOS)
import HealthCore
import SwiftUI

/// Settings > Reminders on iPhone and iPad: a switch per reminder and, when
/// it's on, its time. When notifications are off for the app, it says so
/// and links to the app's page in iOS Settings; the switches and times are
/// disabled and keep their values. The Mac has no reminders.
struct RemindersSettingsSection: View {
    /// Optional, so previews and tests without a scheduler don't crash.
    @Environment(ReminderScheduler.self) private var reminders: ReminderScheduler?

    var body: some View {
        if let reminders {
            ReminderRows(reminders: reminders)
        }
    }
}

private struct ReminderRows: View {
    let reminders: ReminderScheduler
    @Environment(\.openURL) private var openURL

    /// Reminders being turned on while permission is checked or asked for.
    /// They show as on until `setEnabled` finishes; clearing them then
    /// re-renders the switch, so one that couldn't stay on turns back off.
    @State private var turningOn: Set<Reminder> = []

    var body: some View {
        Section {
            if isDenied {
                deniedNotice
            }
            ForEach(Reminder.allCases) { reminder in
                // While notifications are off the switches can't do
                // anything, so they don't look as if they could. Their
                // values stay, for when notifications are back on.
                Toggle(reminder.name, isOn: isOn(reminder))
                    .disabled(isDenied)
                    .accessibilityIdentifier("reminder-toggle-\(reminder.rawValue)")
                if reminders.showsOn(reminder) {
                    DatePicker("Time", selection: time(reminder), displayedComponents: .hourAndMinute)
                        .disabled(isDenied)
                        .accessibilityLabel(Text("\(reminder.name) time"))
                        .accessibilityIdentifier("reminder-time-\(reminder.rawValue)")
                }
            }
        } footer: {
            // Reminders are planned a few days ahead each time the app
            // opens, which is why they pause without it.
            Text("A reminder is skipped when that meal or the day’s weight is already logged. Reminders are kept on this device only. They pause after \(ReminderPlanner.windowDays) days without opening HealthTracker, and start again when you open it.")
                .accessibilityIdentifier("reminders-footer")
        }
    }

    private var isDenied: Bool { reminders.authorization == .denied }

    @ViewBuilder
    private var deniedNotice: some View {
        Label {
            Text("Notifications are off for HealthTracker. Turn them on in Settings to get reminders.")
        } icon: {
            Image(systemName: "bell.slash")
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("reminders-denied")
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            Button("Open Settings") { openURL(url) }
                .accessibilityIdentifier("reminders-open-settings")
        }
    }

    private func isOn(_ reminder: Reminder) -> Binding<Bool> {
        Binding(
            get: { turningOn.contains(reminder) || reminders.showsOn(reminder) },
            set: { newValue in
                // Ignore taps while permission is being asked for, so an
                // off tap can't race the pending on.
                guard !turningOn.contains(reminder) else { return }
                if newValue {
                    turningOn.insert(reminder)
                }
                Task {
                    await reminders.setEnabled(newValue, for: reminder)
                    turningOn.remove(reminder)
                }
            }
        )
    }

    /// The reminder's hour and minute as a time today, for the picker.
    private func time(_ reminder: Reminder) -> Binding<Date> {
        Binding(
            get: {
                let time = reminders.settings[reminder].time
                return Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: .now) ?? .now
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                guard let hour = components.hour, let minute = components.minute else { return }
                reminders.setTime(ReminderTime(hour: hour, minute: minute), for: reminder)
            }
        )
    }
}
#endif

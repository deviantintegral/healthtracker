import HealthCore
import SwiftUI

extension FocusedValues {
    /// The day shown by the focused window's Log, for ⌘[ and ⌘].
    @Entry var logDay: Binding<LoggedDay>?
}

extension LoggedDay {
    static var today: LoggedDay { LoggedDay(date: .now, timeZone: .current) }
}

/// Previous/next buttons around a date picker.
struct DayNavigationBar: View {
    @Binding var day: LoggedDay

    var body: some View {
        HStack {
            Button("Previous Day", systemImage: "chevron.backward") { day = day.adding(days: -1) }
                .labelStyle(.iconOnly)
            Spacer()
            DatePicker("Day", selection: date, displayedComponents: .date)
                .labelsHidden()
            if day != .today {
                Button("Today") { day = .today }
            }
            Spacer()
            Button("Next Day", systemImage: "chevron.forward") { day = day.adding(days: 1) }
                .labelStyle(.iconOnly)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private var date: Binding<Date> {
        Binding(
            get: { day.start(in: .current) },
            set: { day = LoggedDay(date: $0, timeZone: .current) }
        )
    }
}

/// View menu commands to move the focused window's Log by a day, or its
/// Trends inspector by a day or week (Previous Week and Next Week on the
/// weekly ranges; Go to Today shows the latest).
struct DayCommands: Commands {
    @FocusedValue(\.logDay) private var day
    @FocusedValue(\.trendInspected) private var inspected
    @FocusedValue(\.trendSteps) private var steps

    var body: some Commands {
        CommandGroup(after: .sidebar) {
            Button {
                if let day {
                    day.wrappedValue = day.wrappedValue.adding(days: -1)
                } else if let previous = steps?.previous {
                    inspected?.wrappedValue = previous
                }
            } label: {
                Text(byWeek ? "Previous Week" : "Previous Day")
            }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(day == nil && (inspected == nil || steps?.previous == nil))
            Button {
                if let day {
                    day.wrappedValue = day.wrappedValue.adding(days: 1)
                } else if let next = steps?.next {
                    inspected?.wrappedValue = next
                }
            } label: {
                Text(byWeek ? "Next Week" : "Next Day")
            }
            .keyboardShortcut("]", modifiers: .command)
            .disabled(day == nil && (inspected == nil || steps?.next == nil))
            Button("Go to Today") {
                if let day {
                    day.wrappedValue = .today
                } else {
                    inspected?.wrappedValue = nil
                }
            }
            .keyboardShortcut("t", modifiers: [.command, .shift])
            // Trends: already on the latest day or week.
            .disabled(day == nil && (inspected == nil || steps?.next == nil))
        }
    }

    /// Trends' weekly ranges step by week.
    private var byWeek: Bool {
        day == nil && steps?.isWeekly == true
    }
}

import HealthCore
import SwiftUI

extension FocusedValues {
    /// The day shown by the focused window's Log, for ⌘[ and ⌘].
    @Entry var logDay: Binding<LoggedDay>?
}

extension LoggedDay {
    static var today: LoggedDay { LoggedDay(date: .now, timeZone: .current) }
}

extension LoggedDay {
    /// The day bar's name for this day: "Today", "Yesterday", "Tomorrow",
    /// or its weekday and date ("Tue, Dec 15"), with the year when it
    /// isn't the current one (HealthCore's `DayLabel`).
    func label(today: LoggedDay = .today) -> String {
        switch DayLabel(self, today: today) {
        case .today: String(localized: "Today")
        case .yesterday: String(localized: "Yesterday")
        case .tomorrow: String(localized: "Tomorrow")
        case .date(let includesYear):
            includesYear
                ? start(in: .current).formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
                : start(in: .current).formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        }
    }

    /// What VoiceOver reads for the day bar's label: the name and the full
    /// date ("Today, Wednesday, December 16"), so "Today" is never all it
    /// hears.
    func spokenLabel(today: LoggedDay = .today) -> String {
        let date = start(in: .current).formatted(.dateTime.weekday(.wide).month(.wide).day().year())
        switch DayLabel(self, today: today) {
        case .date: return date
        default: return String(localized: "\(label(today: today)), \(date)")
        }
    }
}

/// Previous and Next Day around the day's name, a button that opens a
/// calendar. On iOS a horizontal swipe on the bar changes day too; the
/// list below has no such gesture, so swipe-to-delete is untouched.
struct DayNavigationBar: View {
    @Binding var day: LoggedDay
    @State private var choosingDate = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack {
            Button {
                day = day.adding(days: -1)
            } label: {
                Label("Previous Day", systemImage: "chevron.backward")
                    .labelStyle(.iconOnly)
                    .minimumHitTarget()
            }
            Spacer()
            // At accessibility sizes there's no room for Today beside the
            // day, so it goes under it.
            if dynamicTypeSize.isAccessibilitySize {
                VStack {
                    dayAndToday
                }
            } else {
                dayAndToday
            }
            Spacer()
            Button {
                day = day.adding(days: 1)
            } label: {
                Label("Next Day", systemImage: "chevron.forward")
                    .labelStyle(.iconOnly)
                    .minimumHitTarget()
            }
        }
        .padding(.horizontal)
        #if os(macOS)
        .padding(.vertical, 8)
        #else
        // No vertical padding: the chevrons' 44-point hit areas already
        // make the bar as tall as a row.
        .contentShape(.rect)
        // Simultaneous, so a swipe that starts on the day's name or a
        // button still changes day; a tap still presses the button.
        .simultaneousGesture(swipe)
        #endif
    }

    /// The day's name, which opens a calendar, and Today on another day.
    @ViewBuilder
    private var dayAndToday: some View {
        Button {
            choosingDate = true
        } label: {
            Text(day.label())
                .font(.headline)
                // Wraps at accessibility sizes, rather than shrinking.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.8)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(day.spokenLabel())
        .accessibilityHint("Opens a calendar to choose the day.")
        .accessibilityIdentifier("log-day-label")
        .popover(isPresented: $choosingDate) {
            DatePicker("Day", selection: date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .padding()
                .frame(minWidth: 320)
                .presentationCompactAdaptation(.popover)
                .accessibilityIdentifier("log-day-picker")
        }
        if day != .today {
            Button("Today") { day = .today }
                .accessibilityIdentifier("log-day-today")
        }
    }

    #if os(iOS)
    /// A horizontal swipe past a threshold: to the left shows the next
    /// day, to the right the previous one. Taps still reach the buttons.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let width = value.translation.width
                guard abs(width) > 60, abs(width) > abs(value.translation.height) * 2 else { return }
                day = day.adding(days: width < 0 ? 1 : -1)
            }
    }
    #endif

    /// The calendar's date. Choosing one closes it.
    private var date: Binding<Date> {
        Binding(
            get: { day.start(in: .current) },
            set: {
                day = LoggedDay(date: $0, timeZone: .current)
                choosingDate = false
            }
        )
    }
}

/// View menu commands to move the focused window's Log by a day, or its
/// Trends inspector by a day, week or month (Previous Week and Next Week on
/// the weekly ranges, Previous Month and Next Month when All is drawn by
/// month; Go to Today shows the latest).
struct DayCommands: Commands {
    @FocusedValue(\.logDay) private var day
    @FocusedValue(\.trendInspected) private var inspected
    @FocusedValue(\.trendSteps) private var steps
    /// The Log's forms are for the day behind them, so it stays put.
    @FocusedValue(\.openForms) private var openForms

    var body: some Commands {
        CommandGroup(after: .sidebar) {
            Button {
                openForms.ifNoFormIsOpen {
                    if let day {
                        day.wrappedValue = day.wrappedValue.adding(days: -1)
                    } else if let previous = steps?.previous {
                        inspected?.wrappedValue = previous
                    }
                }
            } label: {
                Text(trendSteps?.previousTitle ?? "Previous Day")
            }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(day == nil && (inspected == nil || steps?.previous == nil))
            Button {
                openForms.ifNoFormIsOpen {
                    if let day {
                        day.wrappedValue = day.wrappedValue.adding(days: 1)
                    } else if let next = steps?.next {
                        inspected?.wrappedValue = next
                    }
                }
            } label: {
                Text(trendSteps?.nextTitle ?? "Next Day")
            }
            .keyboardShortcut("]", modifiers: .command)
            .disabled(day == nil && (inspected == nil || steps?.next == nil))
            Button("Go to Today") {
                openForms.ifNoFormIsOpen {
                    if let day {
                        day.wrappedValue = .today
                    } else {
                        inspected?.wrappedValue = nil
                    }
                }
            }
            .keyboardShortcut("t", modifiers: [.command, .shift])
            // Trends: already on the latest day or week.
            .disabled(day == nil && (inspected == nil || steps?.next == nil))
        }
    }

    /// Trends' steps, which name the commands by week or month; `nil` in
    /// the Log, which steps by day.
    private var trendSteps: TrendSteps? {
        day == nil ? steps : nil
    }
}

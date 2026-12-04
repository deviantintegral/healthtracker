import HealthCore
import SwiftUI

extension FocusedValues {
    /// The focused window's Trends range. Set only while that window shows
    /// Trends, so the range commands are disabled elsewhere.
    @Entry var trendRange: Binding<TrendRange>?
}

/// View menu items that switch the focused window's Trends range
/// (⌥⌘1–⌥⌘4). The current range is checked.
struct TrendRangeCommands: Commands {
    @FocusedValue(\.trendRange) private var range

    var body: some Commands {
        CommandGroup(before: .sidebar) {
            ForEach(Array(TrendRange.allCases.enumerated()), id: \.element) { index, option in
                Toggle(option.title, isOn: Binding(
                    get: { range?.wrappedValue == option },
                    set: { if $0 { range?.wrappedValue = option } }
                ))
                .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.command, .option])
                .disabled(range == nil)
            }
            Divider()
        }
    }
}

import SwiftUI
import Testing
@testable import HealthTracker

/// A list's context menu acts on the rows still selected when an item is
/// chosen (issue #425). The rule itself is tested in HealthCore
/// (`SelectionMenuRuleTests`).
@MainActor
struct SelectionMenuTargetTests {
    /// A list's selection, as the menu's items read it through a binding.
    private final class Selection: @unchecked Sendable {
        var rows: Set<String>

        init(_ rows: Set<String>) {
            self.rows = rows
        }

        var binding: Binding<Set<String>> {
            Binding(get: { self.rows }, set: { self.rows = $0 })
        }
    }

    @Test func aMenuOnTheSelectionLeavesOutRowsDeselectedSinceItOpened() {
        let selection = Selection(["yogurt", "salad"])
        let target = SelectionMenuTarget(["yogurt", "salad"], selection: selection.binding)
        #expect(target.current == ["yogurt", "salad"])

        // The Mac's delayed deselection after a click on one of the rows.
        selection.rows = ["yogurt"]
        #if os(macOS)
        #expect(target.current == ["yogurt"])
        #else
        #expect(target.current == ["yogurt", "salad"])
        #endif
    }

    @Test func aMenuOnARowOutsideTheSelectionKeepsItsRow() {
        let selection = Selection(["yogurt", "salad"])
        let target = SelectionMenuTarget(["soup"], selection: selection.binding)
        selection.rows = ["yogurt"]
        #expect(target.current == ["soup"])
    }
}

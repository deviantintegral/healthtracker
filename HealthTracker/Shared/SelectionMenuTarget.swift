import HealthCore
import SwiftUI

/// The rows a list's context menu acts on (`contextMenu(forSelectionType:)`).
///
/// SwiftUI builds the menu's items once, for the rows it opens on. On the
/// Mac the selection can still change under the open menu: after a click
/// on one of several selected rows, AppKit waits for the double-click
/// interval before selecting that row alone, and a right-click before then
/// opens the menu for all of them (issue #425). So an item that acts on
/// several rows reads `current` in its action, and leaves out the rows
/// deselected meanwhile (HealthCore's `SelectionMenuRule`).
///
/// Titles and disabled states stay as built: the open menu isn't redrawn.
struct SelectionMenuTarget<ID: Hashable> {
    private let items: Set<ID>
    private let selectionAtOpen: Set<ID>
    private let selection: Binding<Set<ID>>

    /// Make it while building the menu for `items`.
    init(_ items: Set<ID>, selection: Binding<Set<ID>>) {
        self.items = items
        selectionAtOpen = selection.wrappedValue
        self.selection = selection
    }

    /// The rows to act on now. Read it in an item's action, never while
    /// building the menu.
    var current: Set<ID> {
        #if os(macOS)
        SelectionMenuRule.targets(of: items, selectionAtOpen: selectionAtOpen, selection: selection.wrappedValue)
        #else
        items
        #endif
    }
}

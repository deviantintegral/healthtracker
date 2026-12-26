/// Which rows an item of a list's context menu acts on when it is chosen.
///
/// A context menu's items are built once, when the menu opens, for the
/// rows it opened on. On the Mac the selection can still change under an
/// open menu: a click on one of several selected rows only selects that
/// row alone once the double-click interval has passed, because a second
/// click would act on them all. A right-click before then opens the menu
/// for every row, and then the others are deselected (issue #425).
public enum SelectionMenuRule {
    /// The rows to act on.
    ///
    /// A menu opened on the selection follows it: rows deselected since
    /// are left out, so an item never acts on a row that no longer looks
    /// selected. A menu opened on a row outside the selection keeps its
    /// rows, whatever is selected.
    ///
    /// - Parameters:
    ///   - items: the rows the menu opened on.
    ///   - selectionAtOpen: the selection when it opened.
    ///   - selection: the selection now.
    public static func targets<ID: Hashable>(of items: Set<ID>, selectionAtOpen: Set<ID>, selection: Set<ID>) -> Set<ID> {
        items == selectionAtOpen ? items.intersection(selection) : items
    }
}

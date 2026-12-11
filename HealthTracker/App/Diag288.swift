import SwiftUI

/// DIAGNOSTIC BRANCH ONLY (#288). Launch arguments that turn off parts of
/// Foods to find what starts the stalled animation.
enum Diag288 {
    private static func flag(_ name: String) -> Bool {
        UITestSeed.isUITesting && ProcessInfo.processInfo.arguments.contains(name)
    }

    /// `-diag-no-animations`: `UIView.setAnimationsEnabled(false)` at launch.
    static var noAnimations: Bool { flag("-diag-no-animations") }
    /// `-diag-no-search`: Foods has no `.searchable`.
    static var noSearch: Bool { flag("-diag-no-search") }
    /// `-diag-no-edit-bars`: Foods has no bottom-bar item and no tab bar
    /// visibility modifier.
    static var noEditBars: Bool { flag("-diag-no-edit-bars") }
    /// `-diag-search-automatic`: the search field in its automatic placement.
    static var searchAutomatic: Bool { flag("-diag-search-automatic") }
}

extension View {
    @ViewBuilder
    func diag288(_ apply: Bool, _ transform: (Self) -> some View) -> some View {
        if apply { transform(self) } else { self }
    }
}

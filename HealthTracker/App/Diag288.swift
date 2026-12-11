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

struct Diag288Search: ViewModifier {
    @Binding var text: String
    @Binding var isPresented: Bool
    let placement: SearchFieldPlacement

    func body(content: Content) -> some View {
        if Diag288.noSearch {
            content
        } else {
            content.searchable(
                text: $text,
                isPresented: $isPresented,
                placement: Diag288.searchAutomatic ? .automatic : placement,
                prompt: "Search Foods"
            )
        }
    }
}

struct Diag288TabBar: ViewModifier {
    let editing: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        if Diag288.noEditBars {
            content
        } else {
            content.toolbar(editing ? .hidden : .automatic, for: .tabBar)
        }
        #else
        content
        #endif
    }
}

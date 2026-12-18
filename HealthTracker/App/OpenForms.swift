import Observation
import SwiftUI

/// The forms open as sheets in one window (New Meal, Add Food, Edit Food,
/// Log Weight and so on). A tapped reminder waits until they have closed,
/// so its form never replaces one in progress (issue #310). `RootView`
/// puts one in each window's environment on iOS; the Mac has no reminders
/// and none.
@Observable
@MainActor
final class OpenForms {
    var count = 0
}

extension View {
    /// Counts this sheet's content as an open form in its window for as
    /// long as it's on screen. Put it on what a section's sheet shows.
    func countsAsOpenForm() -> some View {
        modifier(OpenFormCounter())
    }
}

private struct OpenFormCounter: ViewModifier {
    @Environment(OpenForms.self) private var openForms: OpenForms?

    func body(content: Content) -> some View {
        content
            .onAppear { openForms?.count += 1 }
            .onDisappear { openForms?.count -= 1 }
    }
}

import SwiftUI

extension View {
    /// Makes this view's body depend on `value`, so changing it re-renders
    /// the view.
    ///
    /// On macOS, a toolbar button's action that sets state the view only
    /// passes on as a binding, such as `sheet` in `.sheet(item: $sheet)`,
    /// doesn't re-render the view, so the sheet isn't presented. It appears
    /// only if something else happens to re-render the view. On the CI
    /// runner a + button after a section switch presented its sheet 0 times
    /// in 20; with this, 20 in 20 (issue #34). Read the presentation state
    /// here in any view whose toolbar presents it.
    func observes<Value: Equatable>(_ value: Value) -> some View {
        onChange(of: value) {}
    }
}

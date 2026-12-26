import Observation
import SwiftUI
#if os(macOS)
import AppKit
#endif

/// The forms open as sheets in one window (New Meal, Add Food, Edit Food,
/// Log Weight and so on), with the window's other sheets and backup
/// messages. While there is one, menu commands that would replace it do
/// nothing (issue #436), and a tapped reminder waits until it has closed
/// (issue #310). `RootView` puts one in each window's environment; the
/// Mac's Settings window has none.
@Observable
@MainActor
final class OpenForms {
    var count = 0
}

extension FocusedValues {
    /// The focused window's open forms, for `ifNoFormIsOpen`. `nil` in a
    /// window without `RootView`, such as Settings on the Mac.
    @Entry var openForms: OpenForms?
}

extension OpenForms? {
    /// Runs a menu command's action, unless the focused window shows a form.
    /// Then it does nothing, and the Mac beeps. For commands that open a
    /// sheet, or change what is behind one.
    ///
    /// It asks when the command is chosen, instead of disabling the command
    /// while a form is open. On macOS, SwiftUI sometimes dropped the menu
    /// update when a form closed: every value was right again, but the
    /// commands stayed disabled until something else changed the menu.
    @MainActor
    func ifNoFormIsOpen(_ action: () -> Void) {
        if let self, self.count > 0 {
            #if os(macOS)
            NSSound.beep()
            #endif
        } else {
            action()
        }
    }
}

extension View {
    /// Counts this sheet's content as an open form in its window for as
    /// long as it's on screen. Put it on what a section's sheet shows.
    func countsAsOpenForm() -> some View {
        modifier(OpenFormCounter())
    }

    /// Also counts an open form while `isOpen`, for a view whose sheet can
    /// hand over to another without closing first (the Log's New Meal goes
    /// straight on to Add Food). The old sheet's content disappears before
    /// the new one's appears, and a tapped reminder must not open in that
    /// gap. Put it on the view that presents the sheet, with
    /// `countsAsOpenForm()` still on the sheet's content.
    func countsAsOpenForm(while isOpen: Bool) -> some View {
        modifier(OpenFormFlag(isOpen: isOpen))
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

private struct OpenFormFlag: ViewModifier {
    let isOpen: Bool
    @Environment(OpenForms.self) private var openForms: OpenForms?
    @State private var counted = false

    func body(content: Content) -> some View {
        content
            .onAppear { count(isOpen) }
            .onChange(of: isOpen) { _, open in count(open) }
            .onDisappear { count(false) }
    }

    private func count(_ open: Bool) {
        guard open != counted else { return }
        counted = open
        openForms?.count += open ? 1 : -1
    }
}

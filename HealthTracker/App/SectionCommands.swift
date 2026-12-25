import SwiftUI

extension FocusedValues {
    /// The focused window's selected section. Lets menu commands act on the
    /// active window; later plans add their own focused values the same way.
    @Entry var selectedSection: Binding<AppSection>?
}

/// View menu items that switch sections in the focused window (⌘1–⌘5).
struct SectionCommands: Commands {
    @FocusedValue(\.selectedSection) private var selection
    /// Switching would close an open form.
    @FocusedValue(\.openForms) private var openForms

    var body: some Commands {
        CommandGroup(before: .sidebar) {
            ForEach(Array(AppSection.allCases.enumerated()), id: \.element) { index, section in
                Button(section.title) {
                    openForms.ifNoFormIsOpen { selection?.wrappedValue = section }
                }
                .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                .disabled(selection == nil)
            }
            Divider()
        }
    }
}

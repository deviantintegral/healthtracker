import SwiftUI

/// Something the File menu can create in the focused window.
enum NewItem: String, Identifiable {
    case meal
    case food
    case weight

    var id: Self { self }

    /// The section that shows the new item.
    var section: AppSection {
        switch self {
        case .meal: .log
        case .food: .foods
        case .weight: .weight
        }
    }
}

extension FocusedValues {
    /// Set by the focused window; a command sets it to open that item's form.
    @Entry var newItem: Binding<NewItem?>?
}

/// File menu items after the system New Window (⌘N). Replacing the
/// `.newItem` group would also remove the action macOS uses to open the
/// first window at launch, so these are added after it instead.
struct NewItemCommands: Commands {
    @FocusedValue(\.newItem) private var newItem

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("New Meal") { newItem?.wrappedValue = .meal }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(newItem == nil)
            Button("New Food") { newItem?.wrappedValue = .food }
                .disabled(newItem == nil)
            Button("New Weight Entry") { newItem?.wrappedValue = .weight }
                .disabled(newItem == nil)
        }
    }
}

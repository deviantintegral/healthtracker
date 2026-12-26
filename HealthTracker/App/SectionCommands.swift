import SwiftUI

extension FocusedValues {
    /// The focused window's selected section. Lets menu commands act on the
    /// active window; later plans add their own focused values the same way.
    @Entry var selectedSection: Binding<AppSection>?
    /// Set by the focused window while a restaurant menu is saved.
    @Entry var showRestaurants: ShowRestaurantsAction?
}

/// View > Show Restaurants.
///
/// It compares equal by `id` (the window's), not by its closure, as
/// `LogFoodAction` does.
struct ShowRestaurantsAction: Equatable {
    let id: RestaurantNavigation.ID
    let perform: () -> Void

    static func == (lhs: ShowRestaurantsAction, rhs: ShowRestaurantsAction) -> Bool {
        lhs.id == rhs.id
    }
}

/// View menu items that switch sections in the focused window (⌘1–⌘5), and
/// Show Restaurants (⌃⌘R), which opens Foods' Restaurants list.
struct SectionCommands: Commands {
    @FocusedValue(\.selectedSection) private var selection
    @FocusedValue(\.showRestaurants) private var showRestaurants
    /// Switching, or showing Restaurants, would close an open form.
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
            Button("Show Restaurants") { openForms.ifNoFormIsOpen { showRestaurants?.perform() } }
                .keyboardShortcut("r", modifiers: [.command, .control])
                .disabled(showRestaurants == nil)
            Divider()
        }
    }
}

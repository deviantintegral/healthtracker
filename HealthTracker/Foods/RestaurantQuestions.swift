import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The restaurant being renamed, with the name typed so far.
struct RestaurantRename: Identifiable {
    let id = UUID()
    let menu: RestaurantMenu
    var name: String

    @MainActor
    init(menu: RestaurantMenu) {
        self.menu = menu
        name = menu.name
    }
}

/// The restaurant waiting to be deleted, with what the question names. Read
/// when it's asked: a menu deleted meanwhile has no name.
struct RestaurantDeletion: Identifiable {
    let id = UUID()
    let menu: RestaurantMenu
    let name: String
    let title: String

    @MainActor
    init(menu: RestaurantMenu, foodCount: Int) {
        self.menu = menu
        name = menu.name
        title = RestaurantMenuListing.deleteQuestion(name: menu.name, foodCount: foodCount)
    }
}

/// Food > Rename Restaurant…, Import Newer Menu… and Delete Restaurant….
struct RestaurantActions {
    let rename: () -> Void
    let importNewer: () -> Void
    let delete: () -> Void
}

extension FocusedValues {
    /// Set while the focused window shows a restaurant, or has one selected.
    @Entry var restaurantActions: RestaurantActions?
}

/// Offers View > Show Restaurants in a window while a menu is saved. Its own
/// modifier: the query doesn't belong in the root view's long body.
struct RestaurantsCommand: ViewModifier {
    @Binding var newItem: NewItem?
    @Query private var menus: [RestaurantMenu]

    func body(content: Content) -> some View {
        content.focusedSceneValue(
            \.showRestaurants, menus.isEmpty ? nil : ShowRestaurantsAction { newItem = .restaurants })
    }
}

extension View {
    /// The Rename and Delete questions of the Restaurants screens, each one
    /// undoable change.
    func restaurantQuestions(
        renaming: Binding<RestaurantRename?>,
        deleting: Binding<RestaurantDeletion?>,
        onDeleted: @escaping (UndoOffer?) -> Void
    ) -> some View {
        modifier(RestaurantQuestions(renaming: renaming, deleting: deleting, onDeleted: onDeleted))
    }
}

private struct RestaurantQuestions: ViewModifier {
    @Binding var renaming: RestaurantRename?
    @Binding var deleting: RestaurantDeletion?
    let onDeleted: (UndoOffer?) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager

    func body(content: Content) -> some View {
        content
            .alert(
                "Rename Restaurant",
                isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
                presenting: renaming
            ) { rename in
                TextField("Name", text: Binding(get: { renaming?.name ?? rename.name }, set: { renaming?.name = $0 }))
                    .accessibilityIdentifier("restaurant-rename-name")
                Button("Rename") { save(rename.menu, as: renaming?.name ?? rename.name) }
                    .disabled((renaming?.name ?? rename.name).trimmed.isEmpty)
                    .accessibilityIdentifier("restaurant-rename-confirm")
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog(
                deleting?.title ?? "",
                isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                titleVisibility: .visible,
                presenting: deleting
            ) { deletion in
                Button("Delete Restaurant", role: .destructive) { delete(deletion) }
                    .accessibilityIdentifier("restaurant-delete-confirm")
            } message: { _ in
                Text("Foods you’ve added to My Foods stay.")
            }
    }

    private func save(_ menu: RestaurantMenu, as name: String) {
        guard !menu.isDeleted, !name.trimmed.isEmpty, name.trimmed != menu.name else { return }
        // Only an empty name is refused, and that was checked.
        modelContext.edit(undoManager: undoManager) {
            try? RestaurantMenuStore.rename(menu, to: name)
        }
        undoManager?.setActionName(String(localized: "Rename Restaurant"))
    }

    private func delete(_ deletion: RestaurantDeletion) {
        guard !deletion.menu.isDeleted else { return }
        modelContext.edit(undoManager: undoManager) {
            RestaurantMenuStore.delete(deletion.menu, in: modelContext)
        }
        onDeleted(UndoOffer.after(
            actionName: String(localized: "Delete Restaurant"),
            message: String(localized: "Deleted \(deletion.name)"),
            undoManager: undoManager
        ))
    }
}

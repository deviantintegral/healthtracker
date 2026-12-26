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
///
/// It compares equal by `id`, not by its closures, as `LogFoodAction` does.
struct RestaurantActions: Equatable {
    /// The restaurant, and which screen acts on it: its open menu, or the
    /// list where it's selected. The two present their own questions.
    struct ID: Hashable {
        let restaurant: PersistentIdentifier
        let isOpen: Bool
    }

    let id: ID
    let rename: () -> Void
    let importNewer: () -> Void
    let delete: () -> Void

    static func == (lhs: RestaurantActions, rhs: RestaurantActions) -> Bool {
        lhs.id == rhs.id
    }
}

extension FocusedValues {
    /// Set while the focused window shows a restaurant, or has one selected.
    @Entry var restaurantActions: RestaurantActions?
}

/// Offers View > Show Restaurants in a window while a menu is saved. Its own
/// modifier: the query doesn't belong in the root view's long body.
struct RestaurantsCommand: ViewModifier {
    /// The window's.
    let id: RestaurantNavigation.ID
    let show: () -> Void
    @Query private var menus: [RestaurantMenu]

    func body(content: Content) -> some View {
        content.focusedSceneValue(
            \.showRestaurants, menus.isEmpty ? nil : ShowRestaurantsAction(id: id, perform: show))
    }
}

extension View {
    /// The Rename and Delete questions of the Restaurants screens, each one
    /// undoable change. `onGone` runs when Rename finds that the restaurant
    /// was deleted meanwhile, in another window or by sync, to say so.
    func restaurantQuestions(
        renaming: Binding<RestaurantRename?>,
        deleting: Binding<RestaurantDeletion?>,
        onGone: @escaping () -> Void,
        onDeleted: @escaping (UndoOffer?) -> Void
    ) -> some View {
        modifier(RestaurantQuestions(renaming: renaming, deleting: deleting, onGone: onGone, onDeleted: onDeleted))
    }
}

private struct RestaurantQuestions: ViewModifier {
    @Binding var renaming: RestaurantRename?
    @Binding var deleting: RestaurantDeletion?
    let onGone: () -> Void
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
        guard let menu = modelContext.liveModel(of: menu) else {
            onGone()
            return
        }
        guard !name.trimmed.isEmpty, name.trimmed != menu.name else { return }
        // Only an empty name is refused, and that was checked.
        modelContext.edit(undoManager: undoManager) {
            try? RestaurantMenuStore.rename(menu, to: name)
        }
        undoManager?.setActionName(String(localized: "Rename Restaurant"))
    }

    private func delete(_ deletion: RestaurantDeletion) {
        // Deleted meanwhile: there's nothing left to do.
        guard let menu = modelContext.liveModel(of: deletion.menu) else { return }
        modelContext.edit(undoManager: undoManager) {
            RestaurantMenuStore.delete(menu, in: modelContext)
        }
        onDeleted(UndoOffer.after(
            actionName: String(localized: "Delete Restaurant"),
            message: String(localized: "Deleted \(deletion.name)"),
            undoManager: undoManager
        ))
    }
}

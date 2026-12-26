import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The saved restaurants, pushed from Foods. Choosing one shows its menu.
struct RestaurantsView: View {
    @Bindable var navigation: RestaurantNavigation

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @Query(Self.byName) private var menus: [RestaurantMenu]

    @State private var selection: PersistentIdentifier?
    /// Each menu's number of foods, decoded once per change.
    @State private var foodCounts: [PersistentIdentifier: (modifiedAt: Date, count: Int)] = [:]
    @State private var renaming: RestaurantRename?
    @State private var deleting: RestaurantDeletion?
    /// Rename found that the restaurant had been deleted meanwhile.
    @State private var restaurantDeleted = false
    @State private var sheet: ListSheet?
    @State private var undoOffer: UndoOffer?

    /// `RestaurantMenuStore.menus`'s order, as a query that follows changes.
    private static let byName = FetchDescriptor<RestaurantMenu>(
        sortBy: [SortDescriptor(\.name, comparator: .localizedStandard), SortDescriptor(\.createdAt)])

    private enum ListSheet: Identifiable {
        /// A new menu, or a newer one for a saved restaurant.
        case importMenu(into: RestaurantMenu?)

        var id: AnyHashable {
            switch self {
            case .importMenu(let menu): AnyHashable(menu?.persistentModelID)
            }
        }
    }

    private struct Stamp: Equatable {
        let id: PersistentIdentifier
        let modifiedAt: Date
    }

    private var saved: [RestaurantMenu] { menus.filter { !$0.isDeleted } }

    private func menu(_ id: PersistentIdentifier?) -> RestaurantMenu? {
        saved.first { $0.persistentModelID == id }
    }

    private var isPresenting: Bool { sheet != nil || renaming != nil || deleting != nil || restaurantDeleted }

    var body: some View {
        List(selection: $selection) {
            ForEach(saved) { menu in
                row(menu)
                    .tag(menu.persistentModelID)
            }
        }
        .contextMenu(forSelectionType: PersistentIdentifier.self) { ids in
            if let menu = menu(ids.first) {
                Button("Rename…", systemImage: "pencil") { rename(menu) }
                    .accessibilityIdentifier("restaurant-rename")
                Button("Import Newer Menu…", systemImage: "square.and.arrow.down") { sheet = .importMenu(into: menu) }
                    .accessibilityIdentifier("restaurant-import-newer")
                Button("Delete Restaurant…", systemImage: "trash", role: .destructive) { askToDelete(menu) }
                    .accessibilityIdentifier("restaurant-delete")
            }
        } primaryAction: { ids in
            navigation.openRestaurant = ids.first
        }
        #if os(macOS)
        .onDeleteCommand {
            if let menu = menu(selection) { askToDelete(menu) }
        }
        #endif
        .overlay {
            if saved.isEmpty {
                ContentUnavailableView {
                    Label("No Restaurants", systemImage: "menucard")
                } description: {
                    Text("Import a restaurant’s menu to browse it and log its foods.")
                } actions: {
                    Button("Import Restaurant Menu…") { sheet = .importMenu(into: nil) }
                        .accessibilityIdentifier("restaurants-import")
                }
            }
        }
        .navigationTitle("Restaurants")
        .undoBanner($undoOffer, undoManager: undoManager)
        .restaurantQuestions(renaming: $renaming, deleting: $deleting, onGone: { restaurantDeleted = true }) { undoOffer = $0 }
        .deletedItemAlert(.restaurant, isPresented: $restaurantDeleted)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .importMenu(let menu):
                RestaurantImportSheet(into: menu, undoManager: undoManager) { offer in
                    self.sheet = nil
                    undoOffer = offer
                }
                .countsAsOpenForm()
            }
        }
        // The Food menu acts on the open restaurant, which its own screen
        // publishes, else on the selected one.
        .focusedSceneValue(\.restaurantActions, navigation.openRestaurant == nil ? menu(selection).map(actions) : nil)
        .task(id: saved.map { Stamp(id: $0.persistentModelID, modifiedAt: $0.modifiedAt) }) { countFoods() }
        .onChange(of: saved.map(\.persistentModelID)) { _, ids in
            if let selection, !ids.contains(selection) { self.selection = nil }
        }
        .navigationDestination(item: $navigation.openRestaurant) { id in
            RestaurantMenuView(id: id) {
                navigation.openRestaurant = nil
                restaurantDeleted = true
            } onClose: { offer in
                navigation.openRestaurant = nil
                // A second report, with none, keeps the first one's Undo.
                if let offer { undoOffer = offer }
            }
        }
        // The questions too, and a sheet as it opens.
        .countsAsOpenForm(while: isPresenting)
        // The empty state's button and the context menu set these; see
        // `observes(_:)`.
        .observes(sheet == nil)
        .observes(renaming?.id)
        .observes(deleting?.id)
    }

    private func row(_ menu: RestaurantMenu) -> some View {
        let count = foodCounts[menu.persistentModelID]?.count
        let imported = menu.importedAt.map {
            String(localized: "Imported \($0.formatted(date: .abbreviated, time: .omitted))")
        }
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(menu.name)
                Text(verbatim: [count.map(RestaurantMenuListing.foodCount), imported].compactMap(\.self).joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.forward")
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("saved-restaurant-\(menu.name)")
    }

    private func countFoods() {
        for menu in saved where foodCounts[menu.persistentModelID]?.modifiedAt != menu.modifiedAt {
            foodCounts[menu.persistentModelID] = (menu.modifiedAt, menu.items.count)
        }
    }

    private func rename(_ menu: RestaurantMenu) {
        renaming = RestaurantRename(menu: menu)
    }

    private func askToDelete(_ menu: RestaurantMenu) {
        deleting = RestaurantDeletion(menu: menu, foodCount: menu.items.count)
    }

    private func actions(for menu: RestaurantMenu) -> RestaurantActions {
        RestaurantActions(
            id: .init(restaurant: menu.persistentModelID, isOpen: false),
            rename: { rename(menu) },
            importNewer: { sheet = .importMenu(into: menu) },
            delete: { askToDelete(menu) })
    }
}

import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// What the restaurant search found, and for which text, so a list can tell
/// a finished search with no matches from one still running.
struct RestaurantResults: Equatable {
    var query: String?
    var foods: [RestaurantMenuSearch.Result] = []

    func isCurrent(for text: String) -> Bool { query == text }

    /// Drops the foods of a menu that has gone, ahead of the next search.
    mutating func removeMenu(_ identifier: String) {
        foods.removeAll { $0.menuIdentifier == identifier }
    }
}

extension View {
    /// Searches the saved restaurant menus for `text` into `results`, off
    /// the main thread. `foods` are the user's, to leave out those already
    /// copied from a menu.
    func restaurantFoodSearch(_ text: String, copiesIn foods: [Food], results: Binding<RestaurantResults>) -> some View {
        modifier(RestaurantFoodSearch(text: text, foods: foods, results: results))
    }
}

private struct RestaurantFoodSearch: ViewModifier {
    let text: String
    let foods: [Food]
    @Binding var results: RestaurantResults

    /// How many rows the section shows at most.
    private static let limit = 25

    /// Changes whenever a saved menu does, without reading any menu's items.
    private struct MenuStamp: Equatable {
        let identifier: String
        let modifiedAt: Date
    }

    private struct SearchInput: Equatable {
        let text: String
        let menus: [MenuStamp]
        let copies: [RestaurantMenuCopy]
    }

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \RestaurantMenu.createdAt) private var menus: [RestaurantMenu]

    /// The menus with their items decoded, and what they were decoded from.
    /// Decoding is slow, so it happens once per change, not per keystroke.
    @State private var decoded: [(name: String, identifier: String, items: [RestaurantMenuItem])] = []
    @State private var decodedStamps: [MenuStamp]?

    private var input: SearchInput {
        SearchInput(
            text: text,
            menus: menus.filter { !$0.isDeleted }.map { MenuStamp(identifier: $0.identifier, modifiedAt: $0.modifiedAt) },
            copies: foods.compactMap { food in
                guard !food.isDeleted, let itemID = food.menuItemID else { return nil }
                return RestaurantMenuCopy(itemID: itemID, basis: food.labelBasis, nutrients: food.nutrients)
            })
    }

    func body(content: Content) -> some View {
        let input = input
        content.task(id: input) { await search(input) }
    }

    private func search(_ input: SearchInput) async {
        if decodedStamps != input.menus {
            let saved = try? RestaurantMenuStore.menus(in: modelContext)
            decoded = (saved ?? []).map { (name: $0.name, identifier: $0.identifier, items: $0.items) }
            // After a failed read, the next change tries again.
            decodedStamps = saved == nil ? nil : input.menus
        }
        let text = input.text
        guard !text.trimmed.isEmpty, !decoded.isEmpty else {
            results = RestaurantResults(query: text)
            return
        }
        // Typing replaces this task; wait for a pause before searching.
        try? await Task.sleep(for: ReferenceSearch.debounce)
        guard !Task.isCancelled else { return }
        let menus = decoded
        let copies = input.copies
        let limit = Self.limit
        let found = await Task.detached(priority: .userInitiated) {
            RestaurantMenuSearch.search(text, in: menus, excluding: copies, limit: limit)
        }.value
        guard !Task.isCancelled else { return }
        results = RestaurantResults(query: text, foods: found)
    }
}

extension RestaurantMenuSearch.Result {
    /// Ends a row's accessibility identifier: "Birch Diner-fries|219 g",
    /// the restaurant and the item's key (`RestaurantMenuItem.makeKey`).
    /// Two restaurants, or two sizes on one menu, can share a food's name.
    var rowIdentifier: String { "\(menuName)-\(item.key)" }
}

/// The Restaurant Foods section shared by Foods and Add Food while
/// searching.
struct RestaurantFoodsSection<Row: View>: View {
    let results: [RestaurantMenuSearch.Result]
    @ViewBuilder let row: (RestaurantMenuSearch.Result) -> Row

    var body: some View {
        if !results.isEmpty {
            Section {
                ForEach(results) { result in
                    row(result)
                }
            } header: {
                Text("Restaurant Foods")
                    .accessibilityIdentifier("restaurant-foods-header")
            }
        }
    }
}

/// A restaurant food in a list: its name, then its restaurant, serving and
/// energy.
struct RestaurantFoodRow: View {
    let result: RestaurantMenuSearch.Result
    let energyUnit: EnergyUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(result.item.name)
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        let energy = result.item.nutrients[.energy].map { energyUnit.format(kilocalories: $0) }
        return result.detail(energy: energy ?? String(localized: "Energy unknown"))
    }
}

/// A food already copied from a menu, as far as search needs to know it.
public struct RestaurantMenuCopy: Equatable, Sendable {
    /// The `RestaurantMenuItem.itemID` it was copied from.
    public var itemID: String
    public var basis: LabelBasis
    public var nutrients: NutrientValues

    public init(itemID: String, basis: LabelBasis, nutrients: NutrientValues) {
        self.itemID = itemID
        self.basis = basis
        self.nutrients = nutrients
    }
}

extension RestaurantMenuSearch {
    /// `search(_:in:limit:)`, leaving out foods with a copy that still
    /// states their values: like a copied reference food, they are found
    /// among the user's own foods. One whose copies all differ (the menu or
    /// the food has changed) stays, so it can be chosen again.
    public static func search(
        _ query: String,
        in menus: [(name: String, identifier: String, items: [RestaurantMenuItem])],
        excluding copies: [RestaurantMenuCopy],
        limit: Int
    ) -> [Result] {
        let copiesByID = Dictionary(grouping: copies, by: \.itemID)
        guard !copiesByID.isEmpty else { return search(query, in: menus, limit: limit) }
        let uncopied = menus.map { menu in
            (
                name: menu.name, identifier: menu.identifier,
                items: menu.items.filter { item in
                    !(copiesByID[item.itemID(menuIdentifier: menu.identifier)] ?? [])
                        .contains { item.matchesLabel(basis: $0.basis, nutrients: $0.nutrients) }
                }
            )
        }
        return search(query, in: uncopied, limit: limit)
    }
}

extension RestaurantMenuSearch.Result: Identifiable {
    public var id: String { item.itemID(menuIdentifier: menuIdentifier) }

    /// A search row's second line: "Birch Diner · 219 g · 540 kcal", with
    /// the serving left out when the menu prints none.
    ///
    /// - Parameter energy: the food's energy, formatted in the user's unit.
    public func detail(energy: String) -> String {
        [menuName, item.servingText ?? "", energy].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

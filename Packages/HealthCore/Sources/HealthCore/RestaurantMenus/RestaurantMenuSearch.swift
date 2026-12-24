/// Searches saved restaurant menus.
public enum RestaurantMenuSearch {
    public struct Result: Hashable, Sendable {
        public var menuIdentifier: String
        public var menuName: String
        public var item: RestaurantMenuItem

        /// A food chosen from its menu rather than found by a search.
        public init(menuIdentifier: String, menuName: String, item: RestaurantMenuItem) {
            self.menuIdentifier = menuIdentifier
            self.menuName = menuName
            self.item = item
        }
    }

    /// Items for which every word of `query` starts a word of the item's or
    /// the restaurant's name, ignoring case and accents, with words as
    /// `SearchText.words` splits them.
    ///
    /// Items whose own name has every word come first, then those that
    /// needed the restaurant's name; each group keeps the order of `menus`
    /// and of their items. A query without a word finds nothing.
    public static func search(
        _ query: String,
        in menus: [(name: String, identifier: String, items: [RestaurantMenuItem])],
        limit: Int
    ) -> [Result] {
        let queryWords = SearchText.words(in: query)
        guard !queryWords.isEmpty, limit > 0 else { return [] }

        var byItemName: [Result] = []
        var byRestaurant: [Result] = []
        for menu in menus {
            let menuWords = SearchText.words(in: menu.name)
            for item in menu.items {
                let itemWords = SearchText.words(in: item.name)
                let missing = queryWords.filter { query in !itemWords.contains { $0.hasPrefix(query) } }
                guard missing.allSatisfy({ query in menuWords.contains { $0.hasPrefix(query) } }) else { continue }
                let result = Result(menuIdentifier: menu.identifier, menuName: menu.name, item: item)
                if missing.isEmpty {
                    byItemName.append(result)
                } else {
                    byRestaurant.append(result)
                }
            }
        }
        return Array((byItemName + byRestaurant).prefix(limit))
    }
}

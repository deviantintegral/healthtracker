/// How an import changes a saved menu's items.
public enum RestaurantMenuMerge {
    /// Add to Menu: an imported item replaces the saved one with its `key`
    /// where that one is, other imported items follow in their order, and
    /// saved items the import lacks are kept. When the import repeats a
    /// key, the last item with it wins.
    public static func adding(_ new: [RestaurantMenuItem], to saved: [RestaurantMenuItem]) -> [RestaurantMenuItem] {
        var merged = saved
        var positions = Dictionary(saved.enumerated().map { ($1.key, $0) }, uniquingKeysWith: { first, _ in first })
        for item in new {
            if let position = positions[item.key] {
                merged[position] = item
            } else {
                positions[item.key] = merged.count
                merged.append(item)
            }
        }
        return merged
    }

    /// Replace Menu: only the imported items remain.
    public static func replacing(_ new: [RestaurantMenuItem]) -> [RestaurantMenuItem] {
        new
    }
}

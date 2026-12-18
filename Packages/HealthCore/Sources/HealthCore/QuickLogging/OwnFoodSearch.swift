import Foundation

/// One of the user's foods, as search ranking sees it.
public struct SearchedFood<FoodID: Hashable & Sendable>: Hashable, Sendable {
    public var id: FoodID
    public var name: String
    public var brand: String?
    public var isFavorite: Bool

    public init(id: FoodID, name: String, brand: String?, isFavorite: Bool) {
        self.id = id
        self.name = name
        self.brand = brand
        self.isFavorite = isFavorite
    }
}

/// The order of the user's own foods in a search: the closest names first,
/// then favourites, then the foods logged most recently.
public enum OwnFoodSearch {
    /// How well a search matches a food's name, best first.
    public enum Match: Int, Comparable, Sendable {
        /// The search is the whole name ("milk" for "Milk"), or the start
        /// of each of its words while typing ("ban" for "Banana").
        case wholeName
        /// The name starts with the search ("milk" for "Milk, 2%").
        case startOfName
        /// Every word of the search starts a word of the name, anywhere
        /// and in any order ("milk" for "Oat Milk").
        case wordsOfName
        /// Anything else `SearchText.matches` finds: the brand, or text
        /// inside a word ("nola" for "Granola").
        case other

        public static func < (lhs: Match, rhs: Match) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// How well `text` matches a food, or `nil` when it doesn't
    /// (`SearchText.matches`).
    public static func match(_ text: String, name: String, brand: String?) -> Match? {
        guard SearchText.matches(text, name: name, brand: brand) else { return nil }
        let queryWords = SearchText.words(in: text)
        let nameWords = SearchText.words(in: name)
        guard !queryWords.isEmpty else { return .other }
        if queryWords.count <= nameWords.count, zip(nameWords, queryWords).allSatisfy({ $0.hasPrefix($1) }) {
            return queryWords.count == nameWords.count ? .wholeName : .startOfName
        }
        if queryWords.allSatisfy({ query in nameWords.contains { $0.hasPrefix(query) } }) {
            return .wordsOfName
        }
        return .other
    }

    /// The foods of `foods` that match `text`, best first: by how well the
    /// name matches (`Match`), then favourites, then the most recently
    /// logged (their place in `recents`; foods not in it come last), then
    /// the order they came in (by name, from `Food.byName`). An empty
    /// search keeps every food in its order.
    ///
    /// - Parameter recents: the foods logged recently, most recent first,
    ///   as `RecentFoods.rank` orders them.
    public static func rank<FoodID>(_ foods: [SearchedFood<FoodID>], matching text: String, recents: [FoodID]) -> [FoodID] {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return foods.map(\.id) }
        let recency = Dictionary(recents.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        var ranked: [(position: Int, match: Match, isFavorite: Bool, recency: Int)] = []
        for (position, food) in foods.enumerated() {
            guard let found = match(text, name: food.name, brand: food.brand) else { continue }
            ranked.append((position, found, food.isFavorite, recency[food.id] ?? Int.max))
        }
        ranked.sort { lhs, rhs in
            if lhs.match != rhs.match { return lhs.match < rhs.match }
            if lhs.isFavorite != rhs.isFavorite { return lhs.isFavorite }
            if lhs.recency != rhs.recency { return lhs.recency < rhs.recency }
            return lhs.position < rhs.position
        }
        return ranked.map { foods[$0.position].id }
    }
}

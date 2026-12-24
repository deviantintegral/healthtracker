/// How a saved restaurant's menu is listed, and what is said about it.
public enum RestaurantMenuListing {
    /// The foods under their headings, as the import preview groups them
    /// (`MenuPreview`), with the foods under no heading first. With a query,
    /// only the foods whose name has a word starting with each of its words.
    public static func sections(of items: [RestaurantMenuItem], matching query: String = "") -> [MenuPreview.Section] {
        let queryWords = SearchText.words(in: query)
        let found = queryWords.isEmpty ? items : items.filter { item in
            let words = SearchText.words(in: item.name)
            return queryWords.allSatisfy { query in words.contains { $0.hasPrefix(query) } }
        }
        let sections = MenuPreview(items: found, flags: [:]).sections
        return sections.filter { $0.title == nil } + sections.filter { $0.title != nil }
    }

    /// "1 food", "142 foods".
    public static func foodCount(_ count: Int) -> String {
        count == 1 ? "1 food" : "\(count.formatted()) foods"
    }

    /// The title of the question before a restaurant is deleted.
    public static func deleteQuestion(name: String, foodCount: Int) -> String {
        foodCount == 0 ? "Delete \(name)?" : "Delete \(name) and its \(self.foodCount(foodCount))?"
    }
}

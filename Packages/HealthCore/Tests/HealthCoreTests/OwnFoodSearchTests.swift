import Foundation
import HealthCore
import Testing

@Suite("Search order of the user's own foods")
struct OwnFoodSearchTests {
    /// A library in `Food.byName`'s order, as the app passes it.
    static let library: [SearchedFood<String>] = [
        food("Almond Milk", brand: "Silk"),
        food("Banana"),
        food("Banana Bread"),
        food("Bread, sourdough"),
        food("Brown Rice"),
        food("Chocolate Milk"),
        food("Egg"),
        food("Egg Salad Sandwich"),
        food("Eggplant Parmesan"),
        food("Fried Rice", favorite: true),
        food("Granola", brand: "Nature's Path"),
        food("Milk"),
        food("Milk, 2%", brand: "Natrel"),
        food("Milk, whole"),
        food("Rice"),
        food("Rice Cakes"),
        food("Scrambled Eggs"),
        food("Whole Wheat Bread", brand: "Dempster's"),
    ].sorted { $0.name < $1.name }

    static func food(_ name: String, brand: String? = nil, favorite: Bool = false) -> SearchedFood<String> {
        SearchedFood(id: name, name: name, brand: brand, isFavorite: favorite)
    }

    func search(_ text: String, recents: [String] = []) -> [String] {
        OwnFoodSearch.rank(Self.library, matching: text, recents: recents)
    }

    @Test("The whole name comes first, then names starting with it, then names containing the word")
    func nameMatch() {
        #expect(search("milk") == ["Milk", "Milk, 2%", "Milk, whole", "Almond Milk", "Chocolate Milk"])
        #expect(search("egg") == ["Egg", "Egg Salad Sandwich", "Eggplant Parmesan", "Scrambled Eggs"])
        #expect(search("bread") == ["Bread, sourdough", "Banana Bread", "Whole Wheat Bread"])
        // Not alphabetical: "Brown Rice" and "Fried Rice" come after.
        #expect(search("rice") == ["Rice", "Rice Cakes", "Fried Rice", "Brown Rice"])
        #expect(search("banana") == ["Banana", "Banana Bread"])
    }

    @Test("A food logged every day comes before one of the same match logged long ago or never")
    func recency() {
        // Most recently logged first, as `RecentFoods.rank` gives them.
        let recents = ["Chocolate Milk", "Milk, whole", "Whole Wheat Bread", "Brown Rice", "Almond Milk"]
        #expect(search("milk", recents: recents) == ["Milk", "Milk, whole", "Milk, 2%", "Chocolate Milk", "Almond Milk"])
        #expect(search("bread", recents: recents) == ["Bread, sourdough", "Whole Wheat Bread", "Banana Bread"])
        // A closer name still wins over a recent one.
        #expect(search("rice", recents: recents).first == "Rice")
    }

    @Test("A favourite comes before recent foods of the same match")
    func favourites() {
        #expect(search("rice", recents: ["Brown Rice"]) == ["Rice", "Rice Cakes", "Fried Rice", "Brown Rice"])
    }

    @Test("Matches while typing, in any word order, by brand and inside words")
    func otherMatches() {
        #expect(search("mi") == ["Milk", "Milk, 2%", "Milk, whole", "Almond Milk", "Chocolate Milk"])
        #expect(search("wheat bread") == ["Whole Wheat Bread"])
        #expect(search("bread banana") == ["Banana Bread"])
        // A brand, or text inside a word, comes after every name match.
        #expect(search("natrel") == ["Milk, 2%"])
        #expect(search("nola") == ["Granola"])
        // All of one kind ("Banana" inside a word, two brands): by name.
        #expect(search("na") == ["Banana", "Banana Bread", "Granola", "Milk, 2%"])
        #expect(search("zucchini").isEmpty)
    }

    @Test("Finds exactly the foods SearchText.matches finds", arguments: ["milk", "MILK ", "egg", "br", "a", "whole", "silk", "é", "2%", "%"])
    func sameFoodsAsTheFilter(text: String) {
        let filtered = Self.library.filter { SearchText.matches(text, name: $0.name, brand: $0.brand) }.map(\.id)
        #expect(Set(search(text)) == Set(filtered))
        #expect(search(text).count == filtered.count)
    }

    @Test("An empty search keeps every food in its order")
    func emptySearch() {
        #expect(search("") == Self.library.map(\.id))
        #expect(search("  ") == Self.library.map(\.id))
    }

    @Test("Names each kind of match")
    func matchKinds() {
        #expect(OwnFoodSearch.match("milk", name: "Milk", brand: nil) == .wholeName)
        #expect(OwnFoodSearch.match("Crème", name: "creme fraiche", brand: nil) == .startOfName)
        #expect(OwnFoodSearch.match("milk", name: "Milkshake", brand: nil) == .startOfName)
        #expect(OwnFoodSearch.match("ban", name: "Banana", brand: nil) == .startOfName)
        #expect(OwnFoodSearch.match("whole milk", name: "Milk, whole", brand: nil) == .wordsOfName)
        #expect(OwnFoodSearch.match("milk", name: "Oat Milk", brand: nil) == .wordsOfName)
        #expect(OwnFoodSearch.match("oatly", name: "Oat Milk", brand: "Oatly") == .other)
        #expect(OwnFoodSearch.match("ilk", name: "Oat Milk", brand: nil) == .other)
        #expect(OwnFoodSearch.match("soy", name: "Oat Milk", brand: "Oatly") == nil)
    }
}

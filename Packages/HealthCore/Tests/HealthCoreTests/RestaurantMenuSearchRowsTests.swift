import Testing

@testable import HealthCore

struct RestaurantMenuSearchRowsTests {
    private let burger = RestaurantMenuItem(
        name: "Cheese Burger", servingText: "219 g", servingGrams: 219, nutrients: [.energy: 540])
    private let fries = RestaurantMenuItem(name: "Cheese Fries", nutrients: [.energy: 300])

    private var menus: [(name: String, identifier: String, items: [RestaurantMenuItem])] {
        [(name: "Birch Diner", identifier: "A", items: [burger, fries])]
    }

    private func copy(of item: RestaurantMenuItem, energy: Double) -> RestaurantMenuCopy {
        RestaurantMenuCopy(
            itemID: item.itemID(menuIdentifier: "A"), basis: item.labelBasis,
            nutrients: NutrientValues([.energy: energy]))
    }

    private func names(excluding copies: [RestaurantMenuCopy], limit: Int = 25) -> [String] {
        RestaurantMenuSearch.search("cheese", in: menus, excluding: copies, limit: limit).map(\.item.name)
    }

    @Test func aFoodWithAMatchingCopyIsLeftOut() {
        #expect(names(excluding: [copy(of: burger, energy: 540)]) == ["Cheese Fries"])
    }

    @Test func aFoodWhoseCopyDiffersStays() {
        #expect(names(excluding: [copy(of: burger, energy: 500)]) == ["Cheese Burger", "Cheese Fries"])
    }

    @Test func oneMatchingCopyAmongSeveralLeavesItOut() {
        let copies = [copy(of: burger, energy: 500), copy(of: burger, energy: 540)]
        #expect(names(excluding: copies) == ["Cheese Fries"])
    }

    @Test func theLimitCountsOnlyFoodsShown() {
        #expect(names(excluding: [copy(of: burger, energy: 540)], limit: 1) == ["Cheese Fries"])
    }

    @Test func aResultIsIdentifiedByItsMenuAndKey() throws {
        let result = try #require(RestaurantMenuSearch.search("burger", in: menus, limit: 1).first)
        #expect(result.id == burger.itemID(menuIdentifier: "A"))
    }

    @Test func theDetailNamesTheRestaurantServingAndEnergy() {
        let results = RestaurantMenuSearch.search("cheese", in: menus, limit: 2)
        #expect(results.map { $0.detail(energy: "540 kcal") } == [
            "Birch Diner · 219 g · 540 kcal", "Birch Diner · 540 kcal",
        ])
    }
}

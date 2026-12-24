import Testing

@testable import HealthCore

@Suite struct RestaurantMenuRulesTests {
    @Test func addingReplacesByKeyInPlaceAndAppendsTheRest() {
        let saved = [item("Fries", energy: 300), item("Cola", energy: 150), item("Salad", energy: 90)]
        let imported = [item("Wrap", energy: 400), item("  cola ", energy: 160), item("Soup", energy: 120), item("WRAP", energy: 410)]

        let merged = RestaurantMenuMerge.adding(imported, to: saved)

        #expect(merged.map(\.name) == ["Fries", "  cola ", "Salad", "WRAP", "Soup"])
        #expect(merged.map { $0.nutrients[.energy] } == [300, 160, 90, 410, 120])
        #expect(RestaurantMenuMerge.replacing(imported) == imported)
    }

    @Test func searchMatchesWordPrefixesAndRanksItemNamesFirst() {
        let menus = [
            (name: "Juniper Lane Grill", identifier: "a", items: [item("Classic Burger"), item("Fries"), item("Juniper Jalapeño Burger")]),
            (name: "Café Nord", identifier: "b", items: [item("Veggie Burger"), item("Juniper Soda")]),
        ]
        func found(_ query: String, limit: Int = 10) -> [String] {
            RestaurantMenuSearch.search(query, in: menus, limit: limit).map { "\($0.menuIdentifier):\($0.item.name)" }
        }

        #expect(found("juniper burger") == ["a:Juniper Jalapeño Burger", "a:Classic Burger"])
        #expect(found("JALAPENO jun") == ["a:Juniper Jalapeño Burger"])
        #expect(found("cafe burg") == ["b:Veggie Burger"])
        // Item-name matches first, then those needing the restaurant, each in menu order.
        #expect(found("juniper") == ["a:Juniper Jalapeño Burger", "b:Juniper Soda", "a:Classic Burger", "a:Fries"])
        #expect(found("juniper", limit: 2) == ["a:Juniper Jalapeño Burger", "b:Juniper Soda"])
        // Prefixes of words only.
        #expect(found("urger") == [])
        #expect(found("") == [])
        #expect(found("  ") == [])
        #expect(found("&") == [])
        #expect(found("burger", limit: 0) == [])
        #expect(RestaurantMenuSearch.search("veggie", in: menus, limit: 1).first?.menuName == "Café Nord")
    }

    @Test func itemIDSplitsAtTheFirstSlash() {
        let fish = item("Fish w/ Chips")
        let id = fish.itemID(menuIdentifier: "menu-1")

        #expect(id == "menu-1/fish w/ chips|")
        #expect(RestaurantMenuItem.splitItemID(id)?.menuIdentifier == "menu-1")
        #expect(RestaurantMenuItem.splitItemID(id)?.key == fish.key)
        for malformed in ["", "menu-1", "/key", "menu-1/"] {
            #expect(RestaurantMenuItem.splitItemID(malformed) == nil)
        }
    }

    @Test func labelIsOnePrintedServing() {
        let printed = RestaurantMenuItem(name: "Shake", servingText: "350 mL", servingGrams: 360, servingMilliliters: 350)
        #expect(printed.labelBasis == .serving(ServingSize(name: "350 mL", grams: 360, milliliters: 350, kind: .serving)))
        #expect(item("Fries").labelBasis == .serving(ServingSize(name: "1 serving", kind: .serving)))
    }

    @Test func matchesLabelComparesTheServingAndTheItemsNutrients() {
        let burger = RestaurantMenuItem(name: "Burger", servingText: "219 g", servingGrams: 219, nutrients: [.energy: 540, .protein: 25])
        func matches(grams: Double? = 219, milliliters: Double? = nil, _ nutrients: [Nutrient: Double]) -> Bool {
            burger.matchesLabel(
                basis: .serving(ServingSize(name: "my burger", grams: grams, milliliters: milliliters)),
                nutrients: NutrientValues(nutrients))
        }

        #expect(matches([.energy: 540.005, .protein: 25, .sodium: 900]))
        #expect(matches(grams: 219.005, [.energy: 540, .protein: 25]))
        #expect(!matches([.energy: 540.02, .protein: 25]))
        #expect(!matches([.energy: 540]))
        #expect(!matches(grams: 220, [.energy: 540, .protein: 25]))
        #expect(!matches(grams: nil, [.energy: 540, .protein: 25]))
        #expect(!matches(milliliters: 200, [.energy: 540, .protein: 25]))
        #expect(!burger.matchesLabel(basis: .per100Grams, nutrients: NutrientValues(burger.nutrients)))
    }

    private func item(_ name: String, energy: Double? = nil) -> RestaurantMenuItem {
        RestaurantMenuItem(name: name, nutrients: energy.map { [.energy: $0] } ?? [:])
    }
}

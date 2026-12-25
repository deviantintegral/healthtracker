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

    /// A newer page with only one of two sections, or with its sections in
    /// another order.
    @Test func addingNeverReplacesAFoodOfAnotherSection() throws {
        func menu(_ foods: [(name: String, section: String?, energy: String)]) throws -> [RestaurantMenuItem] {
            var runs = ["Calories", "Fat (g)", "Protein (g)"].enumerated().map {
                PositionedText(text: $1, x: 100 + 80 * Double($0), y: 0, width: 50, height: 8)
            }
            var y = 20.0
            var section: String?
            for food in foods {
                if food.section != section, let title = food.section {
                    runs.append(PositionedText(text: title, x: 0, y: y, width: 40, height: 11))
                    y += 20
                }
                section = food.section
                let cells = [(food.name, 0.0), (food.energy, 110), ("8", 190), ("3", 270)]
                runs += cells.map { PositionedText(text: $0.0, x: $0.1, y: y, width: 4 * Double($0.0.count), height: 8) }
                y += 20
            }
            return try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs)).items
        }
        func energies(_ items: [RestaurantMenuItem]) -> [String] {
            items.map { "\($0.section ?? "-") \($0.nutrients[.energy] ?? 0)" }
        }
        let saved = try menu([("Fries", "Kids", "200"), ("Fries", "Sides", "400")])

        let onePage = try menu([("Fries", "Sides", "410")])
        #expect(onePage.map(\.key) == ["fries|"])
        #expect(energies(RestaurantMenuMerge.adding(onePage, to: saved)) == ["Kids 200.0", "Sides 400.0", "Sides 410.0"])

        let reordered = try menu([("Fries", "SIDES", "410"), ("Fries", "Kids", "210")])
        #expect(energies(RestaurantMenuMerge.adding(reordered, to: saved)) == ["Kids 210.0", "SIDES 410.0"])

        // One of them under no heading.
        let mixed = try menu([("Fries", nil, "300"), ("Fries", "Sides", "400")])
        #expect(energies(RestaurantMenuMerge.adding(onePage, to: mixed)) == ["- 300.0", "Sides 400.0", "Sides 410.0"])

        // A food printed once is still updated by a page about it.
        let single = try menu([("Fries", "Sides", "400"), ("Soup", "Sides", "90")])
        #expect(energies(RestaurantMenuMerge.adding(onePage, to: single)) == ["Sides 410.0", "Sides 90.0"])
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

    @Test func itemIDIsTheMenuAndTheKey() {
        #expect(item("Fish w/ Chips").itemID(menuIdentifier: "menu-1") == "menu-1/fish w/ chips|")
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

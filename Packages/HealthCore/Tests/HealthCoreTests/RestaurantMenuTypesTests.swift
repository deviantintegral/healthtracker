import Foundation
import HealthCore
import Testing

struct RestaurantMenuTypesTests {
    @Test func itemKeyAndNutrientCoding() throws {
        #expect(
            RestaurantMenuItem.makeKey(name: "  Crème   Brûlée\n Cheesecake ", servingText: "130  G")
                == "crème brûlée cheesecake|130 g")
        #expect(RestaurantMenuItem.makeKey(name: "Plum Dip", servingText: nil) == "plum dip|")

        let json = #"{"key":"a|","name":"A","nutrients":{"energy":540,"sodium":950,"caffeine":12}}"#
        let item = try JSONDecoder().decode(RestaurantMenuItem.self, from: Data(json.utf8))
        #expect(item.nutrients == [.energy: 540, .sodium: 950])
        let encoded = try #require(
            try JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as? [String: Any])
        #expect(encoded["nutrients"] as? [String: Double] == ["energy": 540, "sodium": 950])
    }

    /// The fixtures of the made-up "Juniper Lane Grill"
    /// (`Fixtures/RestaurantMenus/make-fixtures.py`).
    @Test(arguments: [
        ("standard-en", MenuDocument.Kind.pdf, 60, 6, 3),
        ("reordered-fr", .pdf, 20, 3, 1),
        ("no-serving-allergens", .pdf, 20, 3, 1),
        ("rotated-headers", .pdf, 15, 2, 2),
        ("item-single", .webPage, 1, 1, 1),
        ("item-lists", .webPage, 3, 3, 1),
        ("no-nutrition", .webPage, 0, 0, 1),
    ])
    func fixturesDecode(name: String, kind: MenuDocument.Kind, items: Int, sections: Int, pages: Int) throws {
        let document: MenuDocument = try decode("positioned", name)
        let expected: [RestaurantMenuItem] = try decode("expected", name)

        #expect(document.kind == kind)
        #expect(Set(document.runs.map(\.page)) == Set(0..<pages))
        #expect(expected.count == items)
        #expect(Set(expected.compactMap(\.section)).count == sections)
        #expect(Set(expected.map(\.key)).count == items)
        for item in expected {
            #expect(item.key == RestaurantMenuItem.makeKey(name: item.name, servingText: item.servingText))
            // Every printed name is in the positioned text, or starts there
            // when it wraps.
            #expect(document.runs.contains { item.name.hasPrefix($0.text) }, "\(item.name)")
            let energy = try #require(item.nutrients[.energy])
            let macros = 4 * (item.nutrients[.totalCarbohydrate] ?? 0) + 4 * (item.nutrients[.protein] ?? 0)
                + 9 * (item.nutrients[.totalFat] ?? 0)
            #expect(abs(macros - energy) <= 0.2 * energy, "\(item.name)")
        }
    }

    private func decode<Value: Decodable>(_ folder: String, _ name: String) throws -> Value {
        let url = try #require(Bundle.module.url(
            forResource: name, withExtension: "json", subdirectory: "Fixtures/RestaurantMenus/\(folder)"))
        return try JSONDecoder().decode(Value.self, from: Data(contentsOf: url))
    }
}

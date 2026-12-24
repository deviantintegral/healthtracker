import Foundation
import HealthCore
import Testing

struct RestaurantMenuListingTests {
    private func item(_ name: String, _ section: String?) -> RestaurantMenuItem {
        RestaurantMenuItem(name: name, section: section, nutrients: [.energy: 100])
    }

    private var menu: [RestaurantMenuItem] {
        [item("Onion Soup", "Starters"), item("Steak", "Mains"), item("Water", nil), item("Crème Brûlée", "Desserts")]
    }

    @Test func foodsWithNoHeadingComeFirstThenHeadingsInMenuOrder() {
        let sections = RestaurantMenuListing.sections(of: menu)
        #expect(sections.map(\.title) == [nil, "Starters", "Mains", "Desserts"])
        #expect(sections.map { $0.items.map(\.name) } == [["Water"], ["Onion Soup"], ["Steak"], ["Crème Brûlée"]])
    }

    @Test func searchKeepsTheFoodsWhoseNameHasEveryWord() {
        let found = RestaurantMenuListing.sections(of: menu, matching: " brul cre ")
        #expect(found.map(\.title) == ["Desserts"])
        #expect(found.flatMap(\.items).map(\.name) == ["Crème Brûlée"])
        #expect(RestaurantMenuListing.sections(of: menu, matching: "oup").isEmpty)
        #expect(RestaurantMenuListing.sections(of: menu, matching: "  ").count == 4)
    }

    @Test func foodCountsAreSingularAndPlural() {
        #expect(RestaurantMenuListing.foodCount(1) == "1 food")
        #expect(RestaurantMenuListing.foodCount(14) == "14 foods")
    }

    @Test func theDeleteQuestionNamesWhatIsLost() {
        #expect(RestaurantMenuListing.deleteQuestion(name: "Juniper Lane Grill", foodCount: 142)
            == "Delete Juniper Lane Grill and its 142 foods?")
        #expect(RestaurantMenuListing.deleteQuestion(name: "Birch", foodCount: 1) == "Delete Birch and its 1 food?")
        #expect(RestaurantMenuListing.deleteQuestion(name: "Birch", foodCount: 0) == "Delete Birch?")
    }
}

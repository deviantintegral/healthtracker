import Foundation
import HealthCore
import Testing

struct MenuPreviewTests {
    private func item(_ name: String, _ section: String?) -> RestaurantMenuItem {
        RestaurantMenuItem(name: name, section: section, nutrients: [.energy: 100])
    }

    private let noWeight = MenuItemFlag.label(LabelFlag(field: .servingWeight, reason: .missingServingWeight))

    @Test func flaggedFoodsAreListedInMenuOrder() {
        let items = [item("Soup", nil), item("Salad", nil), item("Cake", nil)]
        let preview = MenuPreview(items: items, flags: [items[2].key: [.fewValues], items[0].key: [.missingEnergy]])
        #expect(preview.toCheck.map(\.item.name) == ["Soup", "Cake"])
        #expect(preview.toCheck.map(\.flags) == [[.missingEnergy], [.fewValues]])
        #expect(preview.foodCount == 3)
    }

    /// Most menus print no weights, so that alone isn't worth a check.
    @Test func missingServingWeightIsCountedOnceForTheMenu() {
        let items = [item("Soup", nil), item("Salad", nil)]
        let preview = MenuPreview(items: items, flags: [items[0].key: [noWeight], items[1].key: [.fewValues, noWeight]])
        #expect(preview.toCheck.map(\.item.name) == ["Salad"])
        #expect(preview.toCheck.first?.flags == [.fewValues])
        #expect(preview.foodsWithoutServingWeight == 2)
    }

    @Test func foodsAreGroupedUnderHeadingsInOrderOfFirstAppearance() {
        let items = [item("Water", nil), item("Soup", "Starters"), item("Steak", "Mains"), item("Salad", "Starters")]
        let preview = MenuPreview(items: items, flags: [:])
        #expect(preview.sections.map(\.title) == [nil, "Starters", "Mains"])
        #expect(preview.sections.map { $0.items.map(\.name) } == [["Water"], ["Soup", "Salad"], ["Steak"]])
    }

    @Test func savingNeedsANameAndFoods() {
        #expect(MenuSaveBlocker(name: " \n", foodCount: 3) == .noName)
        #expect(MenuSaveBlocker(name: "Juniper", foodCount: 0) == .noFoods)
        #expect(MenuSaveBlocker(name: "", foodCount: 0) == .noFoods)
        #expect(MenuSaveBlocker(name: "Juniper", foodCount: 3) == nil)
    }

    /// Away from the food form, a reason about one value has to name it.
    @Test func reasonsNameTheNutrientWhenTheCheckDoesNot() {
        let above = MenuItemFlag.label(LabelFlag(field: .nutrient(.totalSugars), reason: .exceedsParent(.totalCarbohydrate)))
        #expect(MenuPreview.reason(for: above, energyUnit: .kilocalories) == "Sugars: More than Carbohydrate, which includes it.")
        let high = MenuItemFlag.label(LabelFlag(field: .nutrient(.totalFat), reason: .implausible))
        #expect(MenuPreview.reason(for: high, energyUnit: .kilocalories) == "Fat: Too high for a food: check the amount and unit.")
        #expect(MenuPreview.reason(for: .missingEnergy, energyUnit: .kilocalories) == "No energy value was found.")
    }
}

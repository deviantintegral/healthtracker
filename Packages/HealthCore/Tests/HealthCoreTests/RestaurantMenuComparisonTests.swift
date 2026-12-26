import Testing

@testable import HealthCore

@Suite struct RestaurantMenuComparisonTests {
    private let steak = RestaurantMenuItem(
        name: "Sirloin", servingText: "219 g", servingGrams: 219,
        nutrients: [.energy: 360, .totalFat: 17, .protein: 40])
    private let serving = LabelBasis.serving(ServingSize(name: "1 steak", grams: 219, kind: .serving))

    private func compare(_ basis: LabelBasis, _ nutrients: [Nutrient: Double]) -> RestaurantMenuComparison {
        RestaurantMenuComparison(item: steak, basis: basis, nutrients: NutrientValues(nutrients))
    }

    @Test func aCopyThatMatchesHasNoDifferences() {
        let nutrients: [Nutrient: Double] = [.energy: 360.004, .totalFat: 17, .protein: 40]
        #expect(steak.matchesLabel(basis: serving, nutrients: NutrientValues(nutrients)))
        let comparison = compare(serving, nutrients)
        #expect(!comparison.servingDiffers)
        #expect(comparison.nutrients.isEmpty)
    }

    @Test func onlyTheValuesThatDifferAreListedInLabelOrder() {
        // Iron is only in My Foods, where an update would drop it.
        let comparison = compare(serving, [.energy: 390, .totalFat: 17, .iron: 3])
        #expect(!comparison.servingDiffers)
        #expect(comparison.nutrients == [
            .init(nutrient: .energy, food: 390, menu: 360),
            .init(nutrient: .protein, food: nil, menu: 40),
            .init(nutrient: .iron, food: 3, menu: nil),
        ])
    }

    @Test func aDifferentServingIsADifferenceOfItsOwn() {
        let same: [Nutrient: Double] = [.energy: 360, .totalFat: 17, .protein: 40]
        let heavier = compare(.serving(ServingSize(name: "219 g", grams: 250, kind: .serving)), same)
        #expect(heavier.servingDiffers)
        #expect(heavier.nutrients.isEmpty)
        // Equal numbers per 100 g aren't equal values, so all are listed.
        let per100 = compare(.per100Grams, same)
        #expect(per100.servingDiffers)
        #expect(per100.nutrients.map(\.nutrient) == [.energy, .totalFat, .protein])
    }

    @Test func aSavedItemsOwnValuesAreCheckedAgain() {
        #expect(steak.valueFlags.isEmpty)
        let odd = RestaurantMenuItem(name: "Odd", nutrients: [.totalCarbohydrate: 10, .totalSugars: 30])
        #expect(odd.valueFlags.contains(.missingEnergy))
        #expect(odd.valueFlags.contains(.label(LabelFlag(field: .nutrient(.totalSugars), reason: .exceedsParent(.totalCarbohydrate)))))
        // Only an import knows how the menu's row was printed.
        #expect(!odd.valueFlags.contains(.fewValues))
    }
}

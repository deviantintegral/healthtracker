import Foundation
import Testing
@testable import HealthCore

struct QuickCaloriesTests {
    @Test func validationBounds() {
        #expect(QuickCalories(energyKilocalories: 300).isValid)
        #expect(QuickCalories(energyKilocalories: 9_999, servings: 100).isValid)
        #expect(QuickCalories(energyKilocalories: 0.5, servings: 0.5, proteinGrams: 0, carbohydrateGrams: 0, fatGrams: 0).isValid)
        for bad in [
            QuickCalories(energyKilocalories: 0),
            QuickCalories(energyKilocalories: -1),
            QuickCalories(energyKilocalories: 10_000),
            QuickCalories(energyKilocalories: .nan),
            QuickCalories(energyKilocalories: .infinity),
            QuickCalories(energyKilocalories: 100, servings: 0),
            QuickCalories(energyKilocalories: 100, servings: 100.5),
            QuickCalories(energyKilocalories: 100, servings: .nan),
            QuickCalories(energyKilocalories: 100, proteinGrams: -1),
            QuickCalories(energyKilocalories: 100, carbohydrateGrams: .infinity),
            QuickCalories(energyKilocalories: 100, fatGrams: .nan),
        ] {
            #expect(!bad.isValid)
        }
    }

    @Test func displayNameIsTrimmedWithADefault() {
        #expect(QuickCalories(name: "  Pizza ", energyKilocalories: 1).displayName == "Pizza")
        #expect(QuickCalories(name: "  \n", energyKilocalories: 1).displayName == "Quick Calories")
        #expect(QuickCalories(name: nil, energyKilocalories: 1).displayName == "Quick Calories")
    }

    @Test func buildsTheSnapshotAndTheTotal() {
        let value = QuickCalories(name: "Pizza", energyKilocalories: 260, servings: 2, servingName: "slice", proteinGrams: 12, carbohydrateGrams: 30, fatGrams: 9)
        #expect(value.labelBasis == .serving(ServingSize(name: "slice")))
        #expect(value.servingSizes.isEmpty)
        #expect(value.amount == .servings(2, servingName: "slice"))
        #expect(value.totalKilocalories == 520)
        #expect(value.labelNutrients.amounts == [.energy: 260, .protein: 12, .totalCarbohydrate: 30, .totalFat: 9])

        // The snapshot scales like any per-serving label.
        let factor = try? ServingScaler.factor(for: value.amount, basis: value.labelBasis, servings: value.servingSizes)
        #expect(factor == 2)

        let bare = QuickCalories(energyKilocalories: 300)
        #expect(bare.labelNutrients.amounts == [.energy: 300])
        #expect(bare.amount == .servings(1, servingName: "serving"))
        #expect(QuickCalories(energyKilocalories: 300, servingName: "  ").labelBasis == .serving(ServingSize(name: "serving")))
    }

    @Test func readsBackFromAStoredSnapshot() {
        let original = QuickCalories(name: "Pizza", energyKilocalories: 260, servings: 1.5, servingName: "slice", proteinGrams: 12, fatGrams: 9)
        let read = QuickCalories(name: "Pizza", basis: original.labelBasis, amount: original.amount, labelNutrients: original.labelNutrients)
        #expect(read == original)

        // The default name reads back as no name, so the form shows its placeholder.
        let unnamed = QuickCalories(energyKilocalories: 300)
        #expect(QuickCalories(name: unnamed.displayName, basis: unnamed.labelBasis, amount: unnamed.amount, labelNutrients: unnamed.labelNutrients) == unnamed)

        let energy = NutrientValues([.energy: 100])
        let slice = LabelBasis.serving(ServingSize(name: "slice"))
        #expect(QuickCalories(name: "x", basis: .per100Grams, amount: .grams(100), labelNutrients: energy) == nil)
        #expect(QuickCalories(name: "x", basis: .serving(ServingSize(name: "slice", grams: 30)), amount: .servings(1, servingName: "slice"), labelNutrients: energy) == nil)
        #expect(QuickCalories(name: "x", basis: slice, amount: .grams(30), labelNutrients: energy) == nil)
        #expect(QuickCalories(name: "x", basis: slice, amount: .servings(1, servingName: "cup"), labelNutrients: energy) == nil)
        #expect(QuickCalories(name: "x", basis: slice, amount: .servings(1, servingName: "slice"), labelNutrients: NutrientValues()) == nil)
    }

    @Test func theServingNameFollowsTheCount() {
        #expect(QuickCalories(energyKilocalories: 260, servings: 2, servingName: "slice").servingNameForCount == "slices")
        #expect(QuickCalories(energyKilocalories: 260, servings: 1, servingName: "slice").servingNameForCount == "slice")
        #expect(QuickCalories(energyKilocalories: 260, servings: 1.5).servingNameForCount == "servings")
        #expect(QuickCalories(energyKilocalories: 260, servings: 2, servingName: " ").servingNameForCount == "servings")
    }
}

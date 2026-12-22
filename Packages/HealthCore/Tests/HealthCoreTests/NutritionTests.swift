import Foundation
import Testing
import HealthCore

struct ServingScalerTests {
    private let cup = ServingSize(name: "1 cup", grams: 40, milliliters: 250)
    private let bar = ServingSize(name: "1 bar")  // no weight on the label
    private let biscuit = ServingSize(name: "1 biscuit", grams: 15)

    @Test func perServingBasis() throws {
        let basis = LabelBasis.serving(cup)
        #expect(try ServingScaler.factor(for: .servings(1.5, servingName: "1 cup"), basis: basis, servings: []) == 1.5)
        #expect(try ServingScaler.factor(for: .grams(60), basis: basis, servings: []) == 1.5)
        #expect(try ServingScaler.factor(for: .milliliters(125), basis: basis, servings: []) == 0.5)
        // Another named serving converts through grams.
        let half = ServingSize(name: "half cup", grams: 20)
        #expect(try ServingScaler.factor(for: .servings(3, servingName: "half cup"), basis: basis, servings: [half]) == 1.5)
    }

    @Test func perServingWithoutWeightOnlyAcceptsServings() throws {
        let basis = LabelBasis.serving(bar)
        #expect(try ServingScaler.factor(for: .servings(2, servingName: "1 bar"), basis: basis, servings: []) == 2)
        #expect(throws: ScalingError.notConvertible) {
            try ServingScaler.factor(for: .grams(30), basis: basis, servings: [])
        }
        #expect(throws: ScalingError.notConvertible) {
            try ServingScaler.factor(for: .servings(1, servingName: "1 biscuit"), basis: basis, servings: [biscuit])
        }
        #expect(!ServingScaler.canScale(.milliliters(10), basis: basis, servings: []))
    }

    @Test func per100GramsBasis() throws {
        let basis = LabelBasis.per100Grams
        #expect(try ServingScaler.factor(for: .grams(250), basis: basis, servings: []) == 2.5)
        #expect(try ServingScaler.factor(for: .servings(2, servingName: "1 biscuit"), basis: basis, servings: [biscuit]) == 0.3)
        #expect(throws: ScalingError.notConvertible) {
            try ServingScaler.factor(for: .milliliters(100), basis: basis, servings: [])
        }
        #expect(throws: ScalingError.notConvertible) {
            try ServingScaler.factor(for: .servings(1, servingName: "1 bar"), basis: basis, servings: [bar])
        }
        #expect(throws: ScalingError.unknownServing("slice")) {
            try ServingScaler.factor(for: .servings(1, servingName: "slice"), basis: basis, servings: [])
        }
    }

    @Test func per100MillilitersBasis() throws {
        let basis = LabelBasis.per100Milliliters
        #expect(try ServingScaler.factor(for: .milliliters(330), basis: basis, servings: []) == 3.3)
        #expect(try ServingScaler.factor(for: .servings(1, servingName: "1 cup"), basis: basis, servings: [cup]) == 2.5)
        #expect(throws: ScalingError.notConvertible) {
            try ServingScaler.factor(for: .grams(100), basis: basis, servings: [])
        }
    }
}

struct NutrientValuesTests {
    @Test func additionKeepsKnownValuesAndScalingMultipliesAll() {
        let oats = NutrientValues([.energy: 150, .protein: 5])
        let milk = NutrientValues([.energy: 100, .calcium: 300])
        let sum = oats + milk
        #expect(sum[.energy] == 250)
        #expect(sum[.protein] == 5)
        #expect(sum[.calcium] == 300)
        #expect(sum[.iron] == nil)
        #expect(oats.scaled(by: 2) == NutrientValues([.energy: 300, .protein: 10]))
    }

    @Test func codableUsesStableKeysAndDropsUnknownOnes() throws {
        let values = NutrientValues([.energy: 150, .dietaryFiber: 4])
        let json = try JSONEncoder().encode(values)
        let object = try JSONSerialization.jsonObject(with: json) as? [String: Double]
        #expect(object == ["energy": 150, "dietaryFiber": 4])

        let future = Data(#"{"energy": 90, "omega3": 1.2}"#.utf8)
        #expect(try JSONDecoder().decode(NutrientValues.self, from: future) == NutrientValues([.energy: 90]))
    }

    @Test func energyUnitsConvert() {
        #expect(abs(EnergyUnit.kilojoules.value(fromKilocalories: 100) - 418.4) < 1e-9)
        #expect(abs(EnergyUnit.kilojoules.kilocalories(from: 418.4) - 100) < 1e-9)
        #expect(EnergyUnit.kilocalories.kilocalories(from: 100) == 100)
    }

    @Test(arguments: [
        (EnergyUnit.kilocalories, 1730.0, "1,730 calories"),
        (.kilocalories, 1.2, "1 calorie"),
        (.kilocalories, 0, "0 calories"),
        (.kilocalories, -0.2, "0 calories"),
        // Halves round to even, as the app's figures do.
        (.kilocalories, 2.5, "2 calories"),
        (.kilojoules, 1730, "7,238 kJ"),
    ])
    func energyInASentence(unit: EnergyUnit, kilocalories: Double, expected: String) {
        #expect(unit.formatInSentence(kilocalories: kilocalories, locale: Locale(identifier: "en_CA")) == expected)
    }

    @Test func everyNutrientHasAUniqueStableKey() {
        let keys = Nutrient.allCases.map(\.rawValue)
        #expect(Set(keys).count == keys.count)
        #expect(Nutrient.energy.unit == .kilocalories)
        #expect(Nutrient.addedSugars.healthKitIdentifier == nil)
    }
}

import HealthCore
import Testing

@Suite("Food form nutrients")
struct FoodFormNutrientsTests {
    @Test("The form always shows what a Nutrition Facts panel prints")
    func alwaysShown() {
        #expect(FoodFormNutrients.alwaysShown == [
            .energy, .totalFat, .saturatedFat, .transFat, .cholesterol, .sodium, .potassium,
            .totalCarbohydrate, .dietaryFiber, .totalSugars, .protein, .calcium, .iron,
        ])
    }

    @Test("More Nutrients holds every other nutrient, in label order")
    func moreNutrients() {
        let rest = Nutrient.allCases.filter { !FoodFormNutrients.alwaysShown.contains($0) }
        #expect(FoodFormNutrients.more == rest)
        #expect(FoodFormNutrients.more.contains(.vitaminC))
    }

    @Test("More Nutrients opens only for a value or a flag that it holds", arguments: [
        (NutrientValues(), [], false),
        (NutrientValues([.energy: 130, .iron: 0.4]), [LabelField.nutrient(.energy), .brand, .nutrients], false),
        (NutrientValues([.energy: 130, .vitaminC: 0]), [], true),
        (NutrientValues([.energy: 130]), [LabelField.nutrient(.addedSugars)], true),
    ] as [(NutrientValues, [LabelField], Bool)])
    func opensMore(values: NutrientValues, flagged: [LabelField], opens: Bool) {
        let flags = flagged.map { LabelFlag(field: $0, reason: .modelUncertain) }
        #expect(FoodFormNutrients.opensMore(values: values, flags: flags) == opens)
    }

    @Test("Values to check follow the form: More Nutrients comes last")
    func flaggedFieldsFollowTheForm() {
        let fields: [LabelField] = [.nutrient(.polyunsaturatedFat), .nutrient(.iron), .nutrients, .nutrient(.energy), .name]
        let flags = fields.map { LabelFlag(field: $0, reason: .modelUncertain) }
        #expect(flags.flaggedFields == [.name, .nutrients, .nutrient(.energy), .nutrient(.iron), .nutrient(.polyunsaturatedFat)])
    }
}

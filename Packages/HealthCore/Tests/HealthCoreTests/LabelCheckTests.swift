import Foundation
import HealthCore
import Testing

struct LabelCheckTests {
    private func row(_ name: String, _ amount: String, _ unit: String = "g") -> ScannedLabel.NutrientRow {
        ScannedLabel.NutrientRow(name: name, amount: amount, unit: unit)
    }

    private func reasons(_ draft: LabelDraft, _ field: LabelField) -> [LabelFlag.Reason] {
        draft.flags(for: field).map(\.reason)
    }

    /// WowButter's panel: consistent, so nothing is flagged.
    @Test func consistentLabelHasNoFlags() {
        let draft = LabelDraftBuilder.build(from: ScannedLabel(
            name: "Creamy Toasted Soy Spread",
            basis: "Per 1 tbsp (16 g)",
            nutrients: [
                row("Calories", "100", ""), row("Fat", "8"), row("Saturated", "1.5"), row("Trans", "0"),
                row("Carbohydrate", "4"), row("Fibre", "1"), row("Sugars", "2"), row("Protein", "4"), row("Sodium", "50", "mg"),
            ]
        ))
        #expect(draft.flags.isEmpty, "\(draft.flags)")
        #expect(draft.label.nutrients[.energy] == 100)
    }

    @Test func energyThatDisagreesWithMacronutrientsIsFlagged() {
        // 4×30 + 4×10 + 9×10 = 250 kcal, but the reading says 120.
        let draft = LabelDraftBuilder.build(from: ScannedLabel(
            name: "Bar",
            basis: "per 100 g",
            nutrients: [row("Energy", "120", "kcal"), row("Carbohydrate", "30"), row("Protein", "10"), row("Fat", "10")]
        ))
        #expect(reasons(draft, .nutrient(.energy)) == [.energyMismatch(stated: 120, computed: 250)])
        let flag = draft.flags(for: .nutrient(.energy)).first!
        let canada = Locale(identifier: "en_CA")
        #expect(flag.message(energyUnit: .kilocalories, locale: canada)
            == "120 kcal doesn't match the 250 kcal its carbohydrate, protein and fat suggest.")
        // In kJ, as the review form shows it when the energy unit is kJ.
        #expect(flag.message(energyUnit: .kilojoules, locale: canada)
            == "502 kJ doesn't match the 1,046 kJ its carbohydrate, protein and fat suggest.")
    }

    @Test func energyWithinToleranceOrWithMissingMacronutrientsIsNotFlagged() {
        let close = LabelDraftBuilder.build(from: ScannedLabel(
            name: "Soup", basis: "per 100 ml",
            nutrients: [row("Calories", "50", ""), row("Carbohydrate", "6"), row("Protein", "2"), row("Fat", "2.5")]
        ))
        #expect(close.flags.isEmpty, "\(close.flags)")
        let partial = LabelDraftBuilder.build(from: ScannedLabel(
            name: "Soup", basis: "per 100 ml", nutrients: [row("Calories", "500", ""), row("Fat", "2.5")]
        ))
        #expect(partial.flags.isEmpty, "\(partial.flags)")
    }

    @Test func subNutrientsAboveTheirParentAreFlagged() {
        let draft = LabelDraftBuilder.build(from: ScannedLabel(
            name: "Candy",
            basis: "per 100 g",
            nutrients: [
                row("Carbohydrate", "20"), row("Sugars", "25"), row("Added sugars", "30"), row("Fibre", "21"),
                row("Fat", "2"), row("Saturated", "1.5"), row("Trans", "1.5"),
            ]
        ))
        #expect(reasons(draft, .nutrient(.totalSugars)) == [.exceedsParent(.totalCarbohydrate)])
        #expect(reasons(draft, .nutrient(.addedSugars)) == [.exceedsParent(.totalSugars)])
        #expect(reasons(draft, .nutrient(.dietaryFiber)) == [.exceedsParent(.totalCarbohydrate)])
        #expect(reasons(draft, .nutrient(.saturatedFat)) == [.exceedsParent(.totalFat)])
    }

    @Test func implausibleAmountsPer100GramsAreFlagged() {
        // A 10 g serving with 15 g fat is 150 g per 100 g.
        let draft = LabelDraftBuilder.build(from: ScannedLabel(
            name: "Oil drop",
            basis: "Per 1 tsp (10 g)",
            nutrients: [row("Fat", "15"), row("Calories", "135", "")]
        ))
        #expect(reasons(draft, .nutrient(.totalFat)) == [.implausible])
        #expect(reasons(draft, .nutrient(.energy)) == [.implausible])
        // Without a weight there's no per-100 g figure to check.
        let noWeight = LabelDraftBuilder.build(from: ScannedLabel(name: "Oil drop", basis: "Per 1 tsp", nutrients: [row("Fat", "15")]))
        #expect(noWeight.flags(for: .nutrient(.totalFat)).isEmpty)
    }

    @Test func missingServingWeightNameAndBasisAreFlagged() {
        let draft = LabelDraftBuilder.build(from: ScannedLabel(basis: "Per 1 bar", nutrients: [row("Protein", "5")]))
        #expect(reasons(draft, .servingWeight) == [.missingServingWeight])
        #expect(reasons(draft, .name) == [.missing])

        let noBasis = LabelDraftBuilder.build(from: ScannedLabel(name: "Bar"))
        #expect(reasons(noBasis, .basis) == [.missing])
        #expect(noBasis.flags(for: .servingWeight).isEmpty)
    }

    @Test func unmappedRowsAndUncertainFieldsAreFlagged() {
        let draft = LabelDraftBuilder.build(from: ScannedLabel(
            name: "Energy drink",
            basis: "per 100 ml",
            nutrients: [row("Caffeine", "32", "mg"), row("Sodium", "40", "mg")],
            uncertainFields: ["sodium", "name", "bogus"]
        ))
        #expect(reasons(draft, .nutrients) == [.unmappedRow("Caffeine")])
        #expect(reasons(draft, .nutrient(.sodium)) == [.modelUncertain])
        #expect(reasons(draft, .name) == [.modelUncertain])
        #expect(draft.flags.count == 3)
    }

    @Test func fieldKeysRoundTrip() {
        let fields: [LabelField] = [.name, .brand, .basis, .servingWeight, .nutrients] + Nutrient.allCases.map(LabelField.nutrient)
        for field in fields {
            #expect(LabelField(key: field.key) == field)
        }
        #expect(LabelField(key: "servingSize") == .servingWeight)
        #expect(LabelField(key: "nope") == nil)
    }
}

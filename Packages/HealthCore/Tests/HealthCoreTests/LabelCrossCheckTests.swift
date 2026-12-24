import Foundation
import HealthCore
import Testing

/// A model's reading checked against the panel's OCR text.
struct LabelCrossCheckTests {
    typealias Row = ScannedLabel.NutrientRow

    private func scanned(_ rows: Row...) -> ScannedLabel {
        ScannedLabel(name: "Soup", brand: "Just Soup", basis: "per 100 g", otherServings: ["1 bowl (250 g)"], nutrients: rows)
    }

    private func build(_ scanned: ScannedLabel, _ lines: String...) -> LabelDraft {
        LabelDraftBuilder.build(from: scanned, panel: RecognizedPage(prominentLines: lines))
    }

    private func reasons(_ draft: LabelDraft, _ nutrient: Nutrient) -> [LabelFlag.Reason] {
        draft.flags(for: .nutrient(nutrient)).map(\.reason)
    }

    @Test func aClearRowConfirmsReplacesOrFillsTheModelsValue() {
        let model = scanned(
            Row(name: "Sodium", amount: "100", unit: "mg"),
            Row(name: "Potassium", amount: "0.1", unit: "g")
        )
        let draft = build(model, "Sodium 170 mg", "Potassium 100 mg", "Calories 50", "Trans 0 g")
        #expect(draft.label.nutrients == NutrientValues([.sodium: 170, .potassium: 100, .energy: 50, .transFat: 0]))
        #expect(reasons(draft, .sodium) == [.replacedFromText(read: 100, stated: 170)])
        #expect(reasons(draft, .potassium) == [])
        #expect(reasons(draft, .energy) == [.filledFromText])
        #expect(reasons(draft, .transFat) == [.filledFromText])

        // Nothing else comes from the OCR text.
        let plain = LabelDraftBuilder.build(from: model)
        #expect(draft.label.name == plain.label.name)
        #expect(draft.label.brand == plain.label.brand)
        #expect(draft.label.basis == plain.label.basis)
        #expect(draft.label.servingSizes == plain.label.servingSizes)
    }

    @Test func anUnconfirmedValueIsFlaggedOnlyWhenHalfTheOthersAreConfirmed() {
        let model = scanned(
            Row(name: "Calories", amount: "50", unit: ""),
            Row(name: "Fat", amount: "1", unit: "g"),
            Row(name: "Protein", amount: "2", unit: "g")
        )
        // Protein's others: Calories confirmed, fat not. That's half.
        let half = build(model, "Calories 50")
        #expect(reasons(half, .protein) == [.unconfirmed])
        #expect(reasons(half, .totalFat) == [.unconfirmed])
        #expect(reasons(half, .energy) == [])
        #expect(half.label.nutrients[.protein] == 2)

        // Fewer than half: one of three.
        let more = scanned(model.nutrients[0], model.nutrients[1], model.nutrients[2], Row(name: "Sodium", amount: "5", unit: "mg"))
        let under = build(more, "Calories 50")
        #expect(reasons(under, .protein) == [])
        #expect(reasons(under, .sodium) == [])

        // A replaced value isn't a confirmed one.
        let replaced = build(model, "Fat 3 g")
        #expect(reasons(replaced, .protein) == [])

        // With no other value there is nothing to judge the OCR text by.
        let alone = build(scanned(Row(name: "Protein", amount: "2", unit: "g")), "Nutrition Facts")
        #expect(reasons(alone, .protein) == [])
    }

    @Test func missingCaloriesAreFlaggedAndOtherMissingValuesAreNot() {
        let draft = build(scanned(Row(name: "Protein", amount: "2", unit: "g")), "Protein 2 g")
        #expect(reasons(draft, .energy) == [.missing])
        #expect(reasons(draft, .totalFat) == [])
    }

    @Test func kilojoulesInTheTextNeverReplaceCalories() {
        let same = build(scanned(Row(name: "Calories", amount: "250", unit: "")), "Energy 1046 kJ")
        #expect(reasons(same, .energy) == [])
        #expect(same.label.nutrients[.energy] == 250)

        // 630 kJ is 150.6 kcal: the same Calories, printed in whole numbers.
        let close = build(scanned(Row(name: "Calories", amount: "150", unit: "")), "Energy 630 kJ")
        #expect(reasons(close, .energy) == [])
        #expect(close.label.nutrients[.energy] == 150)

        // A label that prints both works each out from its own factors, so
        // its kilojoules can be more than rounding away from its Calories.
        let oil = build(scanned(Row(name: "Calories", amount: "824", unit: "")), "Energy 3389 kJ", "824 kcal")
        #expect(reasons(oil, .energy) == [.unconfirmed])
        #expect(oil.label.nutrients[.energy] == 824)

        let different = build(scanned(Row(name: "Calories", amount: "140", unit: "")), "Energy 630 kJ")
        #expect(reasons(different, .energy) == [.unconfirmed])
        #expect(different.label.nutrients[.energy] == 140)

        // "1 046 kJ" isn't 1 Calorie or 11.
        let split = build(scanned(Row(name: "Calories", amount: "250", unit: "")), "Énergie 1 046 kJ", "250 kcal")
        #expect(reasons(split, .energy) == [])
        #expect(split.label.nutrients[.energy] == 250)

        // Kilojoules still fill Calories the model left out.
        let filled = build(scanned(Row(name: "Protein", amount: "2", unit: "g")), "Energy 630 kJ")
        #expect(reasons(filled, .energy) == [.filledFromText])
        #expect(filled.label.nutrients[.energy] == 630 / 4.184)

        // Calories in the text are exact: 151 isn't 150.
        let exact = build(scanned(Row(name: "Calories", amount: "150", unit: "")), "Calories 151")
        #expect(reasons(exact, .energy) == [.replacedFromText(read: 150, stated: 151)])
    }

    @Test func theOtherChecksRunOnTheFinalValues() {
        let model = scanned(
            Row(name: "Calories", amount: "50", unit: ""), Row(name: "Fat", amount: "2", unit: "g"),
            Row(name: "Carbohydrate", amount: "6", unit: "g"), Row(name: "Protein", amount: "2", unit: "g")
        )
        #expect(reasons(LabelDraftBuilder.build(from: model), .energy) == [])
        let draft = build(model, "Fat 20 g")
        #expect(reasons(draft, .energy) == [.energyMismatch(stated: 50, computed: 212)])
    }

    @Test func withoutPanelTextTheDraftIsTheModelsAlone() {
        let model = scanned(Row(name: "Protein", amount: "2", unit: "g"))
        let plain = LabelDraftBuilder.build(from: model)
        let front = RecognizedPage(transcript: "Just Soup\nProtein 9 g")
        #expect(LabelDraftBuilder.build(from: model, front: front) == plain)
        #expect(LabelDraftBuilder.build(from: model, front: front, panel: RecognizedPage()) == plain)
    }

    @Test func messagesGiveAmountsInTheirUnits() {
        let locale = Locale(identifier: "en_CA")
        func message(_ reason: LabelFlag.Reason, _ nutrient: Nutrient, _ unit: EnergyUnit = .kilocalories) -> String {
            LabelFlag(field: .nutrient(nutrient), reason: reason).message(energyUnit: unit, locale: locale)
        }
        #expect(message(.replacedFromText(read: 100, stated: 170), .sodium)
            == "The label’s text says 170 mg; the scan read 100 mg.")
        #expect(message(.replacedFromText(read: 1.5, stated: 0), .transFat)
            == "The label’s text says 0 g; the scan read 1.5 g.")
        #expect(message(.replacedFromText(read: 100, stated: 50), .energy, .kilojoules)
            == "The label’s text says 209 kJ; the scan read 418 kJ.")
        #expect(message(.filledFromText, .sodium) == "Read from the label’s text.")
        #expect(message(.unconfirmed, .sodium) == "The label’s text didn’t confirm this value.")
    }

    @Test func theNewReasonsRoundTripAndUnknownOnesStillDecode() throws {
        let flags = [
            LabelFlag(field: .nutrient(.sodium), reason: .replacedFromText(read: 100, stated: 170)),
            LabelFlag(field: .nutrient(.energy), reason: .filledFromText),
            LabelFlag(field: .nutrient(.iron), reason: .unconfirmed),
        ]
        #expect(try JSONDecoder().decode([LabelFlag].self, from: JSONEncoder().encode(flags)) == flags)
        let newer = Data(#"{"field":"sodium","reason":"somethingNewer"}"#.utf8)
        #expect(try JSONDecoder().decode(LabelFlag.self, from: newer).reason == .modelUncertain)
        #expect(flags.map(\.reason.isCorrection) == [true, true, false])
    }
}

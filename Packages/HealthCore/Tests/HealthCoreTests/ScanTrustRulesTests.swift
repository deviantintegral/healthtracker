import Foundation
import HealthCore
import Testing

struct ScanTrustRulesTests {
    @Test func allCapsNamesAreTitleCasedAndOtherTextIsLeftAlone() {
        let cases: [(String, String)] = [
            ("PEANUT BUTTER", "Peanut Butter"),
            ("KRAFT", "Kraft"),
            ("CAFÉ", "Café"),
            ("WHOLE-WHEAT", "Whole-Wheat"),
            ("1.5KG", "1.5kg"),
            ("2%", "2%"),
            ("OMEGA-3 EGGS", "Omega-3 Eggs"),
            ("A1 SAUCE", "A1 Sauce"),
            ("MILK 2% PARTLY SKIMMED", "Milk 2% Partly Skimmed"),
            ("PEANUT BUTTER 1.5KG", "Peanut Butter 1.5kg"),
            ("BBQ SAUCE", "Bbq Sauce"),
            ("  PEANUT   BUTTER ", "  Peanut   Butter "),
            ("ONLY PEANUTS Kraft", "ONLY PEANUTS Kraft"),
            ("Peanut butter", "Peanut butter"),
            ("", ""),
            ("   ", "   "),
            ("123", "123"),
        ]
        for (input, expected) in cases {
            #expect(ProductNameCasing.display(input) == expected, "\(input)")
        }
    }

    @Test func largeChangesNeedBothValuesAndMoreThanTwentyPercent() {
        func large(_ current: Double?, _ scanned: Double?) -> Bool {
            LabelCorrection.NutrientDifference(nutrient: .energy, current: current, scanned: scanned).isLargeChange
        }
        #expect(LabelCorrection.largeChangeThreshold == 0.2)
        #expect(large(600, 781))
        #expect(large(781, 600))
        #expect(!large(600, 640))
        #expect(!large(nil, 640))
        #expect(!large(600, nil))
        #expect(!large(0, 0))
        #expect(large(0, 5))
        #expect(large(5, 0))
    }

    @Test func aCorrectionClearsByItselfOnlyWhenNothingWouldChange() {
        let matching = LabelCorrection(comparedPer: nil, nutrients: [], agreed: [.energy, .protein], newServings: [])
        #expect(matching.clearsByItself)
        // A scan that read nothing, or not the energy, differs in nothing
        // either, but it hasn't checked the label.
        #expect(!LabelCorrection(comparedPer: nil, nutrients: [], newServings: []).clearsByItself)
        #expect(!LabelCorrection(comparedPer: nil, nutrients: [], agreed: [.protein], newServings: []).clearsByItself)
        let food = FoodMatchDescription(
            name: "Oats", brand: nil, labelBasis: .per100Grams, servingSizes: [],
            nutrients: NutrientValues([.energy: 380, .protein: 13]))
        var blurred = food
        blurred.nutrients = NutrientValues([:])
        #expect(LabelCorrection.compare(food: food, scanned: blurred).isEmpty)
        #expect(!LabelCorrection.compare(food: food, scanned: blurred).clearsByItself)
        #expect(LabelCorrection.compare(food: food, scanned: food).clearsByItself)
        let differing = LabelCorrection(
            comparedPer: nil, nutrients: [.init(nutrient: .energy, current: 1, scanned: 2)], newServings: []
        )
        #expect(!differing.clearsByItself)
        #expect(!LabelCorrection(comparedPer: nil, nutrients: [], newServings: [], isIncomparable: true).clearsByItself)
    }

    @Test func flaggedFieldsAreDistinctAndInFormOrder() {
        let flags = [
            LabelFlag(field: .nutrient(.protein), reason: .missing),
            LabelFlag(field: .nutrient(.energy), reason: .modelUncertain),
            LabelFlag(field: .nutrients, reason: .unmappedRow("Zinc")),
            LabelFlag(field: .nutrient(.energy), reason: .implausible),
            LabelFlag(field: .servingWeight, reason: .missingServingWeight),
            LabelFlag(field: .name, reason: .modelUncertain),
            LabelFlag(field: .basis, reason: .missing),
            LabelFlag(field: .brand, reason: .missing),
            LabelFlag(field: .nutrient(.energy), reason: .missing),
        ]
        let expected: [LabelField] = [.name, .brand, .basis, .servingWeight, .nutrients, .nutrient(.energy), .nutrient(.protein)]
        #expect(flags.flaggedFields == expected)
        #expect(LabelDraft(label: LabelNormalizer.normalize(ScannedLabel(name: "x", basis: "", nutrients: [])), flags: flags).flaggedFields == expected)
        #expect([LabelFlag]().flaggedFields.isEmpty)
    }
}

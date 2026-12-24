import HealthCore
import LabelScanEvaluation
import Testing

struct LabelScanScoringTests {
    private let expected = ExpectedValues(
        status: .draft, name: "Tomato & Basil Soup", brand: "Just Soup", basis: .per100Grams,
        nutrients: ["energy": 400, "protein": 4, "sodium": 200]
    )

    private func draft(
        name: String = "Tomato & Basil Soup", brand: String? = "Just Soup",
        energy: Double = 400, protein: Double = 4, sodium: Double = 200, flags: [LabelFlag] = []
    ) -> LabelDraft {
        LabelDraft(
            label: NormalizedLabel(
                name: name, brand: brand, basis: .per100Grams,
                nutrients: NutrientValues([.energy: energy, .protein: protein, .sodium: sodium])
            ),
            flags: flags
        )
    }

    private func wrong(_ draft: LabelDraft) -> [String] {
        LabelScoring.compare(draft, expected).filter { !$0.correct }.map(\.field.key)
    }

    @Test func aFieldIsRightOnlyWhenEveryRunHasIt() {
        let score = FixtureScore(product: "soup", drafts: [draft(), draft(protein: 9), draft()], expected: expected)
        #expect(score.wrongFields.map(\.key) == ["protein"])
        #expect(LabelScoring.summary([score]).contains("| protein | 0/1 |"))
        #expect(LabelScoring.summary([score]).contains("| sodium | 1/1 |"))
    }

    @Test func aRunWithoutADraftGetsNoFieldRight() {
        let score = FixtureScore(product: "soup", drafts: [draft(), nil], expected: expected)
        #expect(score.wrongFields.count == 6)
    }

    @Test func numbersAreRightWithinTheToleranceAndTextIgnoringPunctuation() {
        // Half a unit for small amounts, 5 % for large ones, 5 kcal for energy.
        #expect(wrong(draft(energy: 405, protein: 4.5, sodium: 210)) == [])
        #expect(wrong(draft(energy: 406, protein: 4.6, sodium: 211)).sorted() == ["energy", "protein", "sodium"])
        #expect(wrong(draft(name: "TOMATO  &  basil-soup", brand: "just soup.")) == [])
        #expect(wrong(draft(name: "Basil & Tomato Soup", brand: nil)) == ["name", "brand"])
    }

    @Test func flagsAreCountedByReasonWithCorrectionsApart() {
        // Stands in for the filled and replaced reasons.
        let isCorrection = { (reason: LabelFlag.Reason) in reason == .missing }
        let flags = [
            LabelFlag(field: .nutrient(.energy), reason: .missing),
            LabelFlag(field: .nutrient(.protein), reason: .modelUncertain),
            LabelFlag(field: .nutrient(.sodium), reason: .modelUncertain),
        ]
        let score = FixtureScore(product: "soup", drafts: [draft(protein: 9, flags: flags)], expected: expected)
        let summary = LabelScoring.summary([score], isCorrection: isCorrection)
        #expect(summary.contains("| missing | 1 | 0 |"))
        #expect(summary.contains("| modelUncertain | 2 | 1 |"))
        #expect(summary.contains("Flag precision (flagged fields that were wrong, corrections apart): 1/2."))
        #expect(summary.contains("Flag recall (wrong fields that were flagged): 1/1."))
        #expect(summary.contains("| soup | energy | 1 | ✓ | 400.0 / 400.0 kcal |"))
    }
}

import HealthCore
import LabelScanEvaluation
import Testing

/// Where the evaluation says a wrong value was lost: OCR, the model or the
/// normaliser.
struct LabelScanAttributionTests {
    static let expected = ExpectedValues(
        status: .verified, name: "Crème Soup", brand: "Just Soup", basis: .serving, servingMilliliters: 250,
        nutrients: ["sodium": 170, "protein": 3, "totalFat": 8]
    )

    static func run(reading: ScannedLabel?) -> ScanRecording.Run {
        ScanRecording.Run(
            front: RecognizedPage(transcript: "JUST SOUP\nCreme | soup"),
            panel: RecognizedPage(
                transcript: "Per 1 cup (250 mL)\nSodium 170 mg\nodium 170 mg",
                tableRows: [["Fat / Lipides 8 g", "10 %"], ["Sodium 170 mg", "7 %"]]
            ),
            reading: reading, strategy: reading == nil ? nil : "guidedWithImages"
        )
    }

    static let reading = ScannedLabel(
        name: "Family Recipe", brand: "Just Soup", basis: "per 1 cup (25 mL)",
        nutrients: [
            .init(name: "Fat", amount: "3", unit: "g"),
            // The normaliser doesn't know this unit, so it drops a right row.
            .init(name: "Sodium", amount: "170", unit: "milligrams"),
            .init(name: "Protein", amount: "3", unit: "g"),
        ]
    )

    func attribute(_ field: LabelField, reading: ScannedLabel? = reading) -> Attribution {
        Attribution(field: field, run: Self.run(reading: reading), expected: Self.expected)
    }

    @Test func aNutrientIsLostAtOCRThenTheModelThenTheNormaliser() {
        // No line names protein.
        #expect(attribute(.nutrient(.protein)) == Attribution(stage: .ocr, ocrLine: nil, modelRow: "Protein 3 g"))
        #expect(attribute(.nutrient(.totalFat)) == Attribution(stage: .model, ocrLine: "Fat / Lipides 8 g", modelRow: "Fat 3 g"))
        #expect(attribute(.nutrient(.sodium)) == Attribution(stage: .normaliser, ocrLine: "Sodium 170 mg", modelRow: "Sodium 170 milligrams"))
        #expect(attribute(.nutrient(.totalFat), reading: nil) == Attribution(stage: .model, ocrLine: "Fat / Lipides 8 g", modelRow: nil))
    }

    @Test func textFieldsAndTheBasisAreAttributedToo() {
        // Accents, case and punctuation don't count.
        #expect(attribute(.name) == Attribution(stage: .model, ocrLine: "JUST SOUP / Creme | soup", modelRow: "Family Recipe"))
        #expect(attribute(.brand).stage == .model)
        let noFront = ScanRecording.Run(front: RecognizedPage(transcript: "soup"), panel: RecognizedPage(), reading: Self.reading, strategy: nil)
        #expect(Attribution(field: .name, run: noFront, expected: Self.expected).stage == .ocr)
        #expect(attribute(.basis) == Attribution(stage: .model, ocrLine: "Per 1 cup (250 mL)", modelRow: "per 1 cup (25 mL)"))
    }

    @Test func theReportGroupsRunsAndEscapesPipes() {
        let recording = ScanRecording(macOS: "27.0", language: "en", runs: [Self.run(reading: Self.reading), Self.run(reading: Self.reading)])
        let drafts = recording.runs.map { run in
            LabelDraft(label: LabelNormalizer.normalize(run.reading!), flags: [])
        }
        let score = FixtureScore(product: "soup", drafts: drafts, expected: Self.expected)
        let report = Attribution.report(score: score, recording: recording, expected: Self.expected).joined(separator: "\n")
        #expect(report.contains("| totalFat | 1, 2 | model | Fat / Lipides 8 g | Fat 3 g |"))
        #expect(report.contains("| sodium | 1, 2 | normaliser |"))
        #expect(report.contains("| name | 1, 2 | model | JUST SOUP / Creme \\| soup | Family Recipe |"))
    }

    @Test func aNutrientsOCRLineIsAClearRowNotAnIngredient() {
        let panel = RecognizedPage(
            transcript: "Ingredients: salt\nCalcium hydroxide\nalcium 50 mg",
            prominentLines: [
                "cheddar che se, salt,", "and artificial flavour), Calcium", "hydroxide. Contains: Mik",
                "odium 170 mg", "alcium 50 mg",
            ]
        )
        let run = ScanRecording.Run(front: RecognizedPage(), panel: panel, reading: nil, strategy: nil)
        let expected = ExpectedValues(status: .verified, name: "Chips", basis: .serving, nutrients: ["sodium": 170, "calcium": 50])
        #expect(Attribution(field: .nutrient(.sodium), run: run, expected: expected).ocrLine == "odium 170 mg")
        #expect(Attribution(field: .nutrient(.calcium), run: run, expected: expected).ocrLine == "alcium 50 mg")
    }

    @Test func differingOCRLinesAreListed() {
        var second = Self.run(reading: nil)
        second.panel.transcript = "Per 1 cup (250 mL)\nSodium 110 mg\nodium 170 mg"
        second.front.prominentLines = ["B", "A"]
        var first = Self.run(reading: nil)
        first.front.prominentLines = ["A", "B"]
        let report = ScanRecording(macOS: "27.0", language: "en", runs: [first, second]).ocrDifferenceReport.joined(separator: "\n")
        #expect(report.contains("| panel | text | Sodium 170 mg | 1 |"))
        #expect(report.contains("| panel | text | Sodium 110 mg | 2 |"))
        #expect(report.contains("OCR front, large type: the same lines in a different order"))
        #expect(!report.contains("table"))
        #expect(ScanRecording(macOS: "27.0", language: "en", runs: [first, first]).ocrDifferenceReport.isEmpty)
    }
}

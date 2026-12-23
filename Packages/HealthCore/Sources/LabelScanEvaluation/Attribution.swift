import Foundation
import HealthCore

/// Where one run lost a wrong field's value, for the evaluation's report. A
/// guide for reading the report, not an app rule.
public struct Attribution: Equatable, Sendable {
    public enum Stage: String, Sendable {
        /// The text the model was given doesn't have it.
        case ocr = "OCR"
        /// OCR has it, but the model's reading doesn't.
        case model
        /// The model read it, and the draft still has it wrong.
        case normaliser
    }

    public var stage: Stage
    /// The OCR line for the field. Nil when there is none.
    public var ocrLine: String?
    /// The model's row (or name, brand or basis) for the field. Nil when
    /// there is none.
    public var modelRow: String?

    public init(stage: Stage, ocrLine: String?, modelRow: String?) {
        self.stage = stage
        self.ocrLine = ocrLine
        self.modelRow = modelRow
    }

    public init(field: LabelField, run: ScanRecording.Run, expected: ExpectedValues) {
        switch field {
        case .name: self = .text(expected.name, model: run.reading?.name, front: run.front)
        case .brand: self = .text(expected.brand, model: run.reading?.brand, front: run.front)
        case .nutrient(let nutrient): self = .nutrient(nutrient, run: run, expected: expected)
        case .basis, .servingWeight, .nutrients: self = .basis(run: run, expected: expected)
        }
    }

    /// A name or brand: OCR's loss when an expected word isn't on the front.
    private static func text(_ wanted: String?, model: String?, front: RecognizedPage) -> Attribution {
        let wantedWords = Set(words(wanted ?? ""))
        let frontLines = lines(front.transcript) + front.prominentLines + rows(front)
        var seen: Set<String> = []
        let matching = frontLines.filter { !wantedWords.isDisjoint(with: words($0)) && seen.insert(words($0).joined(separator: " ")).inserted }
        let found = wantedWords.isSubset(of: frontLines.flatMap(words))
        return Attribution(
            stage: found ? .model : .ocr,
            ocrLine: matching.isEmpty ? nil : matching.joined(separator: " / "),
            modelRow: model
        )
    }

    private static func nutrient(_ nutrient: Nutrient, run: ScanRecording.Run, expected: ExpectedValues) -> Attribution {
        func names(_ text: String) -> Bool {
            switch NutrientNameMatcher.match(text) {
            case .nutrient(let match): match == nutrient
            case .salt: nutrient == .sodium
            case .ignored, .unknown: false
            }
        }
        // A clear row first: a plain line naming the nutrient can be an
        // ingredient ("salt", "Calcium hydroxide").
        let ocrLine = OCRNutrientRows.readings(in: run.panel).first { names($0.row.name) }?.line
            ?? rows(run.panel).first(where: names) ?? lines(run.panel.transcript).first(where: names)
        let wanted = expected.nutrients[nutrient.rawValue]
        let modelRows = (run.reading?.nutrients ?? []).filter { names($0.name) }
        let rightRow = modelRows.first { row in
            // The row's value in the nutrient's unit, or its bare number when
            // the normaliser can't read the row.
            let normalised = LabelNormalizer.normalize(ScannedLabel(nutrients: [row])).nutrients[nutrient]
            let number = normalised ?? LabelNumber.parse(String(row.amount.prefix { !$0.isLetter && $0 != "%" }))
            return wanted.map { LabelScoring.close(number, $0, energy: nutrient == .energy) } ?? false
        }
        let modelRow = (rightRow ?? modelRows.first).map { row in
            [row.name, row.amount, row.unit].filter { !$0.isEmpty }.joined(separator: " ")
        }
        let stage: Stage = ocrLine == nil ? .ocr : rightRow == nil ? .model : .normaliser
        return Attribution(stage: stage, ocrLine: ocrLine, modelRow: modelRow)
    }

    /// The basis: a line or reading states it when it has the expected
    /// amounts ("1 cup (250 mL)" has 250).
    private static func basis(run: ScanRecording.Run, expected: ExpectedValues) -> Attribution {
        let amounts = expected.basis == .serving
            ? [expected.servingGrams, expected.servingMilliliters].compactMap { $0 }
            : [100]
        func states(_ text: String) -> Bool {
            // A serving without a weight or volume has no number to look for.
            if amounts.isEmpty { return LabelBasisParser.parse(text) != nil }
            let numbers = text.matches(of: /\d+(?:[.,]\d+)?/).compactMap { LabelNumber.parse(String($0.output)) }
            return amounts.allSatisfy(numbers.contains)
        }
        let ocrLine = (rows(run.panel) + lines(run.panel.transcript)).first(where: states)
        let modelRow = run.reading?.basis
        let stage: Stage = ocrLine == nil ? .ocr : modelRow.map(states) == true ? .normaliser : .model
        return Attribution(stage: stage, ocrLine: ocrLine, modelRow: modelRow)
    }

    /// The report's table of wrong fields: one row for each field and way it
    /// was lost, with the runs that lost it that way. Empty when every field
    /// was right on every run.
    public static func report(score: FixtureScore, recording: ScanRecording, expected: ExpectedValues) -> [String] {
        var table: [String] = []
        for (field, results) in score.fields {
            var losses: [(loss: Attribution, runs: [Int])] = []
            for (index, (result, run)) in zip(results, recording.runs).enumerated() where !result.correct {
                let loss = Attribution(field: field, run: run, expected: expected)
                if let same = losses.firstIndex(where: { $0.loss == loss }) {
                    losses[same].runs.append(index + 1)
                } else {
                    losses.append((loss, [index + 1]))
                }
            }
            table += losses.map { loss, runs in
                "| \(field.key) | \(runs.map(String.init).joined(separator: ", ")) | \(loss.stage.rawValue) | "
                    + "\(LabelScoring.cell(loss.ocrLine ?? "none")) | \(LabelScoring.cell(loss.modelRow ?? "none")) |"
            }
        }
        guard !table.isEmpty else { return [] }
        return ["Where wrong values were lost:", "", "| Field | Runs | Lost at | OCR line | Model’s row |", "| --- | --- | --- | --- | --- |"] + table
    }

    private static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en"))
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
    }

    private static func lines(_ text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).map(String.init)
    }

    private static func rows(_ page: RecognizedPage) -> [String] {
        page.tableRows.map { $0.joined(separator: " ") }
    }
}

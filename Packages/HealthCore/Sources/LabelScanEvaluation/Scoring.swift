import HealthCore

/// One field of one run's draft, compared with its expected value.
public struct FieldResult: Equatable, Sendable {
    public var field: LabelField
    public var correct: Bool
    /// Why the draft flagged the field; empty when it didn't.
    public var reasons: [LabelFlag.Reason]
    /// The draft's value and the expected one.
    public var detail: String

    public var flagged: Bool { !reasons.isEmpty }
}

/// Every run of one fixture, scored.
public struct FixtureScore: Sendable {
    public var product: String
    /// Each run's results, with the same fields in the same order. A run
    /// without a draft has every field wrong and unflagged.
    public var runs: [[FieldResult]]

    /// - Parameter drafts: each run's draft, nil when the run gave none.
    public init(product: String, drafts: [LabelDraft?], expected: ExpectedValues) {
        self.product = product
        runs = drafts.map { draft in
            if let draft { return LabelScoring.compare(draft, expected) }
            let empty = LabelDraft(label: NormalizedLabel(name: "", basis: nil, nutrients: NutrientValues()), flags: [])
            return LabelScoring.compare(empty, expected).map {
                FieldResult(field: $0.field, correct: false, reasons: [], detail: "no draft")
            }
        }
    }

    /// Each scored field, with its result on every run.
    public var fields: [(field: LabelField, results: [FieldResult])] {
        guard let first = runs.first else { return [] }
        return first.indices.map { index in (first[index].field, runs.map { $0[index] }) }
    }

    /// The fields that weren't right on every run.
    public var wrongFields: [LabelField] {
        fields.filter { !$0.results.allSatisfy(\.correct) }.map(\.field)
    }
}

/// Scores scanned drafts against expected values, for the evaluation and the
/// replay of its recordings.
public enum LabelScoring {
    /// Text ignoring case, spacing and punctuation; numbers within
    /// max(0.5 unit, 5 %), and energy within 5 kcal.
    public static func compare(_ draft: LabelDraft, _ expected: ExpectedValues) -> [FieldResult] {
        let label = draft.label
        func reasons(_ fields: LabelField...) -> [LabelFlag.Reason] {
            fields.flatMap { draft.flags(for: $0) }.map(\.reason)
        }
        func same(_ a: String?, _ b: String?) -> Bool {
            let fold = { (s: String?) in (s ?? "").lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ") }
            return fold(a) == fold(b)
        }

        var results = [
            FieldResult(field: .name, correct: same(label.name, expected.name), reasons: reasons(.name), detail: "\(label.name) / \(expected.name)"),
            FieldResult(field: .brand, correct: same(label.brand, expected.brand), reasons: reasons(.brand), detail: "\(label.brand ?? "–") / \(expected.brand ?? "–")"),
        ]

        let basisCorrect: Bool
        switch (label.basis, expected.basis) {
        case (.serving(let serving)?, .serving):
            basisCorrect = serving.grams == expected.servingGrams && serving.milliliters == expected.servingMilliliters
        case (.per100Grams?, .per100Grams), (.per100Milliliters?, .per100Milliliters):
            basisCorrect = true
        default:
            basisCorrect = false
        }
        results.append(FieldResult(
            field: .basis, correct: basisCorrect, reasons: reasons(.basis, .servingWeight),
            detail: "\(String(describing: label.basis)) / \(expected.basis.rawValue) \(expected.servingGrams.map { "\($0) g" } ?? "") \(expected.servingMilliliters.map { "\($0) ml" } ?? "")"
        ))

        for nutrient in Nutrient.allCases {
            guard let wanted = expected.nutrients[nutrient.rawValue] else { continue }
            let actual = label.nutrients[nutrient]
            results.append(FieldResult(
                field: .nutrient(nutrient),
                correct: close(actual, wanted, energy: nutrient == .energy),
                reasons: reasons(.nutrient(nutrient)),
                detail: "\(actual.map { "\($0)" } ?? "–") / \(wanted) \(nutrient.unit.rawValue)"
            ))
        }
        return results
    }

    /// Whether a number is right: within `compare`'s tolerance.
    static func close(_ actual: Double?, _ wanted: Double, energy: Bool = false) -> Bool {
        guard let actual else { return false }
        return abs(actual - wanted) <= (energy ? 5 : max(0.5, 0.05 * wanted))
    }

    /// The report's summary. A field counts as right only when it's right on
    /// every run of its fixture. Flags are counted once per run.
    ///
    /// - Parameter isCorrection: whether a flag's reason says the value was
    ///   filled or replaced from the label's text. Such a flag is expected on
    ///   a right value, so it's listed apart from flag precision. Tests pass
    ///   their own.
    public static func summary(
        _ fixtures: [FixtureScore], isCorrection: (LabelFlag.Reason) -> Bool = \.isCorrection
    ) -> [String] {
        let fields = fixtures.flatMap(\.fields)
        guard !fields.isEmpty else { return ["No products were scanned."] }

        var lines = ["## Summary", "", "| Field | Accuracy |", "| --- | --- |"]
        let byField = Dictionary(grouping: fields, by: \.field.key)
        for key in byField.keys.sorted() {
            let products = byField[key]!
            lines.append("| \(key) | \(products.filter { $0.results.allSatisfy(\.correct) }.count)/\(products.count) |")
        }
        let right = fields.filter { $0.results.allSatisfy(\.correct) }.count

        let results = fixtures.flatMap(\.runs).flatMap { $0 }
        let flags = results.flatMap { result in result.reasons.map { (kind: kind($0), correct: result.correct) } }
        let checked = results.filter { $0.reasons.contains { !isCorrection($0) } }
        let wrong = results.filter { !$0.correct }
        lines += [
            "",
            "Overall: \(right)/\(fields.count) fields right on every run.",
            "Flag precision (flagged fields that were wrong, corrections apart): \(checked.filter { !$0.correct }.count)/\(checked.count).",
            "Flag recall (wrong fields that were flagged): \(wrong.filter(\.flagged).count)/\(wrong.count).",
        ]

        let byReason = Dictionary(grouping: flags, by: \.kind)
        if !byReason.isEmpty {
            lines += ["", "| Flag reason | Flags | On a wrong value |", "| --- | --- | --- |"]
            lines += byReason.keys.sorted().map { key in
                "| \(key) | \(byReason[key]!.count) | \(byReason[key]!.filter { !$0.correct }.count) |"
            }
        }

        let corrected = fixtures.flatMap { fixture in
            fixture.runs.enumerated().flatMap { run, results in
                results.filter { $0.reasons.contains(where: isCorrection) }.map { result in
                    "| \(fixture.product) | \(result.field.key) | \(run + 1) | \(result.correct ? "✓" : "✗") | \(cell(result.detail)) |"
                }
            }
        }
        if !corrected.isEmpty {
            lines += ["", "Values filled or replaced from the label’s text:", ""]
            lines += ["| Product | Field | Run | Result | Detail |", "| --- | --- | --- | --- | --- |"]
            lines += corrected
        }
        return lines
    }

    /// A value as a Markdown table cell: a "|" would split it.
    public static func cell(_ text: String) -> String {
        text.replacing("|", with: "\\|").replacing("\n", with: " ")
    }

    /// A flag reason without its values.
    private static func kind(_ reason: LabelFlag.Reason) -> String {
        switch reason {
        case .energyMismatch: "energyMismatch"
        case .exceedsParent: "exceedsParent"
        case .implausible: "implausible"
        case .missingServingWeight: "missingServingWeight"
        case .missing: "missing"
        case .unmappedRow: "unmappedRow"
        case .modelUncertain: "modelUncertain"
        case .replacedFromText: "replacedFromText"
        case .filledFromText: "filledFromText"
        case .unconfirmed: "unconfirmed"
        case .notOnPackage: "notOnPackage"
        case .joinedBrand: "joinedBrand"
        case .claim: "claim"
        }
    }
}

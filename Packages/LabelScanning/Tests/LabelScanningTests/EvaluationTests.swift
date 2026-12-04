import Foundation
import HealthCore
import LabelScanning
import Testing

/// A product's hand-entered label values (`expected.json`).
struct ExpectedValues: Decodable {
    enum Status: String, Decodable { case draft, verified }
    enum Basis: String, Decodable { case serving, per100Grams, per100Milliliters }

    var status: Status
    var name: String
    var brand: String?
    var basis: Basis
    var servingGrams: Double?
    var servingMilliliters: Double?
    /// Canonical units, keyed by `Nutrient` raw value.
    var nutrients: [String: Double]

    static func load(_ product: URL) throws -> ExpectedValues {
        try JSONDecoder().decode(ExpectedValues.self, from: Data(contentsOf: product.appending(path: "expected.json")))
    }
}

/// Every product has photos and valid expected values. Runs on CI, so a
/// malformed fixture fails the build.
struct ExpectedValuesTests {
    @Test func everyProductHasPhotosAndValidExpectedValues() throws {
        let products = Fixtures.products()
        #expect(!products.isEmpty)
        for product in products {
            let expected = try ExpectedValues.load(product)
            for key in expected.nutrients.keys {
                #expect(Nutrient(rawValue: key) != nil, "\(product.lastPathComponent): unknown nutrient \(key)")
            }
            #expect(!expected.name.isEmpty)
            for photo in ["front.jpg", "panel.jpg"] {
                #expect(FileManager.default.fileExists(atPath: product.appending(path: photo).path), "\(product.lastPathComponent) has no \(photo)")
            }
        }
    }
}

/// Measures scanning accuracy on the fixtures with the real on-device
/// model. Needs Apple Intelligence, so it only runs when asked:
///
///     LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation
///
/// The report goes to `LabelScanningEvaluation/latest-report.md` (not
/// committed) and is attached to the test result.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["LABEL_SCANNING_EVALUATION"] == "1", "Set LABEL_SCANNING_EVALUATION=1 to run"))
struct EvaluationTests {
    struct FieldResult {
        var field: LabelField
        var correct: Bool
        var flagged: Bool
        var detail: String
    }

    @Test(.timeLimit(.minutes(30)))
    func scanAccuracyOnFixtures() async throws {
        let model = ScanModel.onDevice()
        try #require(model.availability == .available, "The on-device model isn't available: \(model.availability)")
        let scanner = LabelScanner(models: [model])

        var report = ["# Label scanning evaluation", "", "Run \(Date.now.formatted(.iso8601)). Model tier: on-device.", ""]
        var all: [FieldResult] = []
        let clock = ContinuousClock()

        for product in Fixtures.products() {
            let expected = try ExpectedValues.load(product)
            let front = LabelImage.load(contentsOf: product.appending(path: "front.jpg")).map(LabelPhoto.init)
            let panel = LabelImage.load(contentsOf: product.appending(path: "panel.jpg")).map(LabelPhoto.init)

            let start = clock.now
            let outcome = await scanner.scan(front: front, panel: panel)
            let elapsed = clock.now - start

            report.append("## \(product.lastPathComponent) (expected values: \(expected.status.rawValue))")
            report.append("")
            guard case .draft(let draft, let tier, let strategy) = outcome else {
                report += ["Scan failed: \(outcome)", ""]
                continue
            }
            let results = Self.compare(draft, expected)
            all += results
            let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            report.append("Latency \(String(format: "%.1f", seconds)) s, tier \(tier.rawValue), strategy \(strategy.rawValue).")
            report += ["", "| Field | Result | Flagged | Detail |", "| --- | --- | --- | --- |"]
            report += results.map { "| \($0.field.key) | \($0.correct ? "✓" : "✗") | \($0.flagged ? "yes" : "") | \($0.detail) |" }
            report.append("")
        }

        report += Self.summary(all)
        let text = report.joined(separator: "\n")
        let url = Fixtures.directory.deletingLastPathComponent().appending(path: "latest-report.md")
        try text.write(to: url, atomically: true, encoding: .utf8)
        Attachment.record(text, named: "label-scanning-report.md")
        print(text)
    }

    /// Exact for text (ignoring case and spacing); numbers within
    /// max(0.5 unit, 5 %), and energy within 5 kcal.
    static func compare(_ draft: LabelDraft, _ expected: ExpectedValues) -> [FieldResult] {
        let label = draft.label
        func flagged(_ field: LabelField) -> Bool { !draft.flags(for: field).isEmpty }
        func same(_ a: String?, _ b: String?) -> Bool {
            let fold = { (s: String?) in (s ?? "").lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ") }
            return fold(a) == fold(b)
        }
        func close(_ actual: Double?, _ wanted: Double, energy: Bool = false) -> Bool {
            guard let actual else { return false }
            return abs(actual - wanted) <= (energy ? 5 : max(0.5, 0.05 * wanted))
        }

        var results = [
            FieldResult(field: .name, correct: same(label.name, expected.name), flagged: flagged(.name), detail: "\(label.name) / \(expected.name)"),
            FieldResult(field: .brand, correct: same(label.brand, expected.brand), flagged: flagged(.brand), detail: "\(label.brand ?? "–") / \(expected.brand ?? "–")"),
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
            field: .basis, correct: basisCorrect, flagged: flagged(.basis) || flagged(.servingWeight),
            detail: "\(String(describing: label.basis)) / \(expected.basis.rawValue) \(expected.servingGrams.map { "\($0) g" } ?? "") \(expected.servingMilliliters.map { "\($0) ml" } ?? "")"
        ))

        for nutrient in Nutrient.allCases {
            guard let wanted = expected.nutrients[nutrient.rawValue] else { continue }
            let actual = label.nutrients[nutrient]
            results.append(FieldResult(
                field: .nutrient(nutrient),
                correct: close(actual, wanted, energy: nutrient == .energy),
                flagged: flagged(.nutrient(nutrient)),
                detail: "\(actual.map { "\($0)" } ?? "–") / \(wanted) \(nutrient.unit.rawValue)"
            ))
        }
        return results
    }

    static func summary(_ results: [FieldResult]) -> [String] {
        guard !results.isEmpty else { return ["No products were scanned."] }
        var lines = ["## Summary", "", "| Field | Accuracy |", "| --- | --- |"]
        let byField = Dictionary(grouping: results, by: \.field.key)
        for key in byField.keys.sorted() {
            let fieldResults = byField[key]!
            lines.append("| \(key) | \(fieldResults.filter(\.correct).count)/\(fieldResults.count) |")
        }
        let correct = results.filter(\.correct).count
        let flags = results.filter(\.flagged)
        let wrong = results.filter { !$0.correct }
        lines += [
            "",
            "Overall: \(correct)/\(results.count) fields correct.",
            "Flag precision (flagged fields that were wrong): \(flags.filter { !$0.correct }.count)/\(flags.count).",
            "Flag recall (wrong fields that were flagged): \(wrong.filter(\.flagged).count)/\(wrong.count).",
        ]
        return lines
    }
}

import Foundation
import HealthCore
import LabelScanEvaluation
import LabelScanning
import Testing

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

    /// A product has no recording until the evaluation has run on it.
    @Test func everyRecordingIsWellFormed() throws {
        for product in Fixtures.products() where FileManager.default.fileExists(atPath: product.appending(path: "recording.json").path) {
            let recording = try ScanRecording.load(product)
            #expect(!recording.runs.isEmpty, "\(product.lastPathComponent): the recording has no runs")
        }
    }
}

/// Measures scanning accuracy and repeatability on the fixtures with the
/// real on-device model. Needs Apple Intelligence, so it only runs when
/// asked:
///
///     LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation
///
/// Each product is scanned `repeats` times, as in #163: every run is
/// scored, a field counts as right only when it's right on every run
/// (`LabelScoring`), and the report says whether OCR and the drafts matched
/// across runs. For each wrong field it says where the value was lost: OCR,
/// the model or the normaliser (`Attribution`). Each product's runs (the OCR
/// text and the model's raw reading) are written to its `recording.json`,
/// which is committed and never edited by hand. Every scan is prepared as
/// Scan Label prepares it (plan 56):
/// the model is prewarmed and the photos' OCR and prompt budget finish
/// before Read Label. Each run reports its wait after Read Label, which
/// compares with the total scan time of reports before plan 56, with the
/// time before it and each stage's time, and the report ends with each
/// stage's average. The report goes to `LabelScanningEvaluation/latest-report.md`
/// (not committed) and is attached to the test result.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["LABEL_SCANNING_EVALUATION"] == "1", "Set LABEL_SCANNING_EVALUATION=1 to run"))
struct EvaluationTests {
    /// Scans per product: the number of times the user tried in #163.
    static let repeats = 3

    @Test(.timeLimit(.minutes(90)))
    func scanAccuracyOnFixtures() async throws {
        let model = ScanModel.onDevice()
        try #require(model.availability == .available, "The on-device model isn't available: \(model.availability)")
        let language = ScanLanguage.english
        let scanner = LabelScanner(models: [model], language: language)
        let macOS = ProcessInfo.processInfo.operatingSystemVersionString

        var report = [
            "# Label scanning evaluation",
            "",
            "Run \(Date.now.formatted(.iso8601)) on macOS \(macOS). "
                + "Model tier: on-device. Scan language: \(language.name). Scans per product: \(Self.repeats).",
            "",
        ]
        var scores: [FixtureScore] = []
        var identicalDrafts = 0
        var identicalOCR = 0
        var allRuns: [RepeatScans.Run] = []
        let products = Fixtures.products()

        for product in products {
            let expected = try ExpectedValues.load(product)
            let front = LabelImage.load(contentsOf: product.appending(path: "front.jpg")).map(LabelPhoto.init)
            let panel = LabelImage.load(contentsOf: product.appending(path: "panel.jpg")).map(LabelPhoto.init)

            let scans = await RepeatScans.scan(times: Self.repeats, scanner: scanner, front: front, panel: panel)
            if scans.draftsIdentical { identicalDrafts += 1 }
            if scans.ocrIdentical { identicalOCR += 1 }
            allRuns += scans.runs
            let recording = scans.recording(macOS: macOS, language: language)
            try recording.save(to: product)

            report.append("## \(product.lastPathComponent) (expected values: \(expected.status.rawValue))")
            report.append("")
            report += scans.report
            report.append("")
            let score = FixtureScore(product: product.lastPathComponent, drafts: scans.runs.map(\.draft), expected: expected)
            scores.append(score)
            report += ["Accuracy over all runs:", "", "| Field | Result | Runs right | Flagged | Detail |", "| --- | --- | --- | --- | --- |"]
            for (field, results) in score.fields {
                let right = results.filter(\.correct).count
                // The first wrong run's values, or the first run's.
                let detail = (results.first { !$0.correct } ?? results[0]).detail
                report.append(
                    "| \(field.key) | \(right == results.count ? "✓" : "✗") | \(right)/\(results.count) | "
                        + "\(results.contains(where: \.flagged) ? "yes" : "") | \(LabelScoring.cell(detail)) |"
                )
            }
            report.append("")
            for section in [Attribution.report(score: score, recording: recording, expected: expected), recording.ocrDifferenceReport]
            where !section.isEmpty {
                report += section + [""]
            }
        }

        report += LabelScoring.summary(scores)
        report += [
            "",
            "Products with identical drafts across runs: \(identicalDrafts)/\(products.count).",
            "Products with identical OCR text across runs: \(identicalOCR)/\(products.count).",
            "",
        ]
        report += RepeatScans.timingReport(allRuns)
        let text = report.joined(separator: "\n")
        let url = Fixtures.directory.deletingLastPathComponent().appending(path: "latest-report.md")
        try text.write(to: url, atomically: true, encoding: .utf8)
        Attachment.record(text, named: "label-scanning-report.md")
        print(text)
    }
}

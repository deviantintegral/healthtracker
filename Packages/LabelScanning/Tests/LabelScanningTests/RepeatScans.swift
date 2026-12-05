import Foundation
import HealthCore
import LabelScanning

/// Scans the same photos several times and compares the runs, to measure
/// whether a scan is repeatable (#163). The evaluation runs it with the
/// real model; `LabelScannerTests` with stubs, so CI covers the comparison.
struct RepeatScans {
    struct Run {
        /// What OCR read from the front and the panel on this run. The
        /// scanner doesn't return its OCR text, so it's read again here.
        var frontText: RecognizedPage
        var panelText: RecognizedPage
        var outcome: ScanOutcome
        /// How long the scan took, in seconds.
        var seconds: Double

        var draft: LabelDraft? {
            if case .draft(let draft, _, _) = outcome { draft } else { nil }
        }

        /// The strategy, or why there's no draft.
        var summary: String {
            switch outcome {
            case .draft(_, let tier, let strategy): "\(tier.rawValue), \(strategy.rawValue), \(String(format: "%.1f", seconds)) s"
            case .unavailable(let reason): "unavailable (\(reason))"
            case .failed(let message): "failed (\(message))"
            }
        }
    }

    /// A field whose value differed between runs.
    struct Difference: Equatable {
        var field: String
        /// The field's value on each run, in order.
        var values: [String]
    }

    var runs: [Run]

    static func scan(
        times: Int, scanner: LabelScanner, pageReader: any PageReading,
        front: LabelPhoto?, panel: LabelPhoto?
    ) async -> RepeatScans {
        var runs: [Run] = []
        let clock = ContinuousClock()
        for _ in 0..<times {
            let frontText = await read(front, with: pageReader)
            let panelText = await read(panel, with: pageReader)
            let start = clock.now
            let outcome = await scanner.scan(front: front, panel: panel)
            let elapsed = clock.now - start
            let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            runs.append(Run(frontText: frontText, panelText: panelText, outcome: outcome, seconds: seconds))
        }
        return RepeatScans(runs: runs)
    }

    private static func read(_ photo: LabelPhoto?, with reader: any PageReading) async -> RecognizedPage {
        guard let photo else { return RecognizedPage() }
        return (try? await reader.read(photo.image)) ?? RecognizedPage()
    }

    var ocrIdentical: Bool {
        guard let first = runs.first else { return true }
        return runs.allSatisfy { $0.frontText == first.frontText && $0.panelText == first.panelText }
    }

    /// Every run gave a draft, and they were all the same.
    var draftsIdentical: Bool {
        let drafts = runs.compactMap(\.draft)
        guard drafts.count == runs.count, let first = drafts.first else { return false }
        return drafts.allSatisfy { $0 == first }
    }

    /// The fields that differed between runs' drafts, with each run's value
    /// ("–" when absent, or "no draft" when the run gave none).
    var differences: [Difference] {
        var fields: [(String, (LabelDraft) -> String)] = [
            ("name", { $0.label.name }),
            ("brand", { $0.label.brand ?? "–" }),
            ("netQuantity", { $0.label.netQuantity ?? "–" }),
            ("basis", { $0.label.basis.map { String(describing: $0) } ?? "–" }),
            ("servingSizes", { String(describing: $0.label.servingSizes) }),
        ]
        for nutrient in Nutrient.allCases {
            fields.append((nutrient.rawValue, { $0.label.nutrients[nutrient].map { "\($0)" } ?? "–" }))
        }
        fields += [
            ("unmappedRows", { $0.label.unmappedRows.joined(separator: ", ") }),
            ("uncertainFields", { $0.label.uncertainFields.joined(separator: ", ") }),
            ("flags", { $0.flags.map { "\($0.field.key): \($0.reason)" }.joined(separator: "; ") }),
        ]
        return fields.compactMap { field, value in
            let values = runs.map { $0.draft.map(value) ?? "no draft" }
            return Set(values).count > 1 ? Difference(field: field, values: values) : nil
        }
    }

    /// The report's section for one product.
    var report: [String] {
        var lines = [
            "Repeat scans: \(runs.count). OCR text identical: \(ocrIdentical ? "yes" : "no"). Drafts identical: \(draftsIdentical ? "yes" : "no").",
            "",
            "Runs: " + runs.enumerated().map { "\($0.offset + 1): \($0.element.summary)" }.joined(separator: "; ") + ".",
        ]
        let differences = differences
        if !differences.isEmpty {
            lines += ["", "| Field | " + runs.indices.map { "Run \($0 + 1)" }.joined(separator: " | ") + " |"]
            lines.append("| --- |" + String(repeating: " --- |", count: runs.count))
            // A "|" in a value (an OCR row, say) would split the Markdown cell.
            lines += differences.map { "| \($0.field) | " + $0.values.map { $0.replacingOccurrences(of: "|", with: "\\|") }.joined(separator: " | ") + " |" }
        }
        return lines
    }
}

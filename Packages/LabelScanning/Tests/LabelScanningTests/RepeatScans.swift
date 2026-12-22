import Foundation
import HealthCore
import LabelScanEvaluation
import LabelScanning

/// Scans the same photos several times and compares the runs, to measure
/// whether a scan is repeatable (#163). The evaluation runs it with the
/// real model; `LabelScannerTests` with stubs, so CI covers the comparison.
struct RepeatScans {
    struct Run {
        /// The scanner's report: the outcome, the stages' times (plan 56),
        /// and the OCR text and raw reading it used.
        var scan: ScanReport

        var outcome: ScanOutcome { scan.outcome }
        var timing: ScanTiming { scan.timing }

        var draft: LabelDraft? {
            if case .draft(let draft, _, _) = outcome { draft } else { nil }
        }

        /// The strategy and timing, or why there's no draft. The first
        /// figure is the wait after Read Label, which compares with the
        /// total scan time reports gave before plan 56.
        var summary: String {
            switch outcome {
            case .draft(_, let tier, let strategy): "\(tier.rawValue), \(strategy.rawValue), \(timingSummary)"
            case .unavailable(let reason): "unavailable (\(reason))"
            case .failed(let message): "failed (\(message)), \(timingSummary)"
            }
        }

        private var timingSummary: String {
            let stages: [(String, Duration?)] = [
                ("front OCR", timing.frontOCR), ("panel OCR", timing.panelOCR), ("prompt budget", timing.promptBudget),
                ("model", timing.modelRequests.isEmpty ? nil : timing.model), ("draft", timing.draft),
            ]
            let timed = stages.compactMap { name, duration in duration.map { "\(name) \(Self.format($0))" } }
            return "\(Self.format(timing.afterReadLabel)) s after Read Label (before: \(Self.format(timing.beforeReadLabel)) s; "
                + timed.joined(separator: ", ") + ")"
        }

        static func format(_ duration: Duration) -> String {
            String(format: "%.2f", duration.seconds)
        }
    }

    /// One row of the timing table: a stage's average over the runs that
    /// had it.
    struct StageAverage: Equatable {
        var stage: String
        var seconds: Double
        var runs: Int
    }

    /// Each stage's average time over `runs`, then the time before Read
    /// Label, after it, and both together.
    static func stageAverages(_ runs: [Run]) -> [StageAverage] {
        let stages: [(String, (ScanTiming) -> Duration?)] = [
            ("Front OCR", { $0.frontOCR }),
            ("Panel OCR", { $0.panelOCR }),
            ("Prompt budget", { $0.promptBudget }),
            ("Model", { $0.modelRequests.isEmpty ? nil : $0.model }),
            ("Draft", { $0.draft }),
            ("Before Read Label", { $0.beforeReadLabel }),
            ("After Read Label (the wait)", { $0.afterReadLabel }),
            ("Total", { $0.beforeReadLabel + $0.afterReadLabel }),
        ]
        return stages.compactMap { name, duration in
            let values = runs.compactMap { duration($0.timing)?.seconds }
            guard !values.isEmpty else { return nil }
            return StageAverage(stage: name, seconds: values.reduce(0, +) / Double(values.count), runs: values.count)
        }
    }

    /// The report's timing table over every run of every product.
    static func timingReport(_ runs: [Run]) -> [String] {
        ["## Timing", "", "Average seconds per scan, over \(runs.count) scans.", "", "| Stage | Average (s) | Scans |", "| --- | --- | --- |"]
            + stageAverages(runs).map { "| \($0.stage) | \(String(format: "%.2f", $0.seconds)) | \($0.runs) |" }
    }

    /// A field whose value differed between runs.
    struct Difference: Equatable {
        var field: String
        /// The field's value on each run, in order.
        var values: [String]
    }

    var runs: [Run]

    static func scan(times: Int, scanner: LabelScanner, front: LabelPhoto?, panel: LabelPhoto?) async -> RepeatScans {
        var runs: [Run] = []
        for _ in 0..<times {
            // As in Scan Label (plan 56): prepared when the sheet opens, with
            // the photos' early work done while the user takes them.
            let prepared = scanner.prepare()
            prepared.update(front: front, panel: panel)
            await prepared.waitForEarlyWork()
            runs.append(Run(scan: await scanner.scan(prepared: prepared)))
        }
        return RepeatScans(runs: runs)
    }

    /// Whether the models were given the same OCR text on every run.
    var ocrIdentical: Bool {
        guard let first = runs.first else { return true }
        return runs.allSatisfy { $0.scan.frontText == first.scan.frontText && $0.scan.panelText == first.scan.panelText }
    }

    /// The runs as `recording.json` keeps them.
    func recording(macOS: String, language: ScanLanguage) -> ScanRecording {
        ScanRecording(macOS: macOS, language: language.code, runs: runs.map { run in
            var strategy: String?
            var failure: String?
            switch run.outcome {
            case .draft(_, _, let used): strategy = used.rawValue
            case .unavailable(let reason): failure = "unavailable (\(reason))"
            case .failed(let message): failure = message
            }
            return ScanRecording.Run(
                front: run.scan.frontText, panel: run.scan.panelText,
                reading: run.scan.reading, strategy: strategy, failure: failure
            )
        })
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

extension Duration {
    var seconds: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}

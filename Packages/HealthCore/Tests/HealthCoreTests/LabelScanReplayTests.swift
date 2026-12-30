import Foundation
import HealthCore
import LabelScanEvaluation
import Testing

/// Replays the evaluation's recorded runs (`LabelScanningEvaluation/Fixtures`)
/// through `LabelDraftBuilder` and scores them, so HealthCore's rules can't
/// lose accuracy unnoticed. Prints the score.
struct LabelScanReplayTests {
    private struct Miss: Hashable {
        var fixture: String
        var field: LabelField
        /// Counted from 1.
        var run: Int

        init(_ fixture: String, _ field: LabelField, run: Int) {
            self.fixture = fixture
            self.field = field
            self.run = run
        }

        var description: String { "\(fixture), \(field.key), run \(run)" }
    }

    private static let dole = "dole-pineapple-passion-mango-cocktail"
    private static let doritos = "doritos-nacho-cheese"
    private static let justSoup = "just-soup-broccoli-cheese"
    private static let oldElPaso = "old-el-paso-stand-n-stuff-taco-kit"

    /// The only fields allowed to be wrong, and whether the draft flags each.
    /// All are names and brands, which the scan never changes.
    private static let knownMisses: [(miss: Miss, flagged: Bool, reason: String)] = [
        (Miss(dole, .name, run: 1), false, "the model puts “cocktail” before the flavours"),
        (Miss(dole, .name, run: 2), false, "the model puts “cocktail” before the flavours"),
        (Miss(dole, .name, run: 3), false, "the model puts “cocktail” before the flavours"),
        (Miss(doritos, .name, run: 2), false, "“Tortilla Chips” is on the package, but isn’t the name"),
        (Miss(justSoup, .name, run: 1), true, "the model reads “Family Recipe”, a claim on the package"),
        (Miss(justSoup, .name, run: 2), true, "the model reads “Family Recipe”, a claim on the package"),
        (Miss(justSoup, .name, run: 3), true, "the model reads “Family Recipe”, a claim on the package"),
        (Miss(justSoup, .brand, run: 1), true, "the model reads “Family Recipe”, a claim on the package"),
        (Miss(justSoup, .brand, run: 2), true, "the model reads “Family Recipe”, a claim on the package"),
        (Miss(justSoup, .brand, run: 3), true, "the model reads “Family Recipe”, a claim on the package"),
        (Miss(oldElPaso, .name, run: 1), true, "the model reads “Doritos”, not on the package, and drops words"),
        (Miss(oldElPaso, .name, run: 2), true, "the model reads “Doritos”, not on the package, and drops words"),
        (Miss(oldElPaso, .name, run: 3), true, "the model reads “Doritos”, not on the package, and drops words"),
        (Miss(oldElPaso, .brand, run: 1), true, "the logo reads as one word, “OLDELPASO”"),
        (Miss(oldElPaso, .brand, run: 2), true, "the logo reads as one word, “OLDELPASO”"),
        (Miss(oldElPaso, .brand, run: 3), true, "the logo reads as one word, “OLDELPASO”"),
    ]

    private static let fixtures = URL(filePath: #filePath)
        .deletingLastPathComponent() // HealthCoreTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // HealthCore
        .deletingLastPathComponent() // Packages
        .deletingLastPathComponent() // repository root
        .appending(path: "LabelScanningEvaluation/Fixtures")

    @Test func theRecordedRunsMissOnlyTheKnownFields() throws {
        let products = try FileManager.default
            .contentsOfDirectory(at: Self.fixtures, includingPropertiesForKeys: [.isDirectoryKey])
            .filter { try $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let known = Dictionary(uniqueKeysWithValues: Self.knownMisses.map { ($0.miss, $0) })
        var unseen = Set(known.keys)
        var report = ["Label scan replay"]
        var scores: [(baseline: FixtureScore, score: FixtureScore)] = []
        var unscoredFlags: [String] = []

        for product in products {
            let fixture = product.lastPathComponent
            guard FileManager.default.fileExists(atPath: product.appending(path: "recording.json").path) else {
                report.append("\(fixture): skipped, no recording.json")
                unseen = unseen.filter { $0.fixture != fixture }
                continue
            }
            let recording = try ScanRecording.load(product)
            let expected = try ExpectedValues.load(product)
            // The model's reading alone, then with the photos' text.
            let alone = recording.runs.map { run in run.reading.map { LabelDraftBuilder.build(from: $0) } }
            let drafts = recording.runs.map { run in
                run.reading.map { LabelDraftBuilder.build(from: $0, front: run.front, panel: run.panel) }
            }
            let baseline = FixtureScore(product: fixture, drafts: alone, expected: expected)
            let score = FixtureScore(product: fixture, drafts: drafts, expected: expected)
            scores.append((baseline, score))

            for (index, results) in score.runs.enumerated() {
                for (before, result) in zip(baseline.runs[index], results) {
                    let miss = Miss(fixture, result.field, run: index + 1)
                    let detail: Comment = "\(miss.description): \(result.detail), \(result.reasons)"
                    if before.correct {
                        #expect(result.correct, "Right without the photos’ text, wrong with it. \(detail)")
                    } else if case .nutrient = result.field {
                        #expect(result.correct || result.flagged, "A wrong nutrient value isn’t flagged. \(detail)")
                    }
                    // A corrected value says so. Any other flag on a right
                    // value is noise.
                    if result.correct {
                        #expect(result.reasons.allSatisfy { $0.isCorrection }, "A right value is flagged. \(detail)")
                    }
                    guard !result.correct else { continue }
                    if let entry = known[miss] {
                        unseen.remove(miss)
                        #expect(result.flagged == entry.flagged, "Flagged state differs from the list. \(detail)")
                    } else {
                        Issue.record("Not a known miss. \(detail)")
                    }
                }

                // Scoring skips a nutrient `expected.json` doesn't list, so a
                // value the photos' text adds for one is caught here.
                let before = Set(alone[index]?.label.nutrients.knownNutrients ?? [])
                for nutrient in drafts[index]?.label.nutrients.knownNutrients ?? []
                where !before.contains(nutrient) && expected.nutrients[nutrient.rawValue] == nil {
                    Issue.record("The photos’ text added a value the label doesn’t state. \(fixture), \(nutrient.rawValue), run \(index + 1)")
                }

                let right = results.filter(\.correct).count
                let flagged = results.filter { !$0.correct && $0.flagged }.count
                let unflagged = results.filter { !$0.correct && !$0.flagged }.count
                let flags = drafts[index]?.flags ?? []
                report.append(
                    "\(fixture) run \(index + 1): \(right)/\(results.count) right, \(flagged) wrong and flagged, "
                        + "\(unflagged) wrong and unflagged; flags: \(Self.byReason(flags.map(\.reason)))"
                )
                // Flags on fields `expected.json` has no value for.
                let scored = Set(results.map(\.field.key) + ["servingWeight"])
                unscoredFlags += flags.filter { !scored.contains($0.field.key) }.map {
                    "\(fixture) run \(index + 1): \($0.field.key), \(Self.kind($0.reason))"
                }
            }
        }

        #expect(!scores.isEmpty, "No fixture has a recording.json.")
        for miss in unseen {
            Issue.record("No longer a miss, so remove it from the list: \(miss.description)")
        }

        let total = scores.flatMap(\.score.fields).count
        func rightOnEveryRun(_ scores: [FixtureScore]) -> Int {
            scores.flatMap(\.fields).filter { $0.results.allSatisfy(\.correct) }.count
        }
        let results = scores.flatMap(\.score.runs).flatMap { $0 }
        report += [
            "Right on every run, with the photos’ text: \(rightOnEveryRun(scores.map(\.score)))/\(total)",
            "Right on every run, without it: \(rightOnEveryRun(scores.map(\.baseline)))/\(total)",
            "Flags by reason: \(Self.byReason(results.flatMap(\.reasons)))",
            "Flags on right values: \(Self.byReason(results.filter(\.correct).flatMap(\.reasons)))",
            "Flags on wrong values: \(Self.byReason(results.filter { !$0.correct }.flatMap(\.reasons)))",
            "Flags on fields not scored: \(unscoredFlags.isEmpty ? "none" : unscoredFlags.joined(separator: "; "))",
        ]
        print(report.joined(separator: "\n"))
    }

    /// A flag reason's name, without its values.
    private static func kind(_ reason: LabelFlag.Reason) -> String {
        String(String(describing: reason).prefix { $0 != "(" })
    }

    private static func byReason(_ reasons: [LabelFlag.Reason]) -> String {
        let counts = Dictionary(grouping: reasons, by: kind).mapValues(\.count)
        guard !counts.isEmpty else { return "none" }
        return counts.keys.sorted().map { "\($0) \(counts[$0]!)" }.joined(separator: ", ") + " (total \(reasons.count))"
    }
}

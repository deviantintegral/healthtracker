import Foundation
import HealthCore
import LabelScanning
import Testing

/// Measures header suggestions with the real on-device model. Needs Apple
/// Intelligence, so it only runs when asked:
///
///     LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter MenuHeaderEvaluation
///
/// It reports the score and doesn't fail on a wrong answer: the preview
/// marks every suggestion as a guess that the user can change.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["LABEL_SCANNING_EVALUATION"] == "1", "Set LABEL_SCANNING_EVALUATION=1 to run"))
struct MenuHeaderEvaluationTests {
    /// Awkward headers, their cells and the right answer (`nil` for none).
    static let cases: [(header: String, samples: [String], expected: Nutrient?)] = [
        ("Roughage (g)", ["3", "5", "0"], .dietaryFiber),
        ("Salt (Na) mg", ["890", "1240", "55"], .sodium),
        ("Energy value", ["540", "310", "95"], .energy),
        ("Glucides nets", ["45", "12", "3"], .totalCarbohydrate),
        ("Lipides", ["22", "9", "0"], .totalFat),
        ("Of which saturates", ["8", "2.5", "0"], .saturatedFat),
        ("Muscle Fuel (g)", ["31", "18", "4"], nil),
        ("Vit. C (mg)", ["12", "0", "60"], .vitaminC),
        ("Smart Pts", ["7", "12", "3"], nil),
        ("Contains Nuts", ["Yes", "", "Yes"], nil),
        ("% Daily Value", ["25", "40", "8"], nil),
        ("Price", ["4.99", "7.49", "2.29"], nil),
        ("Pieces", ["6", "10", "20"], nil),
    ]

    @Test(.timeLimit(.minutes(5)))
    func headerSuggestions() async throws {
        let model = ScanModel.onDevice()
        try #require(model.availability == .available, "The on-device model isn't available: \(model.availability)")
        let reader = try #require(model.menuHeaderReader)

        let questions = Self.cases.map { MenuHeaderQuestion(header: $0.header, samples: $0.samples) }
        let suggestions = try await reader.suggestions(for: questions)

        var right = 0
        var report = ["| Header | Expected | Suggested | Result |", "| --- | --- | --- | --- |"]
        for (header, _, expected) in Self.cases {
            let suggested = suggestions[header]
            if suggested == expected { right += 1 }
            report.append(
                "| \(header) | \(expected?.rawValue ?? "none") | \(suggested?.rawValue ?? "none") | \(suggested == expected ? "✓" : "✗") |"
            )
        }
        report.append("")
        report.append("Menu header suggestions: \(right)/\(Self.cases.count) right.")
        let text = report.joined(separator: "\n")
        Attachment.record(text, named: "menu-header-report.md")
        print(text)
    }
}

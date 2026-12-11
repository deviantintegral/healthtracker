import Foundation
import FoundationModels
import LabelScanning
import Testing

/// A failed read explains itself in plain words, never with the system's
/// own error text (rules 6 and 8 in docs/ui-text.md).
struct ScanFailureTests {
    @Test func knownErrorsMapToTheirReason() {
        let raw = "raw system text"
        #expect(ScanFailureReason(LanguageModelError.contextSizeExceeded(.init(contextSize: 4096, tokenCount: 5000, debugDescription: raw))) == .tooMuchText)
        #expect(ScanFailureReason(LanguageModelError.guardrailViolation(.init(debugDescription: raw))) == .declined)
        #expect(ScanFailureReason(LanguageModelError.refusal(.init(explanation: raw, debugDescription: raw))) == .declined)
        #expect(ScanFailureReason(LanguageModelError.rateLimited(.init(resetDate: nil, debugDescription: raw))) == .busy)
        #expect(ScanFailureReason(LanguageModelError.unsupportedLanguageOrLocale(.init(languageCode: "xx", debugDescription: raw))) == .unsupportedLanguage)
        #expect(ScanFailureReason(LanguageModelError.timeout(.init(debugDescription: raw))) == .other)
        #expect(ScanFailureReason(URLError(.notConnectedToInternet)) == .offline)
        #expect(ScanFailureReason(URLError(.badServerResponse)) == .other)
        #expect(ScanFailureReason(CocoaError(.fileReadUnknown)) == .other)
    }

    @Test func failedScansShowAPlainMessage() async {
        let label = LabelScanner(
            models: [ScanModel(tier: .onDevice, availability: .available, reader: LabelScannerTests.FailingReader())],
            pageReader: LabelScannerTests.StubPages()
        )
        guard case .failed(let labelMessage) = await label.scan(front: LabelScannerTests.photo, panel: nil) else {
            Issue.record("Expected failed")
            return
        }
        #expect(labelMessage == ScanFailureReason.other.labelMessage)

        let recipe = RecipeScanner(
            models: [ScanModel(
                tier: .onDevice, availability: .available,
                reader: LabelScannerTests.FailingReader(), recipeReader: RecipeScannerTests.FailingReader()
            )],
            pageReader: RecipeScannerTests.StubPages()
        )
        guard case .failed(let recipeMessage) = await recipe.read(pageText: "Ingredients\n2 eggs").outcome else {
            Issue.record("Expected failed")
            return
        }
        #expect(recipeMessage == ScanFailureReason.other.recipeMessage)
    }
}

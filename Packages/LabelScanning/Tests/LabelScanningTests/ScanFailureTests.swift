import Foundation
import FoundationModels
import LabelScanning
import Testing

/// A failed read explains itself in plain words, never with the system's
/// own error text (rules 6 and 8 in docs/ui-text.md).
struct ScanFailureTests {
    private static let context = LanguageModelSession.GenerationError.Context(debugDescription: "raw system text")

    @Test func knownErrorsMapToTheirReason() {
        typealias GenerationError = LanguageModelSession.GenerationError
        #expect(ScanFailureReason(GenerationError.exceededContextWindowSize(Self.context)) == .tooMuchText)
        #expect(ScanFailureReason(GenerationError.guardrailViolation(Self.context)) == .declined)
        #expect(ScanFailureReason(GenerationError.rateLimited(Self.context)) == .busy)
        #expect(ScanFailureReason(GenerationError.concurrentRequests(Self.context)) == .busy)
        #expect(ScanFailureReason(GenerationError.unsupportedLanguageOrLocale(Self.context)) == .unsupportedLanguage)
        #expect(ScanFailureReason(GenerationError.decodingFailure(Self.context)) == .other)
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

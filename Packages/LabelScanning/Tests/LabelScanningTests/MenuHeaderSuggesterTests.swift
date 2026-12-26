import HealthCore
import LabelScanning
import Testing

/// Header suggestions for restaurant menu import with stubbed models, so
/// they run on CI, which has no Apple Intelligence.
struct MenuHeaderSuggesterTests {
    struct ThrowingReader: MenuHeaderReader {
        struct Refused: Error {}
        func suggestions(for questions: [MenuHeaderQuestion]) async throws -> [String: Nutrient] { throw Refused() }
    }

    struct UncalledReader: MenuHeaderReader {
        func suggestions(for questions: [MenuHeaderQuestion]) async throws -> [String: Nutrient] {
            Issue.record("The model isn't asked")
            return [:]
        }
    }

    private func suggester(_ availability: ModelAvailability, _ reader: any MenuHeaderReader) -> MenuHeaderSuggester {
        MenuHeaderSuggester(models: [ScanModel(
            tier: .onDevice, availability: availability,
            reader: RecipeScannerTests.UnusedLabelReader(), menuHeaderReader: reader
        )])
    }

    private let questions = [
        MenuHeaderQuestion(header: "Roughage (g)", samples: ["3", "5", "0", "12"]),
        MenuHeaderQuestion(header: "Smart Pts", samples: ["7"]),
    ]

    @Test func suggestionsAreKeyedByHeaderAndUnknownHeadersAreAbsent() async {
        let result = await suggester(.available, StubMenuHeaderReader()).suggest(for: questions)
        #expect(result == .suggestions(["Roughage (g)": .dietaryFiber]))
        #expect(questions[0].samples == ["3", "5", "0"])
    }

    @Test func noQuestionsMeansNoModelCall() async {
        #expect(await suggester(.available, UncalledReader()).suggest(for: []) == .suggestions([:]))
    }

    @Test func anUnavailableModelSaysWhy() async {
        let result = await suggester(.unavailable(.appleIntelligenceNotEnabled), UncalledReader()).suggest(for: questions)
        #expect(result == .unavailable(.appleIntelligenceNotEnabled))
    }

    @Test func aModelErrorGivesNoSuggestions() async {
        #expect(await suggester(.available, ThrowingReader()).suggest(for: questions) == .suggestions([:]))
    }
}

import Foundation
import HealthCore
import Testing
@testable import LabelScanning

/// The recipe name suggestion's decisions with stubbed models: the real
/// model needs Apple Intelligence, which CI and the Mac VMs don't have.
struct RecipeNamerTests {
    /// Records the foods it was asked about and answers after `delay`.
    final class StubSuggester: RecipeNameSuggester, @unchecked Sendable {
        let answer: String?
        let delay: Duration
        let fails: Bool
        private let lock = NSLock()
        private var _asked: [[String]] = []

        init(answer: String?, delay: Duration = .zero, fails: Bool = false) {
            self.answer = answer
            self.delay = delay
            self.fails = fails
        }

        var asked: [[String]] { lock.withLock { _asked } }

        struct Refused: Error {}

        func suggestName(for foods: [String]) async throws -> String? {
            lock.withLock { _asked.append(foods) }
            if delay > .zero { try await Task.sleep(for: delay) }
            if fails { throw Refused() }
            return answer
        }
    }

    struct UnusedLabelReader: LabelReader {
        func read(_ input: LabelReaderInput) async throws -> LabelReading {
            Issue.record("The label reader isn't used for names")
            return LabelReading(scanned: ScannedLabel(), strategy: .textOnly)
        }
    }

    private func model(_ suggester: StubSuggester, tier: ModelTier = .onDevice, availability: ModelAvailability = .available) -> ScanModel {
        ScanModel(tier: tier, availability: availability, reader: UnusedLabelReader(), recipeNameSuggester: suggester)
    }

    @Test func theAnswerIsCleanedAndTheFoodsDeduplicated() async {
        let stub = StubSuggester(answer: "\"Peanut Butter Toast.\"\nEnjoy!")
        let name = await RecipeNamer.suggestName(for: ["Bread", " bread ", "Peanut butter"], models: [model(stub)])
        #expect(name == "Peanut Butter Toast")
        #expect(stub.asked == [["Bread", "Peanut butter"]])
    }

    @Test func noFoodsOrNoAvailableOnDeviceModelAsksNothing() async {
        let unavailable = StubSuggester(answer: "Toast")
        #expect(await RecipeNamer.suggestName(for: ["Bread"], models: [model(unavailable, availability: .unavailable(.appleIntelligenceNotEnabled))]) == nil)
        #expect(unavailable.asked.isEmpty)

        // Private Cloud Compute never names recipes, even when it has a
        // suggester and is available.
        let cloud = StubSuggester(answer: "Toast")
        #expect(await RecipeNamer.suggestName(for: ["Bread"], models: [model(cloud, tier: .privateCloudCompute)]) == nil)
        #expect(cloud.asked.isEmpty)

        let empty = StubSuggester(answer: "Toast")
        #expect(await RecipeNamer.suggestName(for: [" ", ""], models: [model(empty)]) == nil)
        #expect(empty.asked.isEmpty)
    }

    @Test func failuresTimeoutsAndUnusableAnswersGiveNoName() async {
        #expect(await RecipeNamer.suggestName(for: ["Bread"], models: [model(StubSuggester(answer: nil, fails: true))]) == nil)
        #expect(await RecipeNamer.suggestName(for: ["Bread"], models: [model(StubSuggester(answer: String(repeating: "a", count: 61)))]) == nil)
        let slow = StubSuggester(answer: "Toast", delay: .seconds(10))
        let start = ContinuousClock.now
        #expect(await RecipeNamer.suggestName(for: ["Bread"], models: [model(slow)], timeout: .milliseconds(100)) == nil)
        #expect(ContinuousClock.now - start < .seconds(5))
    }
}

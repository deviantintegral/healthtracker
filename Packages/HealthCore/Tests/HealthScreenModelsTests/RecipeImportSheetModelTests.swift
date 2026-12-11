import Foundation
import Observation
import Testing

@testable import HealthScreenModels

private enum TestFailure: RecipeImportRetryable, Equatable {
    case network
    case noRecipe

    var offersRetry: Bool { self == .network }
}

/// Stands in for the app's import work: each call waits until the test
/// finishes it, and ignores cancellation, as a slow real import might.
@MainActor
private final class FakeImporter {
    private(set) var requests: [RecipeImportRequest<String>] = []
    private var waiting: [CheckedContinuation<Result<String, TestFailure>, Never>] = []

    var calls: Int { requests.count }

    func importer() -> @MainActor (RecipeImportRequest<String>) async throws(TestFailure) -> String {
        { [self] (request) async throws(TestFailure) -> String in
            requests.append(request)
            let outcome = await withCheckedContinuation { waiting.append($0) }
            return try outcome.get()
        }
    }

    /// Finishes the oldest import that hasn't finished.
    func finish(_ outcome: Result<String, TestFailure>) {
        waiting.removeFirst().resume(returning: outcome)
    }
}

private typealias Model = RecipeImportSheetModel<String, String, TestFailure>

/// Lets the model's task run to its next suspension or end.
@MainActor
private func settle() async {
    for _ in 0..<10 { await Task.yield() }
}

@MainActor
struct RecipeImportSheetModelTests {
    private let fake = FakeImporter()

    private func model() -> Model { Model() }

    @Test func linkRulesFollowTheParsedLink() {
        let model = model()
        #expect(!model.canImportLink)
        #expect(!model.showsInvalidLinkFooter)

        model.link = "ftp://example.com/soup"
        #expect(!model.canImportLink)
        #expect(model.showsInvalidLinkFooter)

        model.link = "example.com/soup"
        #expect(model.canImportLink)
        #expect(!model.showsInvalidLinkFooter)

        // An invalid link never starts an import.
        model.link = "not a link"
        model.importLink(using: fake.importer())
        #expect(model.phase == .input)
        #expect(fake.calls == 0)
    }

    @Test func droppedTextFillsTheLinkOnlyWhenItIsALink() {
        let model = model()
        model.link = "keep"
        #expect(!model.receiveText("just some words"))
        #expect(model.link == "keep")
        #expect(model.receiveText("  https://example.com/soup\n"))
        #expect(model.link == "https://example.com/soup")
    }

    @Test func photosAreAddedRemovedByIdAndFlagUnreadableOnes() {
        let model = model()
        #expect(!model.canReadPhotos)
        model.readPhotos(using: fake.importer())
        #expect(fake.calls == 0)

        model.addPhotos(["a", "b", "c"], chosen: 4)
        #expect(model.unreadablePhotos)
        #expect(model.canReadPhotos)

        // The camera passes no count, which leaves the flag alone.
        model.addPhotos(["d"])
        #expect(model.unreadablePhotos)
        model.addPhotos(["e"], chosen: 1)
        #expect(!model.unreadablePhotos)

        let second = model.photos[1].id
        model.removePhoto(id: second)
        #expect(model.photos.map(\.image) == ["a", "c", "d", "e"])
        // Duplicates of the same image keep separate identities.
        model.addPhotos(["a"])
        #expect(Set(model.photos.map(\.id)).count == model.photos.count)
    }

    @Test func importingALinkReadsThenHandsOverToTheEditor() async {
        let model = model()
        model.link = "example.com/soup"
        model.importLink(using: fake.importer())
        #expect(model.phase == .reading)
        await settle()
        #expect(fake.requests == [.link("example.com/soup")])
        fake.finish(.success("soup"))
        await settle()
        #expect(model.phase == .editing("soup"))
    }

    @Test func readingPhotosSendsThemInOrder() async {
        let model = model()
        model.addPhotos(["p1", "p2"])
        model.readPhotos(using: fake.importer())
        await settle()
        #expect(fake.requests == [.photos(["p1", "p2"])])
        fake.finish(.success("soup"))
        await settle()
        #expect(model.phase == .editing("soup"))
    }

    @Test func tryAgainIsOfferedOnlyForAFailureARepeatCanFix() async {
        let model = model()
        model.link = "example.com/soup"
        #expect(!model.canTryAgain)

        model.importLink(using: fake.importer())
        await settle()
        fake.finish(.failure(.network))
        await settle()
        #expect(model.phase == .failed(.network))
        #expect(model.canTryAgain)

        model.tryAgain(using: fake.importer())
        #expect(model.phase == .reading)
        await settle()
        #expect(fake.requests == [.link("example.com/soup"), .link("example.com/soup")])
        fake.finish(.failure(.noRecipe))
        await settle()
        #expect(model.phase == .failed(.noRecipe))
        #expect(!model.canTryAgain)
        model.tryAgain(using: fake.importer())
        #expect(model.phase == .failed(.noRecipe))
        #expect(fake.calls == 2)
    }

    @Test func startingAnEmptyRecipeIsOnlyOfferedAfterAFailure() async {
        let model = model()
        model.startEmptyRecipe()
        #expect(model.phase == .input)

        model.link = "example.com/soup"
        model.importLink(using: fake.importer())
        await settle()
        fake.finish(.failure(.noRecipe))
        await settle()
        model.startEmptyRecipe()
        #expect(model.phase == .editing(nil))
    }

    @Test func cancellingWhileReadingDropsALateResultAndFailure() async {
        let model = model()
        model.link = "example.com/soup"
        model.importLink(using: fake.importer())
        await settle()
        model.cancel()
        #expect(model.phase == .input)

        // The import ignored cancellation and finishes anyway.
        fake.finish(.success("late"))
        await settle()
        #expect(model.phase == .input)

        model.importLink(using: fake.importer())
        await settle()
        model.cancel()
        fake.finish(.failure(.network))
        await settle()
        #expect(model.phase == .input)
    }

    @Test func aNewRunDropsTheResultOfTheOneItReplaced() async {
        let model = model()
        model.link = "example.com/soup"
        model.importLink(using: fake.importer())
        await settle()
        model.importLink(using: fake.importer())
        await settle()
        #expect(fake.calls == 2)

        fake.finish(.success("first"))
        await settle()
        #expect(model.phase == .reading)
        fake.finish(.success("second"))
        await settle()
        #expect(model.phase == .editing("second"))
    }

    @Test func cancelOutsideReadingLeavesThePhaseAlone() async {
        let model = model()
        model.link = "example.com/soup"
        model.importLink(using: fake.importer())
        await settle()
        fake.finish(.failure(.network))
        await settle()
        model.cancel()
        #expect(model.phase == .failed(.network))
    }

    @Test func viewsAreToldWhenThePhaseChanges() {
        let model = model()
        let changed = Flag()
        withObservationTracking {
            _ = model.phase
        } onChange: {
            changed.value = true
        }
        model.link = "example.com/soup"
        #expect(!changed.value)
        model.importLink(using: fake.importer())
        #expect(changed.value)
    }
}

private final class Flag: @unchecked Sendable {
    var value = false
}

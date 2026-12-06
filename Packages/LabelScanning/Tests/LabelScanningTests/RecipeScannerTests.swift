import CoreGraphics
import Foundation
import HealthCore
import LabelScanning
import Testing

/// The recipe import pipeline with stubbed OCR and model, so it runs on CI,
/// which has no Apple Intelligence.
struct RecipeScannerTests {
    /// Each photo is a cookbook page: ingredients, then the method.
    struct StubPages: PageReading {
        func read(_ image: CGImage) async throws -> RecognizedPage {
            image.width == 8
                ? RecognizedPage(transcript: "Pancakes\nServes 4\nIngredients\n1 cup flour\n1 egg")
                : RecognizedPage(transcript: "Method\nWhisk everything.\nCook.")
        }
    }

    struct StubReader: RecipeReader {
        func read(_ input: RecipeReaderInput) async throws -> RecipeReading {
            // The model gets the OCR text alongside the photos.
            #expect(input.text.contains("1 cup flour"))
            #expect(input.photos.count == 2)
            return RecipeReading(
                recipe: ImportedRecipe(name: "Pancakes", yield: "Serves 4", ingredients: [.init("1 cup flour"), .init("1 egg", isUncertain: true)]),
                strategy: .guidedWithImages
            )
        }
    }

    struct FailingReader: RecipeReader {
        struct Refused: Error {}
        func read(_ input: RecipeReaderInput) async throws -> RecipeReading { throw Refused() }
    }

    struct UnusedLabelReader: LabelReader {
        func read(_ input: LabelReaderInput) async throws -> LabelReading {
            Issue.record("The label reader isn't used for recipes")
            return LabelReading(scanned: ScannedLabel(), strategy: .textOnly)
        }
    }

    static func photo(width: Int) -> LabelPhoto {
        let context = CGContext(
            data: nil, width: width, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return LabelPhoto(context.makeImage()!)
    }

    private func scanner(_ availability: ModelAvailability, _ reader: any RecipeReader) -> RecipeScanner {
        RecipeScanner(
            models: [ScanModel(tier: .onDevice, availability: availability, reader: UnusedLabelReader(), recipeReader: reader)],
            pageReader: StubPages()
        )
    }

    @Test func photosGiveADraftAndTheirJoinedText() async {
        let scan = await scanner(.available, StubReader()).scan(photos: [Self.photo(width: 8), Self.photo(width: 9)])
        #expect(scan.text == "Pancakes\nServes 4\nIngredients\n1 cup flour\n1 egg\n\nMethod\nWhisk everything.\nCook.")
        guard case .draft(let recipe, let tier, let strategy) = scan.outcome else {
            Issue.record("Expected a draft")
            return
        }
        #expect(tier == .onDevice)
        #expect(strategy == .guidedWithImages)
        #expect(recipe.name == "Pancakes")
        #expect(recipe.servings == 4)
        #expect(recipe.ingredients.map(\.isUncertain) == [false, true])
        // The app splits the method out of the text, without the model.
        #expect(RecipeMethodSplitter.method(in: scan.text) == "Whisk everything.\nCook.")
    }

    @Test func anUnavailableModelStillReturnsTheText() async {
        let scan = await scanner(.unavailable(.appleIntelligenceNotEnabled), StubReader()).scan(photos: [Self.photo(width: 8)])
        guard case .unavailable(let reason) = scan.outcome else {
            Issue.record("Expected unavailable")
            return
        }
        #expect(reason == .appleIntelligenceNotEnabled)
        #expect(scan.text.contains("1 cup flour"))
        // Models without a recipe reader don't count.
        let labelOnly = RecipeScanner(models: [ScanModel(tier: .onDevice, availability: .available, reader: UnusedLabelReader())], pageReader: StubPages())
        guard case .unavailable(.other) = await labelOnly.read(pageText: "Ingredients\n1 egg").outcome else {
            Issue.record("Expected unavailable")
            return
        }
    }

    @Test func aFailedModelStillReturnsThePageText() async {
        let scan = await scanner(.available, FailingReader()).read(pageText: "Ingredients\n2 eggs")
        guard case .failed(let message) = scan.outcome else {
            Issue.record("Expected a failure")
            return
        }
        #expect(!message.isEmpty)
        #expect(scan.text == "Ingredients\n2 eggs")
    }

    @Test func pageWithoutTextNeverReachesTheModel() async {
        // StubReader would record issues if it were called with empty text.
        let scan = await scanner(.available, StubReader()).read(pageText: "  \n ")
        guard case .failed = scan.outcome else {
            Issue.record("Expected a failure without calling the model")
            return
        }
    }
}

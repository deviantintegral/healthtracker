import CoreGraphics
import FoundationModels
import HealthCore

/// The structure the model fills in for a recipe. Only what the model must
/// read: the method is split out of the text without it, and HealthCore
/// parses and matches the lines.
@Generable(description: "A recipe's title, yield and ingredient list, copied from a cookbook page or web page")
struct GeneratedRecipe {
    @Guide(description: "The recipe's title as written. Empty if not visible.")
    var title: String
    @Guide(description: "How much the recipe makes, as written, for example \"Serves 4\" or \"Makes 12 cookies\". Empty if not given.")
    var yield: String
    @Guide(description: "Every ingredient line, top to bottom, copied exactly as written with its quantity and unit, for example \"2 cups all-purpose flour, sifted\". No section headers and no method steps.")
    var ingredients: [String]
    @Guide(description: "Ingredient lines from the list above that you couldn't read clearly, copied the same way. Empty if every line was clear.")
    var uncertainIngredients: [String]

    /// Lines listed only as uncertain are kept (flagged), not dropped.
    var recipe: ImportedRecipe {
        func trimmed(_ lines: [String]) -> [String] {
            lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        let lines = trimmed(ingredients)
        let uncertain = trimmed(uncertainIngredients)
        let uncertainOnly = uncertain.filter { !lines.contains($0) }
        let uncertainSet = Set(uncertain)
        return ImportedRecipe(
            name: title,
            yield: yield,
            ingredients: lines.map { ImportedRecipe.Line($0, isUncertain: uncertainSet.contains($0)) }
                + uncertainOnly.map { ImportedRecipe.Line($0, isUncertain: true) }
        )
    }
}

/// Reads a recipe with a Foundation Models language model: the on-device
/// `SystemLanguageModel`, or any other `LanguageModel` the app supplies.
/// Like the label reader it tries one structured request with the photos
/// attached, then transcribes the photos and reads the transcription, and
/// sends text only when no photo fits the context.
public struct FoundationModelRecipeReader<Model: LanguageModel>: RecipeReader {
    private let model: Model
    private let contextSize: Int
    private let tokenCount: (@Sendable (Prompt) async throws -> Int)?

    /// Longest sides to try for the photos, largest first.
    static var imageSides: [Int] { [1024, 768, 512] }

    public init(model: Model, contextSize: Int, tokenCount: (@Sendable (Prompt) async throws -> Int)?) {
        self.model = model
        self.contextSize = contextSize
        self.tokenCount = tokenCount
    }

    static var instructions: String {
        """
        You read recipes from cookbook photos and web pages. \
        Copy the title, the yield and every ingredient line exactly as written, with their quantities and units. \
        Never invent, convert or estimate quantities. \
        Skip section headers, the method, notes, nutrition information and comments. \
        Text from OCR or the page is provided; prefer it when a photo is hard to read, and report lines you are unsure of.
        """
    }

    public func read(_ input: RecipeReaderInput) async throws -> RecipeReading {
        let side = await imageSide(for: input)
        let photos = side.map { side in input.photos.map { LabelImage.downscaled($0.image, longestSide: side) } } ?? []
        let text = input.text.isEmpty ? "" : "Text:\n\(input.text)"

        if !photos.isEmpty {
            do {
                // As with labels, whether guided generation accepts image
                // attachments is unverified; if it throws, the two-step
                // path runs.
                let session = LanguageModelSession(model: model, instructions: Self.instructions)
                let response = try await session.respond(generating: GeneratedRecipe.self) {
                    "Read this recipe. \(text)"
                    for photo in photos { Attachment(photo).label("recipe page") }
                }
                return RecipeReading(recipe: response.content.recipe, strategy: .guidedWithImages)
            } catch {
                let transcriber = LanguageModelSession(model: model, instructions: "You transcribe recipe pages exactly as written.")
                let transcript = try await transcriber.respond {
                    "Transcribe the recipe's title, yield and whole ingredient list, line by line with quantities and units."
                    for photo in photos { Attachment(photo).label("recipe page") }
                }.content
                let session = LanguageModelSession(model: model, instructions: Self.instructions)
                let response = try await session.respond(generating: GeneratedRecipe.self) {
                    "Read this recipe from its transcription.\nTranscription:\n\(transcript)\n\(text)"
                }
                return RecipeReading(recipe: response.content.recipe, strategy: .transcribeThenGenerate)
            }
        }

        guard !input.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw NothingToReadError() }
        let session = LanguageModelSession(model: model, instructions: Self.instructions)
        let response = try await session.respond(generating: GeneratedRecipe.self) {
            "Read this recipe. \(text)"
        }
        return RecipeReading(recipe: response.content.recipe, strategy: .textOnly)
    }

    /// The largest photo size whose prompt fits the context, keeping
    /// `PromptBudget.reservedTokens` free; `nil` for text only. When
    /// counting fails, the smallest size is used.
    private func imageSide(for input: RecipeReaderInput) async -> Int? {
        guard !input.photos.isEmpty else { return nil }
        guard let tokenCount else { return Self.imageSides.first }
        let limit = contextSize - PromptBudget.reservedTokens
        for side in Self.imageSides {
            let photos = input.photos.map { LabelImage.downscaled($0.image, longestSide: side) }
            let prompt = Prompt {
                input.text
                for photo in photos { Attachment(photo) }
            }
            do {
                if try await tokenCount(prompt) <= limit { return side }
            } catch {
                return Self.imageSides.last
            }
        }
        return nil
    }
}

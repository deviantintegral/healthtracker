import CoreGraphics
import Foundation
import HealthCore

/// Everything a model gets for one recipe import: photos (none for a web
/// page) and the text to read, already trimmed to what the model needs
/// (`RecipePageText.modelText`).
public struct RecipeReaderInput: Sendable {
    public var photos: [LabelPhoto]
    public var text: String

    public init(photos: [LabelPhoto] = [], text: String) {
        self.photos = photos
        self.text = text
    }
}

public struct RecipeReading: Sendable {
    /// The title, yield and ingredient lines as written. The method and
    /// source are added by the app, without the model.
    public var recipe: ImportedRecipe
    public var strategy: ReadingStrategy

    public init(recipe: ImportedRecipe, strategy: ReadingStrategy) {
        self.recipe = recipe
        self.strategy = strategy
    }
}

/// Reads a recipe's title, yield and ingredient lines. The seam between the
/// import pipeline and a language model: tests and UI tests use stubs.
public protocol RecipeReader: Sendable {
    func read(_ input: RecipeReaderInput) async throws -> RecipeReading
}

/// A reader had nothing to read: no text, and no photo it could attach.
/// Asking the model anyway would invent a recipe.
public struct NothingToReadError: Error, LocalizedError {
    public init() {}
    public var errorDescription: String? { String(localized: "There was no recipe text to read.") }
}

/// What a recipe import got from the model, with the text it read: the
/// joined OCR text of the photos, or the page's text. The text comes back
/// in every outcome, so the app can split out the method and, when the
/// model couldn't run, read ingredient lines without it.
public struct RecipeScan: Sendable {
    public enum Outcome: Sendable {
        case draft(ImportedRecipe, tier: ModelTier, strategy: ReadingStrategy)
        /// No model can run; the app falls back to the text.
        case unavailable(ScanUnavailableReason)
        /// Every model failed; the message is for the editor's notice.
        case failed(String)
    }

    public var outcome: Outcome
    public var text: String
}

/// The recipe import pipeline: OCR for photos, model selection (shared with
/// label scanning), then the model. Never saves anything, and never uses
/// the network: web pages are downloaded by the app.
public struct RecipeScanner: Sendable {
    private let models: [ScanModel]
    private let pageReader: any PageReading

    /// - Parameter models: the on-device model, plus Private Cloud Compute
    ///   when the app was built with it. Models without a recipe reader
    ///   are skipped.
    public init(models: [ScanModel], pageReader: any PageReading = DocumentReader()) {
        self.models = models.filter { $0.recipeReader != nil }
        self.pageReader = pageReader
    }

    /// Reads photos of a recipe (for example a cookbook's facing pages).
    /// Their OCR text is joined in the order given.
    public func scan(photos: [LabelPhoto]) async -> RecipeScan {
        var pages: [String] = []
        for photo in photos {
            let page = (try? await pageReader.read(photo.image)) ?? RecognizedPage()
            if !page.transcript.isEmpty { pages.append(page.transcript) }
        }
        let text = pages.joined(separator: "\n\n")
        guard !photos.isEmpty else { return RecipeScan(outcome: .failed(String(localized: "No photos to read.")), text: text) }
        return await read(RecipeReaderInput(photos: photos, text: RecipePageText.modelText(text)), text: text)
    }

    /// Reads a web page's visible text (a page without a recipe block).
    public func read(pageText: String) async -> RecipeScan {
        await read(RecipeReaderInput(text: RecipePageText.modelText(pageText)), text: pageText)
    }

    private func read(_ input: RecipeReaderInput, text: String) async -> RecipeScan {
        if input.photos.isEmpty, input.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return RecipeScan(outcome: .failed(String(localized: "There was no recipe text to read.")), text: text)
        }
        let tiers: [ModelTier]
        switch ModelTierSelector.tiers(
            privateCloudCompute: models.first { $0.tier == .privateCloudCompute }?.availability,
            onDevice: models.first { $0.tier == .onDevice }?.availability ?? .unavailable(.other)
        ) {
        case .success(let selected): tiers = selected
        case .failure(let reason): return RecipeScan(outcome: .unavailable(reason), text: text)
        }

        var lastError: (any Error)?
        for tier in tiers {
            guard let reader = models.first(where: { $0.tier == tier })?.recipeReader else { continue }
            do {
                let reading = try await reader.read(input)
                return RecipeScan(outcome: .draft(reading.recipe, tier: tier, strategy: reading.strategy), text: text)
            } catch {
                lastError = error
            }
        }
        let message = lastError.map { String(localized: "The recipe couldn't be read: \($0.localizedDescription)") }
            ?? String(localized: "The recipe couldn't be read.")
        return RecipeScan(outcome: .failed(message), text: text)
    }
}

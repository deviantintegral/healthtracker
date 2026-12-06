import CoreGraphics
import Foundation
import HealthCore

/// A photo handed to the scanner. `CGImage` is immutable, so sharing one
/// across tasks is safe.
public struct LabelPhoto: @unchecked Sendable {
    public let image: CGImage

    public init(_ image: CGImage) {
        self.image = image
    }
}

/// Reads text from a photo. `DocumentReader` is the real one; tests stub it.
public protocol PageReading: Sendable {
    func read(_ image: CGImage) async throws -> RecognizedPage
}

extension DocumentReader: PageReading {}

/// Everything a model gets for one scan.
public struct LabelReaderInput: Sendable {
    public var front: LabelPhoto?
    public var panel: LabelPhoto?
    public var frontText: RecognizedPage
    public var panelText: RecognizedPage
    /// The language the model gives the name, a bilingual brand and the
    /// basis in: the app's.
    public var language: ScanLanguage

    public init(
        front: LabelPhoto?, panel: LabelPhoto?,
        frontText: RecognizedPage = RecognizedPage(), panelText: RecognizedPage = RecognizedPage(),
        language: ScanLanguage = .english
    ) {
        self.front = front
        self.panel = panel
        self.frontText = frontText
        self.panelText = panelText
        self.language = language
    }
}

/// How the model was prompted.
public enum ReadingStrategy: String, Sendable {
    /// One structured request with the photos attached.
    case guidedWithImages
    /// The photos transcribed to text first, then a text-only structured
    /// request. Used when the first strategy fails.
    case transcribeThenGenerate
    /// No photos fitted the context; OCR text only.
    case textOnly
}

public struct LabelReading: Sendable {
    public var scanned: ScannedLabel
    public var strategy: ReadingStrategy

    public init(scanned: ScannedLabel, strategy: ReadingStrategy) {
        self.scanned = scanned
        self.strategy = strategy
    }
}

/// Turns photos and OCR text into a raw label reading. The seam between
/// the pipeline and a language model: tests and UI tests use stubs.
public protocol LabelReader: Sendable {
    func read(_ input: LabelReaderInput) async throws -> LabelReading
}

/// One model the scanner may use.
public struct ScanModel: Sendable {
    public var tier: ModelTier
    public var availability: ModelAvailability
    public var reader: any LabelReader
    /// Reads recipes for recipe import, with the same model. `nil` when
    /// this model doesn't import recipes.
    public var recipeReader: (any RecipeReader)?
    /// Suggests names for recipes made from meals. Only the on-device
    /// model has one (`RecipeNamer` uses no other tier). `nil` when this
    /// model doesn't name recipes.
    public var recipeNameSuggester: (any RecipeNameSuggester)?

    public init(
        tier: ModelTier,
        availability: ModelAvailability,
        reader: any LabelReader,
        recipeReader: (any RecipeReader)? = nil,
        recipeNameSuggester: (any RecipeNameSuggester)? = nil
    ) {
        self.tier = tier
        self.availability = availability
        self.reader = reader
        self.recipeReader = recipeReader
        self.recipeNameSuggester = recipeNameSuggester
    }
}

public enum ScanOutcome: Sendable {
    case draft(LabelDraft, tier: ModelTier, strategy: ReadingStrategy)
    /// No model can run; the user fills in the form from the photos.
    case unavailable(ScanUnavailableReason)
    /// Every model failed; the message is for the review form.
    case failed(String)
}

/// The scanning pipeline: OCR, model selection, the model, then
/// HealthCore's normalisation and checks. Never saves anything.
public struct LabelScanner: Sendable {
    private let models: [ScanModel]
    private let pageReader: any PageReading
    private let language: ScanLanguage

    /// - Parameters:
    ///   - models: the on-device model, plus Private Cloud Compute when the
    ///     app was built with it.
    ///   - pageReader: OCR; `DocumentReader` in `language` when nil.
    ///   - language: the app's language, which the model answers in and OCR
    ///     tries first.
    public init(models: [ScanModel], pageReader: (any PageReading)? = nil, language: ScanLanguage = .english) {
        self.models = models
        self.pageReader = pageReader ?? DocumentReader(language: language)
        self.language = language
    }

    public func scan(front: LabelPhoto?, panel: LabelPhoto?) async -> ScanOutcome {
        guard front != nil || panel != nil else { return .failed(String(localized: "No photos to scan.")) }

        let tiers: [ModelTier]
        switch ModelTierSelector.tiers(
            privateCloudCompute: models.first { $0.tier == .privateCloudCompute }?.availability,
            onDevice: models.first { $0.tier == .onDevice }?.availability ?? .unavailable(.other)
        ) {
        case .success(let selected): tiers = selected
        case .failure(let reason): return .unavailable(reason)
        }

        async let frontText = readText(front)
        async let panelText = readText(panel)
        let input = LabelReaderInput(front: front, panel: panel, frontText: await frontText, panelText: await panelText, language: language)

        var lastError: (any Error)?
        for tier in tiers {
            guard let model = models.first(where: { $0.tier == tier }) else { continue }
            do {
                let reading = try await model.reader.read(input)
                return .draft(LabelDraftBuilder.build(from: reading.scanned), tier: tier, strategy: reading.strategy)
            } catch {
                // A Private Cloud Compute quota or network error falls back
                // to the on-device model.
                lastError = error
            }
        }
        return .failed(lastError.map { String(localized: "The label couldn't be read: \($0.localizedDescription)") }
            ?? String(localized: "The label couldn't be read."))
    }

    /// OCR failures leave the text empty; the model still gets the photo.
    private func readText(_ photo: LabelPhoto?) async -> RecognizedPage {
        guard let photo else { return RecognizedPage() }
        return (try? await pageReader.read(photo.image)) ?? RecognizedPage()
    }
}

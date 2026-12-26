import CoreGraphics
import Foundation
import HealthCore
import os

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

    /// This reader's work for one scan, in stages, so the early ones can run
    /// before Read Label. Nil (the default) when it has none: `read(_:)`
    /// does everything.
    ///
    /// - Parameters:
    ///   - language: the scan's language, for a session made in advance.
    ///   - prewarm: whether to load the model now, while the user is still
    ///     taking photos.
    func preparation(language: ScanLanguage, prewarm: Bool) -> (any LabelReadPreparation)?
}

extension LabelReader {
    public func preparation(language: ScanLanguage, prewarm: Bool) -> (any LabelReadPreparation)? { nil }
}

/// A reader's work for one scan, split so the prompt budget can run as soon
/// as the photos and their OCR are known. Together the two stages send the
/// same prompt as the reader's `read(_:)`.
public protocol LabelReadPreparation: Sendable {
    /// The prompt-budget step: what to send for `input`.
    func plan(for input: LabelReaderInput) async -> PlannedPrompt
    /// Reads `input` with `planned`, from `plan(for:)` with the same input.
    func read(_ input: LabelReaderInput, planned: PlannedPrompt) async throws -> LabelReading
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
    /// Suggests nutrients for the column headers of a restaurant menu that
    /// the fixed rules don't recognise. `nil` when this model doesn't.
    public var menuHeaderReader: (any MenuHeaderReader)?

    public init(
        tier: ModelTier,
        availability: ModelAvailability,
        reader: any LabelReader,
        recipeReader: (any RecipeReader)? = nil,
        recipeNameSuggester: (any RecipeNameSuggester)? = nil,
        menuHeaderReader: (any MenuHeaderReader)? = nil
    ) {
        self.tier = tier
        self.availability = availability
        self.reader = reader
        self.recipeReader = recipeReader
        self.recipeNameSuggester = recipeNameSuggester
        self.menuHeaderReader = menuHeaderReader
    }
}

public enum ScanOutcome: Sendable {
    case draft(LabelDraft, tier: ModelTier, strategy: ReadingStrategy)
    /// No model can run; the user fills in the form from the photos.
    case unavailable(ScanUnavailableReason)
    /// Every model failed; the message is for the review form.
    case failed(String)
}

/// How long each stage of a scan took (plan 56), for the evaluation and
/// Instruments. Not shown in the app or stored.
public struct ScanTiming: Sendable {
    /// One model's attempt at reading the label.
    public struct ModelRequest: Sendable {
        public var tier: ModelTier
        /// How the model was prompted; nil when the attempt failed. A
        /// fallback's two requests show as `transcribeThenGenerate`.
        public var strategy: ReadingStrategy?
        public var duration: Duration
    }

    /// OCR of the photo in each slot; nil without one. A photo read before
    /// Read Label counts here too.
    public var frontOCR: Duration?
    public var panelOCR: Duration?
    /// Choosing what to send (`PromptBudget`); nil when the reader does it
    /// as part of its model request.
    public var promptBudget: Duration?
    public var modelRequests: [ModelRequest] = []
    /// HealthCore's normalisation and checks, against the OCR text too.
    public var draft: Duration?
    /// From preparing the scan (Scan Label opening) to Read Label.
    public var beforeReadLabel: Duration = .zero
    /// From Read Label to the outcome: what the user waits for.
    public var afterReadLabel: Duration = .zero

    /// The model requests' total time.
    public var model: Duration { modelRequests.reduce(.zero) { $0 + $1.duration } }
}

/// A scan's outcome, how long its stages took, and what it was made from,
/// for the evaluation.
public struct ScanReport: Sendable {
    public var outcome: ScanOutcome
    public var timing: ScanTiming
    /// The OCR text the models were given. Empty for a photo the scan has
    /// none of, and when it stopped before the models.
    public var frontText = RecognizedPage()
    public var panelText = RecognizedPage()
    /// The model's raw reading. Nil when there was none.
    public var reading: ScannedLabel?
}

/// The scanning pipeline: OCR, model selection, the model, then
/// HealthCore's normalisation and checks. Never saves anything.
///
/// Scan Label prepares a scan when it opens (`prepare()`), so OCR and the
/// prompt budget run while the user takes photos, then reads it at Read
/// Label (`scan(prepared:)`). Other scans read straight away
/// (`scan(front:panel:)`), through the same stages.
public struct LabelScanner: Sendable {
    let models: [ScanModel]
    let pageReader: any PageReading
    let language: ScanLanguage
    let signposts: ScanSignposts

    /// - Parameters:
    ///   - models: the on-device model, plus Private Cloud Compute when the
    ///     app was built with it.
    ///   - pageReader: OCR; `DocumentReader` in `language` when nil.
    ///   - language: the app's language, which the model answers in and OCR
    ///     tries first.
    ///   - signposter: marks each stage as an interval in Instruments. The
    ///     app passes its own subsystem's.
    public init(
        models: [ScanModel], pageReader: (any PageReading)? = nil, language: ScanLanguage = .english,
        signposter: OSSignposter? = nil
    ) {
        self.models = models
        self.pageReader = pageReader ?? DocumentReader(language: language)
        self.language = language
        signposts = ScanSignposts(signposter: signposter)
    }

    /// The models to try, in order, or why none can run.
    var tiers: Result<[ModelTier], ScanUnavailableReason> {
        ModelTierSelector.tiers(
            privateCloudCompute: models.first { $0.tier == .privateCloudCompute }?.availability,
            onDevice: models.first { $0.tier == .onDevice }?.availability ?? .unavailable(.other)
        )
    }

    /// Starts a scan before the photos are in: the on-device model is
    /// prewarmed now, and each photo is read as it's added
    /// (`PreparedLabelScan.update(front:panel:)`).
    public func prepare() -> PreparedLabelScan {
        PreparedLabelScan(scanner: self, prewarm: true)
    }

    /// Reads a label straight away.
    public func scan(front: LabelPhoto?, panel: LabelPhoto?) async -> ScanOutcome {
        let prepared = PreparedLabelScan(scanner: self, prewarm: false)
        prepared.update(front: front, panel: panel)
        return await scan(prepared: prepared).outcome
    }

    /// Read Label: reads the label from the photos in `prepared`, waiting
    /// for any of its early work that isn't finished. This scanner's models
    /// are tried, so a model that became available since the scan was
    /// prepared reads it too (without a preparation). Cancelling the
    /// calling task cancels the prepared scan.
    public func scan(prepared: PreparedLabelScan) async -> ScanReport {
        let clock = ContinuousClock()
        let readLabelAt = clock.now
        let interval = signposts.begin("Read Label")
        var timing = ScanTiming(beforeReadLabel: readLabelAt - prepared.preparedAt)
        var frontText = RecognizedPage()
        var panelText = RecognizedPage()
        func finish(_ outcome: ScanOutcome, reading: ScannedLabel? = nil) -> ScanReport {
            timing.afterReadLabel = clock.now - readLabelAt
            signposts.end("Read Label", interval)
            return ScanReport(outcome: outcome, timing: timing, frontText: frontText, panelText: panelText, reading: reading)
        }

        let (photos, early) = prepared.readLabel()
        guard !photos.isEmpty else { return finish(.failed(String(localized: "No photos to scan."))) }
        let tiers: [ModelTier]
        switch self.tiers {
        case .success(let selected): tiers = selected
        case .failure(let reason): return finish(.unavailable(reason))
        }
        guard let early else { return finish(.failed(ScanFailureReason.other.labelMessage)) }

        let ready = await withTaskCancellationHandler {
            await early.value
        } onCancel: {
            prepared.cancel()
        }
        timing.frontOCR = ready.frontOCR
        timing.panelOCR = ready.panelOCR
        timing.promptBudget = ready.promptBudget
        // Cancelled work never reaches the model.
        guard !ready.cancelled, !Task.isCancelled else { return finish(.failed(ScanFailureReason.other.labelMessage)) }

        frontText = ready.input.frontText
        panelText = ready.input.panelText

        var lastError: (any Error)?
        for tier in tiers {
            guard let model = models.first(where: { $0.tier == tier }) else { continue }
            let start = clock.now
            let modelInterval = signposts.begin("Model")
            do {
                let reading: LabelReading
                if let preparation = prepared.preparations[tier], let planned = ready.plans[tier] {
                    reading = try await preparation.read(ready.input, planned: planned)
                } else {
                    reading = try await model.reader.read(ready.input)
                }
                signposts.end("Model", modelInterval)
                timing.modelRequests.append(.init(tier: tier, strategy: reading.strategy, duration: clock.now - start))

                let draftStart = clock.now
                let draftInterval = signposts.begin("Draft")
                let draft = LabelDraftBuilder.build(
                    from: reading.scanned, front: ready.input.frontText, panel: ready.input.panelText
                )
                signposts.end("Draft", draftInterval)
                timing.draft = clock.now - draftStart
                return finish(.draft(draft, tier: tier, strategy: reading.strategy), reading: reading.scanned)
            } catch {
                signposts.end("Model", modelInterval)
                timing.modelRequests.append(.init(tier: tier, strategy: nil, duration: clock.now - start))
                // A Private Cloud Compute quota or network error falls back
                // to the on-device model.
                lastError = error
                // A cancelled scan tries no other model.
                if Task.isCancelled { break }
            }
        }
        return finish(.failed((lastError.map(ScanFailureReason.init) ?? .other).labelMessage))
    }
}

/// Signpost intervals for a scan's stages, when the app passed a signposter.
struct ScanSignposts: Sendable {
    let signposter: OSSignposter?

    func begin(_ name: StaticString) -> OSSignpostIntervalState? {
        guard let signposter else { return nil }
        return signposter.beginInterval(name, id: signposter.makeSignpostID())
    }

    func end(_ name: StaticString, _ state: OSSignpostIntervalState?) {
        guard let signposter, let state else { return }
        signposter.endInterval(name, state)
    }
}

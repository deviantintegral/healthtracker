import CoreGraphics
import FoundationModels
import HealthCore

/// The structure the model fills in. Mirrors `ScannedLabel`: values stay as
/// printed, and HealthCore interprets them. The name is the exception: it is
/// what a shopper would call the product (#119).
@Generable(description: "The product and nutrition facts read from a food package")
struct GeneratedLabel {
    @Guide(description: "What a shopper would call the product, in the language the instructions name, using only words printed on the package: the product line people say first, then the variety or flavour, never only a flavour, for example \"Doritos Nacho Cheese\" or \"Cheerios Honey Nut\". Include the brand when it is the product line; never add a manufacturer printed apart from it. Empty if not visible.")
    var name: String
    @Guide(description: "Brand name. If it is printed in two languages, the form in the language the instructions name. Empty if not visible.")
    var brand: String
    @Guide(description: "Net quantity of the package as printed, for example \"1 kg\" or \"340 mL\". Empty if not visible.")
    var netQuantity: String
    @Guide(description: "What the nutrition values refer to, as printed in the language the instructions name, for example \"Per 2/3 cup (55 g)\" or \"Per 100 g\".")
    var basis: String
    @Guide(description: "Other serving sizes the label lists, such as \"1 biscuit (12 g)\". Usually empty.")
    var otherServings: [String]
    @Guide(description: "Every nutrient row, top to bottom, once each. Skip % Daily Value columns.")
    var nutrients: [GeneratedNutrientRow]
    @Guide(description: "Keys of fields you couldn't read clearly: name, brand, basis, servingWeight, energy, totalFat, saturatedFat, transFat, totalCarbohydrate, dietaryFiber, totalSugars, protein, cholesterol, sodium, potassium, calcium, iron, vitaminA, vitaminC, vitaminD. Empty if everything was clear.")
    var uncertainFields: [String]

    var scanned: ScannedLabel {
        ScannedLabel(
            name: name,
            brand: brand,
            netQuantity: netQuantity,
            basis: basis,
            otherServings: otherServings,
            nutrients: nutrients.map { ScannedLabel.NutrientRow(name: $0.name, amount: $0.amount, unit: $0.unit) },
            uncertainFields: uncertainFields
        )
    }
}

@Generable(description: "One row of a nutrition facts table")
struct GeneratedNutrientRow {
    @Guide(description: "The row's name as printed, for example \"Saturated / saturés\" or \"Calories\".")
    var name: String
    @Guide(description: "The amount exactly as printed, for example \"1.5\" or \"0,5\". Not the % Daily Value.")
    var amount: String
    @Guide(description: "The amount's unit as printed: g, mg, µg, kcal, kJ, or empty for Calories.")
    var unit: String
}

/// Reads a label with a Foundation Models language model: the on-device
/// `SystemLanguageModel`, or any other `LanguageModel` the app supplies.
public struct FoundationModelLabelReader<Model: LanguageModel>: LabelReader {
    private let model: Model
    private let contextSize: Int
    private let tokenCount: (@Sendable (Prompt) async throws -> Int)?

    /// - Parameters:
    ///   - contextSize: the model's context window, in tokens.
    ///   - tokenCount: counts a prompt's tokens. Without it, the best prompt
    ///     is sent as is (for large-context models).
    public init(model: Model, contextSize: Int, tokenCount: (@Sendable (Prompt) async throws -> Int)?) {
        self.model = model
        self.contextSize = contextSize
        self.tokenCount = tokenCount
    }

    /// Greedy sampling: the same prompt and photos give the same reading
    /// from the same model (#163). Copying a label has one right answer,
    /// so random sampling adds nothing.
    static var options: GenerationOptions { GenerationOptions(samplingMode: .greedy) }

    /// The model's instructions, naming the app's language for the name,
    /// a brand printed in two languages, and the basis.
    public static func instructions(for language: ScanLanguage) -> String {
        """
        You read food packaging photos and transcribe the nutrition facts table exactly as printed. \
        Never estimate or calculate values. \
        Give the product name in \(language.name), as a shopper would say it: the product line first, then the variety or flavour (\"Doritos Nacho Cheese\", not \"Nacho Cheese\"), using only words printed on the package. \
        When the front prints the product name or the brand in two languages, use the \(language.name) one. \
        Give the basis as printed in \(language.name). \
        Labels may state values per serving (North America) or per 100 g or 100 ml (Europe). \
        Canadian labels are bilingual: give each nutrient once, using the English name. \
        Ignore the % Daily Value column. \
        If energy is given in both kJ and kcal, give both as separate rows. \
        OCR text is provided to help; prefer it when the photo is hard to read, and report fields you are unsure of.
        """
    }

    public func read(_ input: LabelReaderInput) async throws -> LabelReading {
        let plan = await promptPlan(for: input)
        let front = plan.includeFront ? input.front.map { scaled($0, plan) } : nil
        let panel = plan.includePanel ? input.panel.map { scaled($0, plan) } : nil
        let text = Self.ocrText(input)
        let instructions = Self.instructions(for: input.language)

        if front != nil || panel != nil {
            do {
                // Spike outcome unverified: whether guided generation accepts
                // image attachments. If it throws, the two-step path runs.
                let session = LanguageModelSession(model: model, instructions: instructions)
                let response = try await session.respond(generating: GeneratedLabel.self, options: Self.options) {
                    "Read this food package. \(text)"
                    if let front { Attachment(front).label("product front") }
                    if let panel { Attachment(panel).label("nutrition panel") }
                }
                return LabelReading(scanned: response.content.scanned, strategy: .guidedWithImages)
            } catch {
                let transcriber = LanguageModelSession(model: model, instructions: "You transcribe food packaging text exactly as printed.")
                let transcript = try await transcriber.respond(options: Self.options) {
                    "Transcribe the product name, brand, net quantity and the whole nutrition facts table, row by row with amounts and units."
                    if let front { Attachment(front).label("product front") }
                    if let panel { Attachment(panel).label("nutrition panel") }
                }.content
                let session = LanguageModelSession(model: model, instructions: instructions)
                let response = try await session.respond(generating: GeneratedLabel.self, options: Self.options) {
                    "Read this food package from its transcription.\nTranscription:\n\(transcript)\n\(text)"
                }
                return LabelReading(scanned: response.content.scanned, strategy: .transcribeThenGenerate)
            }
        }

        let session = LanguageModelSession(model: model, instructions: instructions)
        let response = try await session.respond(generating: GeneratedLabel.self, options: Self.options) {
            "Read this food package from its OCR text. \(text)"
        }
        return LabelReading(scanned: response.content.scanned, strategy: .textOnly)
    }

    private func promptPlan(for input: LabelReaderInput) async -> PromptPlan {
        let candidates = PromptBudget.candidates(
            hasFront: input.front != nil,
            hasPanel: input.panel != nil,
            panelHasTable: input.panelText.tableRows.count >= 4
        )
        guard let tokenCount else { return candidates[0] }
        let text = Self.ocrText(input)
        return await PromptBudget.choose(from: candidates, contextSize: contextSize) { plan in
            let front = plan.includeFront ? input.front.map { scaled($0, plan) } : nil
            let panel = plan.includePanel ? input.panel.map { scaled($0, plan) } : nil
            let prompt = Prompt {
                text
                if let front { Attachment(front) }
                if let panel { Attachment(panel) }
            }
            return try await tokenCount(prompt)
        }
    }

    private func scaled(_ photo: LabelPhoto, _ plan: PromptPlan) -> CGImage {
        guard let side = plan.maxImageSide else { return photo.image }
        return LabelImage.downscaled(photo.image, longestSide: side)
    }

    /// OCR output as prompt text.
    static func ocrText(_ input: LabelReaderInput) -> String {
        var parts: [String] = []
        if !input.panelText.tableRows.isEmpty {
            let rows = input.panelText.tableRows.map { $0.joined(separator: " | ") }.joined(separator: "\n")
            parts.append("Nutrition table rows from OCR:\n\(rows)")
        } else if !input.panelText.transcript.isEmpty {
            parts.append("Nutrition panel text from OCR:\n\(input.panelText.transcript)")
        }
        if !input.frontText.prominentLines.isEmpty {
            let lines = input.frontText.prominentLines.prefix(10).joined(separator: "\n")
            parts.append("Product front text from OCR, largest type first:\n\(lines)")
        }
        return parts.joined(separator: "\n\n")
    }
}

extension ScanModel {
    /// Apple's on-device model, with its availability and context size.
    public static func onDevice() -> ScanModel {
        let model = SystemLanguageModel.default
        return ScanModel(
            tier: .onDevice,
            availability: ModelAvailability(model.availability),
            reader: FoundationModelLabelReader(model: model, contextSize: model.contextSize) { prompt in
                try await model.tokenCount(for: prompt)
            },
            recipeReader: FoundationModelRecipeReader(model: model, contextSize: model.contextSize) { prompt in
                try await model.tokenCount(for: prompt)
            },
            recipeNameSuggester: FoundationModelRecipeNameSuggester(model: model)
        )
    }
}

extension ModelAvailability {
    init(_ availability: SystemLanguageModel.Availability) {
        switch availability {
        case .available:
            self = .available
        case .unavailable(.deviceNotEligible):
            self = .unavailable(.deviceNotEligible)
        case .unavailable(.appleIntelligenceNotEnabled):
            self = .unavailable(.appleIntelligenceNotEnabled)
        case .unavailable(.modelNotReady):
            self = .unavailable(.modelNotReady)
        default:
            self = .unavailable(.other)
        }
    }
}

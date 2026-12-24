import FoundationModels
import HealthCore

/// The model's answer for one header: a nutrient's raw value, or "none".
/// Guided generation allows nothing else.
@Generable(description: "Which nutrient a column of a nutrition table holds")
struct GeneratedMenuHeader {
    static let none = "none"
    static let answers = Nutrient.allCases.map(\.rawValue) + [none]

    @Guide(description: "The nutrient the column holds, or none", .anyOf(GeneratedMenuHeader.answers))
    var nutrient: String
}

/// Suggests nutrients for menu headers with a Foundation Models language
/// model. Only the headers and their sample cells are sent.
///
/// Each header is its own request and session, so an answer can't be matched
/// to the wrong header, and each prompt is a few hundred characters at most
/// (`promptText`), far inside the context that `PromptBudget` leaves.
public struct FoundationModelMenuHeaderReader<Model: LanguageModel>: MenuHeaderReader {
    private let model: Model

    public init(model: Model) {
        self.model = model
    }

    static var instructions: String {
        """
        You are given the heading of one column in a nutrition table from a restaurant, with a few cells from that column. \
        Answer with the one nutrient the column holds, or none for anything else, such as allergens, points, prices, \
        percent daily values, serving sizes or item counts. \
        The heading may be in another language or use another name for a nutrient. \
        Never guess from the numbers alone.
        """
    }

    /// The most characters of a header and of a cell that are sent. A menu's
    /// text is untrusted, so a run-together header can't grow the prompt.
    static var headerLimit: Int { 100 }
    static var sampleLimit: Int { 20 }

    static func promptText(for question: MenuHeaderQuestion) -> String {
        let samples = question.samples.prefix(MenuHeaderQuestion.sampleLimit).map { String($0.prefix(sampleLimit)) }
        return "Heading: \(question.header.prefix(headerLimit))\nCells: \(samples.joined(separator: " | "))"
    }

    public func suggestions(for questions: [MenuHeaderQuestion]) async throws -> [String: Nutrient] {
        var suggestions: [String: Nutrient] = [:]
        var answered = false
        var lastError: (any Error)?
        for question in questions {
            try Task.checkCancellation()
            let session = LanguageModelSession(model: model, instructions: Self.instructions)
            let prompt = Self.promptText(for: question)
            do {
                // Greedy: naming a column has one right answer.
                let response = try await session.respond(
                    generating: GeneratedMenuHeader.self, options: GenerationOptions(samplingMode: .greedy)
                ) { prompt }
                answered = true
                if let nutrient = Nutrient(rawValue: response.content.nutrient) {
                    suggestions[question.header] = nutrient
                }
            } catch {
                // One refused header doesn't lose the others.
                lastError = error
            }
        }
        if !answered, let lastError { throw lastError }
        return suggestions
    }
}

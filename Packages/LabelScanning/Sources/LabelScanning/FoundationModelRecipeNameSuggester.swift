import Foundation
import FoundationModels
import HealthCore

/// Suggests a dish name for a recipe made from a meal. The seam between the
/// app and a language model: tests and UI tests use stubs.
public protocol RecipeNameSuggester: Sendable {
    /// A name for a dish made of `foods`, or `nil` for none. The answer is
    /// raw: `RecipeNamer` cleans it with HealthCore's rules.
    func suggestName(for foods: [String]) async throws -> String?
}

/// Names a dish with a Foundation Models language model. The app only
/// gives it the on-device `SystemLanguageModel` (`ScanModel.onDevice()`),
/// never Private Cloud Compute: naming must not leave the device.
public struct FoundationModelRecipeNameSuggester<Model: LanguageModel>: RecipeNameSuggester {
    private let model: Model

    public init(model: Model) {
        self.model = model
    }

    static var instructions: String {
        """
        You name dishes. Given the foods eaten together, reply with a short, natural dish name in title case, \
        such as Chicken Caesar Salad. Reply with the name only.
        """
    }

    public func suggestName(for foods: [String]) async throws -> String? {
        guard !foods.isEmpty else { return nil }
        let session = LanguageModelSession(model: model, instructions: Self.instructions)
        let foodList = foods.joined(separator: "\n")
        let response = try await session.respond {
            "Foods:\n\(foodList)"
        }
        return response.content
    }
}

/// Asks for a recipe name with HealthCore's rules: the cleaned-up food
/// list, the time limit and the answer's clean-up. Only an available
/// on-device model is used. Unavailability, errors, timeouts and unusable
/// answers all give `nil`, and the caller keeps its default name.
public enum RecipeNamer {
    public static func suggestName(for foodNames: [String], models: [ScanModel]) async -> String? {
        await suggestName(for: foodNames, models: models, timeout: RecipeNameSuggestion.timeout)
    }

    static func suggestName(for foodNames: [String], models: [ScanModel], timeout: Duration) async -> String? {
        let foods = RecipeNameSuggestion.input(foodNames)
        guard !foods.isEmpty,
              let suggester = models.first(where: { $0.tier == .onDevice && $0.availability == .available && $0.recipeNameSuggester != nil })?
                .recipeNameSuggester
        else { return nil }
        let answer = await withTaskGroup(of: String?.self) { group in
            group.addTask { try? await suggester.suggestName(for: foods) }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        return RecipeNameSuggestion.clean(answer)
    }
}

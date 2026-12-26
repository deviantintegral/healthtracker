/// Why the recipe editor can't save yet. The editor disables Save, shows
/// each reason beside the field that fixes it, and gives the first one as
/// Save's VoiceOver hint; it words them, this decides them.
public struct RecipeSaveCheck: Equatable, Sendable {
    public enum Reason: Hashable, Sendable {
        case name
        case servings
        case cookedWeight
        case noIngredients
        /// Imported lines that still need a food. Saving without them would
        /// make the recipe's nutrition silently low.
        case unmatchedLines(Int)
        /// An ingredient's amount doesn't convert for its food.
        case unconvertibleAmount
        case invalidLink
        /// A photo is still loading, and saving now would leave it out.
        case photoLoading
    }

    /// Every reason, in the order they are given: roughly the form's, with
    /// what's needed for any recipe first.
    public let reasons: [Reason]

    /// - Parameter problems: the recipe's `RecipeCalculation.problems`.
    public init(nameIsBlank: Bool, problems: [RecipeProblem], unmatchedLines: Int, linkIsInvalid: Bool, photoIsLoading: Bool) {
        var reasons: [Reason] = []
        if nameIsBlank { reasons.append(.name) }
        if problems.contains(.invalidServings) { reasons.append(.servings) }
        if problems.contains(.invalidCookedWeight) { reasons.append(.cookedWeight) }
        // Lines waiting for a food become the ingredients, so they are the
        // reason to give.
        if problems.contains(.noIngredients), unmatchedLines == 0 { reasons.append(.noIngredients) }
        if unmatchedLines > 0 { reasons.append(.unmatchedLines(unmatchedLines)) }
        if problems.contains(where: { if case .unscalableIngredient = $0 { true } else { false } }) {
            reasons.append(.unconvertibleAmount)
        }
        if linkIsInvalid { reasons.append(.invalidLink) }
        if photoIsLoading { reasons.append(.photoLoading) }
        self.reasons = reasons
    }

    public var first: Reason? { reasons.first }
    public var canSave: Bool { reasons.isEmpty }
}

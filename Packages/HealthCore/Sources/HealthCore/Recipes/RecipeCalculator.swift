/// One ingredient as the recipe calculation sees it: the ingredient food's
/// label (the same values a `FoodEntry` snapshots) and the amount used.
public struct RecipeIngredientValues: Equatable, Sendable {
    public var basis: LabelBasis
    public var servingSizes: [ServingSize]
    public var nutrients: NutrientValues
    /// Nutrients whose values are themselves partial sums, when the
    /// ingredient is a recipe.
    public var incomplete: Set<Nutrient>
    public var amount: EntryAmount

    public init(
        basis: LabelBasis,
        servingSizes: [ServingSize] = [],
        nutrients: NutrientValues,
        incomplete: Set<Nutrient> = [],
        amount: EntryAmount
    ) {
        self.basis = basis
        self.servingSizes = servingSizes
        self.nutrients = nutrients
        self.incomplete = incomplete
        self.amount = amount
    }
}

/// Why a recipe can't be saved as it stands.
public enum RecipeProblem: Equatable, Hashable, Sendable {
    case noIngredients
    /// The servings count is missing, zero or negative.
    case invalidServings
    /// The cooked weight is zero or negative.
    case invalidCookedWeight
    /// The ingredient at `index` has an amount its label can't relate to,
    /// for example grams of a per-serving food with no serving weight.
    case unscalableIngredient(index: Int)
}

/// A recipe's nutrition, derived from its ingredients.
public struct RecipeCalculation: Equatable, Sendable {
    /// The whole recipe.
    public let total: NutrientValues
    /// One serving. Empty when the servings count is invalid.
    public let perServing: NutrientValues
    /// What `perServing` refers to: one serving, weighing the cooked weight
    /// divided by the servings when the cooked weight is known.
    public let basis: LabelBasis
    /// Nutrients known for some ingredients but not others (or partial in
    /// a nested recipe), so their values are lower bounds.
    public let incomplete: Set<Nutrient>
    public let problems: [RecipeProblem]

    public var isValid: Bool { problems.isEmpty }
}

/// Sums a recipe's scaled ingredients and divides the result into servings.
public enum RecipeCalculator {
    /// The name of a recipe's one serving size. Entries log a recipe as a
    /// number of these, or in grams when the cooked weight is known.
    public static let servingName = "serving"

    /// - Parameters:
    ///   - ingredients: in the recipe's order.
    ///   - servings: how many servings the recipe makes; must be > 0.
    ///   - cookedWeightGrams: the finished dish's weight, if known; > 0.
    public static func calculate(ingredients: [RecipeIngredientValues], servings: Double?, cookedWeightGrams: Double?) -> RecipeCalculation {
        var problems: [RecipeProblem] = []
        if ingredients.isEmpty { problems.append(.noIngredients) }
        let validServings = servings.flatMap { $0 > 0 && $0.isFinite ? $0 : nil }
        if validServings == nil { problems.append(.invalidServings) }
        if let cookedWeightGrams, !(cookedWeightGrams > 0 && cookedWeightGrams.isFinite) {
            problems.append(.invalidCookedWeight)
        }

        var scaled: [NutrientValues] = []
        var passedUp = Set<Nutrient>()
        for (index, ingredient) in ingredients.enumerated() {
            guard let factor = try? ServingScaler.factor(for: ingredient.amount, basis: ingredient.basis, servings: ingredient.servingSizes) else {
                problems.append(.unscalableIngredient(index: index))
                continue
            }
            scaled.append(ingredient.nutrients.scaled(by: factor))
            passedUp.formUnion(ingredient.incomplete)
        }

        let total = scaled.reduce(NutrientValues(), +)
        let missing = total.knownNutrients.filter { nutrient in scaled.contains { $0[nutrient] == nil } }
        let incomplete = Set(missing).union(passedUp.filter { total[$0] != nil })

        let gramsPerServing: Double? = if let validServings, let cookedWeightGrams, cookedWeightGrams > 0 {
            cookedWeightGrams / validServings
        } else {
            nil
        }
        return RecipeCalculation(
            total: total,
            perServing: validServings.map { total.scaled(by: 1 / $0) } ?? NutrientValues(),
            basis: .serving(ServingSize(name: servingName, grams: gramsPerServing, kind: .serving)),
            incomplete: incomplete,
            problems: problems
        )
    }
}

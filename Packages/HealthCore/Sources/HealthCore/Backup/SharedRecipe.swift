import Foundation

/// A recipe shared as a file (`.htrecipe`): the recipe, every recipe nested
/// in it and every food its ingredients use, as the backup's own records.
///
/// `SharedRecipeCodec` reads and writes it: a zip archive of `recipe.json`
/// and photo files, with the backup's JSON conventions. Its own `format`
/// marker means a recipe is never mistaken for a backup. `id`s are unique
/// within the file only, and only foods the root recipe reaches matter:
/// any others are ignored (the decoder leaves them out).
///
/// Compatibility follows the backup's rules: an added optional field
/// doesn't change `formatVersion`, every earlier version keeps decoding,
/// and a later version is refused.
public struct SharedRecipe: Codable, Equatable, Sendable {
    /// The value of `format` in every recipe file.
    public static let formatMarker = "healthtracker-recipe"
    /// The format version this app writes.
    public static let currentFormatVersion = 1

    public var format: String
    public var formatVersion: Int
    public var exportedAt: Date?
    /// The exporting app's marketing version, for people reading the file.
    public var appVersion: String?
    /// The `id` of the shared recipe among `foods`.
    public var recipeID: String?
    public var foods: [HealthBackup.Food]

    public init(exportedAt: Date? = nil, appVersion: String? = nil, recipeID: String?, foods: [HealthBackup.Food]) {
        self.format = Self.formatMarker
        self.formatVersion = Self.currentFormatVersion
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        self.recipeID = recipeID
        self.foods = foods
    }

    /// The shared recipe.
    public var root: HealthBackup.Food? {
        recipeID.flatMap(food(id:))
    }

    /// The first food with `id`.
    public func food(id: String) -> HealthBackup.Food? {
        foods.first { $0.id == id }
    }

    /// Foods by `id`, the first of each, for the walks below.
    private var index: [String: HealthBackup.Food] {
        var index: [String: HealthBackup.Food] = [:]
        for food in foods {
            if let id = food.id, index[id] == nil { index[id] = food }
        }
        return index
    }

    /// The root and every food it reaches through recipes' ingredients,
    /// each once: the root first, then depth-first in ingredient order. A
    /// plain food's `ingredients` (only recipes have any) are ignored.
    public var foodsInUse: [HealthBackup.Food] {
        guard let root else { return [] }
        let index = index
        var seen: Set<String> = []
        var found: [HealthBackup.Food] = []
        func visit(_ food: HealthBackup.Food) {
            guard let id = food.id, seen.insert(id).inserted else { return }
            found.append(food)
            guard food.isRecipe else { return }
            for ingredient in food.ingredients ?? [] {
                if let child = ingredient.foodID.flatMap({ index[$0] }) { visit(child) }
            }
        }
        visit(root)
        return found
    }

    /// The `id`s of the recipes the root reaches, each after every recipe
    /// it contains, ending with the root: the order to save them in.
    public var importOrder: [String] {
        guard let root else { return [] }
        let index = index
        var seen: Set<String> = []
        var order: [String] = []
        func visit(_ food: HealthBackup.Food) {
            guard food.isRecipe, let id = food.id, seen.insert(id).inserted else { return }
            for ingredient in food.ingredients ?? [] {
                if let child = ingredient.foodID.flatMap({ index[$0] }) { visit(child) }
            }
            order.append(id)
        }
        visit(root)
        return order
    }

    /// Every ingredient amount, in the recipes the root reaches, of the
    /// food `id`: what a recipient's own food must convert to stand in for
    /// it.
    public func amounts(usingFood id: String) -> [EntryAmount] {
        foodsInUse.filter(\.isRecipe).flatMap { recipe in
            (recipe.ingredients ?? []).filter { $0.foodID == id }.compactMap(\.amount)
        }
    }

    /// A food's label, as a recipe calculation uses it.
    public struct Label: Equatable, Sendable {
        public var basis: LabelBasis
        public var servingSizes: [ServingSize]
        public var nutrients: NutrientValues
        /// Nutrients whose values are partial sums (in a recipe).
        public var incomplete: Set<Nutrient>

        public init(basis: LabelBasis, servingSizes: [ServingSize] = [], nutrients: NutrientValues, incomplete: Set<Nutrient> = []) {
            self.basis = basis
            self.servingSizes = servingSizes
            self.nutrients = nutrients
            self.incomplete = incomplete
        }

        /// The food's label as the file stores it; nil without a basis or
        /// nutrients.
        public init?(_ food: HealthBackup.Food) {
            guard let basis = food.labelBasis, let nutrients = food.nutrients else { return nil }
            self.init(basis: basis, servingSizes: food.servingSizes ?? [], nutrients: nutrients, incomplete: Self.nutrients(food.incompleteNutrients))
        }

        /// An ingredient's snapshot; nil without a basis or nutrients.
        init?(snapshot ingredient: HealthBackup.RecipeIngredient) {
            guard let basis = ingredient.labelBasis, let nutrients = ingredient.nutrients else { return nil }
            self.init(
                basis: basis, servingSizes: ingredient.servingSizes ?? [], nutrients: nutrients,
                incomplete: Self.nutrients(ingredient.incompleteNutrients)
            )
        }

        /// A calculated recipe's label: one serving.
        init(_ calculation: RecipeCalculation) {
            self.init(basis: calculation.basis, nutrients: calculation.perServing, incomplete: calculation.incomplete)
        }

        /// Raw values this version doesn't know are dropped.
        private static func nutrients(_ rawValues: [String]?) -> Set<Nutrient> {
            Set((rawValues ?? []).compactMap(Nutrient.init(rawValue:)))
        }
    }

    /// Every recipe the root reaches, calculated innermost first, keyed by
    /// `id`; the root's is the shared recipe's nutrition.
    ///
    /// - Parameter labels: the label to use for a plain food, by `id`, when
    ///   it isn't the file's (the recipient's own food stands in for it).
    ///   A nested recipe always uses its calculated serving, and an
    ///   ingredient without a food its snapshot.
    public func preview(labels: [String: Label]) -> [String: RecipeCalculation] {
        let index = index
        var calculations: [String: RecipeCalculation] = [:]
        for id in importOrder {
            guard let recipe = index[id] else { continue }
            let ingredients = (recipe.ingredients ?? []).compactMap { ingredient -> RecipeIngredientValues? in
                guard let amount = ingredient.amount,
                      let label = label(for: ingredient, index: index, labels: labels, calculations: calculations)
                else {
                    return nil
                }
                return RecipeIngredientValues(
                    basis: label.basis, servingSizes: label.servingSizes, nutrients: label.nutrients,
                    incomplete: label.incomplete, amount: amount
                )
            }
            calculations[id] = RecipeCalculator.calculate(
                ingredients: ingredients, servings: recipe.recipeServings, cookedWeightGrams: recipe.recipeCookedWeightGrams
            )
        }
        return calculations
    }

    private func label(
        for ingredient: HealthBackup.RecipeIngredient, index: [String: HealthBackup.Food],
        labels: [String: Label], calculations: [String: RecipeCalculation]
    ) -> Label? {
        guard let id = ingredient.foodID, let food = index[id] else { return Label(snapshot: ingredient) }
        if food.isRecipe, let calculation = calculations[id] { return Label(calculation) }
        return labels[id] ?? Label(food)
    }
}

extension HealthBackup.Food {
    /// Whether the record is a recipe (it has a servings count).
    var isRecipe: Bool { recipeServings != nil }
}

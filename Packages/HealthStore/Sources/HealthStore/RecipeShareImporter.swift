import Foundation
import HealthCore
import HealthCoreReferenceData
import SwiftData

/// What importing a shared recipe will do, for the import review to show
/// before anything is written. Made by `RecipeShareImporter.plan(for:in:)`.
public struct RecipeImportPlan {
    /// What happens to one plain food (not a recipe) in the file.
    public enum Outcome {
        /// The bundled reference food the file's food was copied from. It
        /// comes from `ReferenceFoodStore`: `existingCopy` when the user
        /// has one, otherwise a new copy of the catalogue's values.
        case reference(ReferenceFood, existingCopy: Food?)
        /// The user's oldest food with the file food's barcode.
        case barcode(Food)
        /// The user's food most likely to be the same, used only when the
        /// user chooses it; otherwise the file's food is added as new.
        case suggestion(DuplicateFood)
        /// The file's food is added as a new food.
        case new
    }

    public struct PlannedFood: Identifiable {
        /// The food's `id` in the file.
        public let id: String
        public let name: String
        public let brand: String?
        public let outcome: Outcome
        /// The label the user's food gives the recipe when it is used:
        /// for every outcome but `.new`.
        let matchLabel: SharedRecipe.Label?

        /// Whether the user's own food is used without asking: a
        /// reference or barcode match.
        public var isExactMatch: Bool {
            switch outcome {
            case .reference, .barcode: true
            case .suggestion, .new: false
            }
        }
    }

    public struct PlannedRecipe: Identifiable {
        /// The recipe's `id` in the file.
        public let id: String
        public let name: String
        /// The user's oldest recipe with this name (`RecipeNames`), for the
        /// review to open instead. The import still adds a new recipe.
        public let existing: Food?

        /// Whether the user already has a recipe with this name.
        public var nameInUse: Bool { existing != nil }
    }

    /// The decoded file.
    public let recipe: SharedRecipe
    /// Every plain food the recipe uses, in the file's order.
    public let foods: [PlannedFood]
    /// Every recipe, the shared one included, in the order they are saved:
    /// each after the recipes it contains, the shared recipe last.
    public let recipes: [PlannedRecipe]
    /// A name for the shared recipe that no recipe of the user's has: the
    /// file's, or the next free one ("Lentil soup 2").
    public let suggestedName: String

    /// The shared recipe, which is saved last.
    public var root: PlannedRecipe? { recipes.last }

    /// The shared recipe's nutrition as it will be imported: with the
    /// labels of exact matches, and of the suggestions in `chosen` (file
    /// `id`s of foods whose suggestion the user accepted). `nil` only for
    /// a file without a root recipe, which the codec refuses.
    public func preview(usingSuggestions chosen: Set<String>) -> RecipeCalculation? {
        guard let rootID = recipe.recipeID else { return nil }
        return recipe.preview(labels: labels(usingSuggestions: chosen))[rootID]
    }

    func labels(usingSuggestions chosen: Set<String>) -> [String: SharedRecipe.Label] {
        var labels: [String: SharedRecipe.Label] = [:]
        for food in foods where food.uses(chosen) {
            labels[food.id] = food.matchLabel
        }
        return labels
    }
}

extension RecipeImportPlan.PlannedFood {
    /// Whether the user's food stands in for the file's, given the
    /// suggestions the user accepted.
    func uses(_ chosen: Set<String>) -> Bool {
        switch outcome {
        case .reference, .barcode: true
        case .suggestion: chosen.contains(id)
        case .new: false
        }
    }
}

/// Imports a shared recipe (`SharedRecipe`): plans which of the user's
/// foods stand in for the file's, then writes the recipe, its nested
/// recipes and any new foods as one undoable change.
///
/// Recipes are always added new (they are never duplicate candidates) and
/// saved through `RecipeStore.save`, so their nutrition is recalculated
/// from the foods actually used. Reference foods come only through
/// `ReferenceFoodStore`.
@MainActor
public enum RecipeShareImporter {
    /// What importing `recipe` would do in `context`'s store. Read-only.
    ///
    /// For each plain food, in order: its reference food (if `catalogue`
    /// has its `referenceID`), the user's oldest food with its barcode, or
    /// the best duplicate suggestion; otherwise it is new. A match counts
    /// only if its label converts every amount the file uses the food in,
    /// so the recipe can be calculated with it.
    public static func plan(
        for recipe: SharedRecipe,
        in context: ModelContext,
        catalogue: ReferenceCatalogue? = .bundled
    ) -> RecipeImportPlan {
        let foods = recipe.foodsInUse.filter { $0.recipeServings == nil }.compactMap { record -> RecipeImportPlan.PlannedFood? in
            guard let id = record.id else { return nil }
            let (decided, label) = outcome(for: record, amounts: recipe.amounts(usingFood: id), in: context, catalogue: catalogue)
            return RecipeImportPlan.PlannedFood(id: id, name: record.name ?? "", brand: record.brand, outcome: decided, matchLabel: label)
        }
        let existing = ((try? context.fetch(FetchDescriptor<Food>(
            predicate: #Predicate { $0.recipeServings != nil }, sortBy: [SortDescriptor(\.createdAt)]
        ))) ?? []).filter { !$0.isDeleted }
        let oldestByName = Dictionary(existing.map { (RecipeNames.comparable($0.name), $0) }, uniquingKeysWith: { oldest, _ in oldest })
        let recipes = recipe.importOrder.compactMap { id -> RecipeImportPlan.PlannedRecipe? in
            guard let record = recipe.food(id: id) else { return nil }
            let name = record.name ?? ""
            return RecipeImportPlan.PlannedRecipe(id: id, name: name, existing: oldestByName[RecipeNames.comparable(name)])
        }
        return RecipeImportPlan(
            recipe: recipe, foods: foods, recipes: recipes,
            suggestedName: RecipeNames.nextFree(recipe.root?.name ?? "", existing: existing.map(\.name))
        )
    }

    /// Writes the plan: the user's matched foods (suggestions only if their
    /// file `id` is in `chosen`), new foods for the rest, then every recipe
    /// innermost first through `RecipeStore.save`. One edit, so one Undo
    /// removes it all; the app names it "Import Recipe" (HealthStore sets
    /// no action names). Returns the shared recipe.
    ///
    /// - Parameter name: the shared recipe's name, or `nil` for the file's.
    ///   The recipes it contains keep theirs.
    /// - Throws: `RecipeSaveError` if a recipe can't be saved, for example
    ///   because a matched food's label changed since the plan was made.
    ///   Nothing is kept then. It also throws if the context's pending
    ///   changes can't be saved first.
    @discardableResult
    public static func importRecipe(
        _ plan: RecipeImportPlan,
        usingSuggestions chosen: Set<String>,
        name: String? = nil,
        in context: ModelContext,
        undoManager: UndoManager?
    ) throws -> Food {
        // Saved first, so a failure can roll back to exactly this point
        // (with an undo manager, `edit` would save here too).
        try context.save()
        return try context.edit(undoManager: undoManager) {
            do {
                return try write(plan, usingSuggestions: chosen, name: name, in: context)
            } catch {
                // `edit` keeps a failed body's changes for autosave; drop
                // them, so a half-imported recipe is never stored.
                context.rollback()
                throw error
            }
        }
    }

    // MARK: Planning

    private static func outcome(
        for record: HealthBackup.Food,
        amounts: [EntryAmount],
        in context: ModelContext,
        catalogue: ReferenceCatalogue?
    ) -> (RecipeImportPlan.Outcome, SharedRecipe.Label?) {
        func converts(_ label: SharedRecipe.Label) -> Bool {
            amounts.allSatisfy { !StaleIngredients.isStale($0, basis: label.basis, servings: label.servingSizes) }
        }

        if let referenceID = record.referenceID, let reference = catalogue?.food(id: referenceID) {
            let copy = ReferenceFoodStore.existingCopy(of: referenceID, in: context)
            let referenceLabel = copy.map(label(of:))
                ?? SharedRecipe.Label(basis: reference.labelBasis, servingSizes: reference.portions, nutrients: reference.nutrients)
            if converts(referenceLabel) { return (.reference(reference, existingCopy: copy), referenceLabel) }
        }
        if let gtin = record.barcode.flatMap({ GTIN($0) }), let food = BarcodeFoodStore.existingFood(for: gtin, in: context) {
            let foodLabel = label(of: food)
            if converts(foodLabel) { return (.barcode(food), foodLabel) }
        }
        if let basis = record.labelBasis, let nutrients = record.nutrients {
            let description = FoodMatchDescription(
                name: record.name ?? "", brand: record.brand, labelBasis: basis,
                servingSizes: record.servingSizes ?? [], nutrients: nutrients
            )
            let candidates = (try? Food.duplicateCandidates(for: description, in: context)) ?? []
            if let match = candidates.first(where: { converts(label(of: $0.food)) }) {
                return (.suggestion(match), label(of: match.food))
            }
        }
        return (.new, nil)
    }

    private static func label(of food: Food) -> SharedRecipe.Label {
        SharedRecipe.Label(basis: food.labelBasis, servingSizes: food.servingSizes, nutrients: food.nutrients, incomplete: food.incompleteNutrients)
    }

    // MARK: Importing

    private static func write(_ plan: RecipeImportPlan, usingSuggestions chosen: Set<String>, name: String?, in context: ModelContext) throws -> Food {
        let recipe = plan.recipe
        var resolved: [String: Food] = [:]
        for planned in plan.foods {
            resolved[planned.id] = food(for: planned, usingSuggestions: chosen, record: recipe.food(id: planned.id), in: context)
        }

        var root: Food?
        for id in recipe.importOrder {
            guard let record = recipe.food(id: id) else { continue }
            // The codec has checked every ingredient has an amount and a
            // label, and links only to foods in the file.
            let drafts = (record.ingredients ?? []).compactMap { ingredient -> RecipeIngredientDraft? in
                guard let amount = ingredient.amount else { return nil }
                if let foodID = ingredient.foodID {
                    return resolved[foodID].map { RecipeIngredientDraft(food: $0, amount: amount) }
                }
                return snapshot(of: ingredient).map { RecipeIngredientDraft(snapshot: $0, amount: amount) }
            }
            let saved = try RecipeStore.save(
                nil,
                name: (id == recipe.recipeID ? name : nil) ?? record.name ?? "",
                servings: record.recipeServings,
                cookedWeightGrams: record.recipeCookedWeightGrams,
                photo: record.thumbnail,
                rating: nil,
                ingredients: drafts,
                method: record.recipeMethod,
                sourceURL: record.recipeSourceURL,
                in: context
            )
            resolved[id] = saved
            root = saved
        }
        // `importOrder` ends with the root, and a decoded file always has
        // one.
        guard let root else { throw RecipeSaveError.invalid([.noIngredients]) }
        return root
    }

    /// The food that stands in for a planned one: the user's, or a new one.
    private static func food(
        for planned: RecipeImportPlan.PlannedFood,
        usingSuggestions chosen: Set<String>,
        record: HealthBackup.Food?,
        in context: ModelContext
    ) -> Food? {
        switch planned.outcome {
        case .reference(let reference, _):
            return ReferenceFoodStore.food(for: reference, in: context)
        case .barcode(let food) where isLive(food):
            return food
        case .suggestion(let match) where chosen.contains(planned.id) && isLive(match.food):
            return match.food
        default:
            return record.map { newFood(from: $0, in: context) }
        }
    }

    /// A food deleted (perhaps in another window) since the plan was made
    /// can't be used; the file's food is added instead.
    private static func isLive(_ food: Food) -> Bool {
        food.modelContext != nil && !food.isDeleted
    }

    /// A new food from the file's record. A new food is in no recipe yet,
    /// so, like `BarcodeFoodStore`'s new foods, it is inserted directly
    /// rather than through `RecipeStore`. It never keeps a `referenceID`:
    /// only `ReferenceFoodStore` makes reference copies, and the food is
    /// new because the user's catalogue lacks it or its label didn't fit.
    private static func newFood(from record: HealthBackup.Food, in context: ModelContext) -> Food {
        let food = Food(
            name: record.name ?? "",
            brand: record.brand,
            labelBasis: record.labelBasis ?? .per100Grams,
            servingSizes: record.servingSizes ?? [],
            nutrients: record.nutrients ?? NutrientValues()
        )
        food.incompleteNutrients = Set(backupValue: record.incompleteNutrients)
        food.barcode = record.barcode
        context.insert(food)
        return food
    }

    /// The label an ingredient keeps when the sender had deleted its food.
    private static func snapshot(of ingredient: HealthBackup.RecipeIngredient) -> IngredientSnapshot? {
        guard let basis = ingredient.labelBasis, let nutrients = ingredient.nutrients else { return nil }
        return IngredientSnapshot(
            name: ingredient.name ?? "",
            brand: ingredient.brand,
            basis: basis,
            servingSizes: ingredient.servingSizes ?? [],
            nutrients: nutrients,
            incomplete: Set(backupValue: ingredient.incompleteNutrients)
        )
    }
}

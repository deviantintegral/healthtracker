import Foundation
import HealthCore
import os
import SwiftData

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "Recipes")

/// A food's name and label as a recipe ingredient sees it: what a
/// `RecipeIngredient` row snapshots, so a recipe keeps its nutrition if the
/// food is deleted.
public struct IngredientSnapshot: Equatable, Sendable {
    public var name: String
    public var brand: String?
    public var basis: LabelBasis
    public var servingSizes: [ServingSize]
    public var nutrients: NutrientValues
    public var incomplete: Set<Nutrient>

    public init(
        name: String,
        brand: String? = nil,
        basis: LabelBasis,
        servingSizes: [ServingSize] = [],
        nutrients: NutrientValues,
        incomplete: Set<Nutrient> = []
    ) {
        self.name = name
        self.brand = brand
        self.basis = basis
        self.servingSizes = servingSizes
        self.nutrients = nutrients
        self.incomplete = incomplete
    }

    /// `food`'s current name and label.
    public init(food: Food) {
        self.init(
            name: food.name,
            brand: food.brand,
            basis: food.labelBasis,
            servingSizes: food.servingSizes,
            nutrients: food.nutrients,
            incomplete: food.incompleteNutrients
        )
    }

    /// A bundled reference food's published name and label, per 100 g.
    public init(reference: ReferenceFood) {
        self.init(
            name: reference.name,
            basis: reference.labelBasis,
            servingSizes: reference.portions,
            nutrients: reference.nutrients
        )
    }

    /// The label with an amount, as the recipe calculation takes it.
    public func values(amount: EntryAmount) -> RecipeIngredientValues {
        RecipeIngredientValues(basis: basis, servingSizes: servingSizes, nutrients: nutrients, incomplete: incomplete, amount: amount)
    }
}

/// Stores a set of incomplete nutrients as a JSON array of raw values, in
/// label order. Empty is stored as `nil`, as label foods and older rows
/// have it. Unknown values (from a newer app version) are dropped.
enum IncompleteNutrients {
    static func encode(_ nutrients: Set<Nutrient>) -> Data? {
        guard !nutrients.isEmpty else { return nil }
        return StoredJSON.encode(Nutrient.allCases.filter(nutrients.contains).map(\.rawValue))
    }

    static func decode(_ data: Data?) -> Set<Nutrient> {
        Set((StoredJSON.decode([String].self, from: data) ?? []).compactMap(Nutrient.init(rawValue:)))
    }
}

/// One ingredient in a recipe being edited: a live food, a bundled
/// reference food not copied yet, or the snapshot of a food that was
/// deleted, and the amount used.
public struct RecipeIngredientDraft: Identifiable {
    public let id = UUID()
    /// `nil` when the ingredient's food was deleted, or is a reference food
    /// not copied yet.
    public var food: Food?
    /// A reference food chosen in the editor. `RecipeStore.save` copies it
    /// into the user's foods (or reuses the existing copy) in the same edit.
    public var reference: ReferenceFood?
    /// The label to use when `food` is `nil`.
    public var snapshot: IngredientSnapshot
    public var amount: EntryAmount

    public init(food: Food, amount: EntryAmount) {
        self.food = food
        self.snapshot = IngredientSnapshot(food: food)
        self.amount = amount
    }

    /// A reference food, copied into the user's foods when the recipe is
    /// saved.
    public init(reference: ReferenceFood, amount: EntryAmount) {
        self.food = nil
        self.reference = reference
        self.snapshot = IngredientSnapshot(reference: reference)
        self.amount = amount
    }

    /// An ingredient with only a label, as when the sender of a shared
    /// recipe had deleted its food.
    public init(snapshot: IngredientSnapshot, amount: EntryAmount) {
        self.food = nil
        self.snapshot = snapshot
        self.amount = amount
    }

    /// The draft for an existing row: its food if that still exists,
    /// otherwise the row's snapshot.
    public init(_ row: RecipeIngredient) {
        self.food = row.food
        self.snapshot = row.snapshot
        self.amount = row.amount
    }

    /// The draft for a logged entry (a meal's entry becoming an ingredient):
    /// the entry's food and amount, or, when that food was deleted, the
    /// label the entry logged (never a stale one).
    public init(entry: FoodEntry) {
        if let food = entry.food, food.modelContext != nil, !food.isDeleted {
            self.food = food
            self.snapshot = IngredientSnapshot(food: food)
        } else {
            self.food = nil
            self.snapshot = IngredientSnapshot(
                name: entry.name,
                brand: entry.brand,
                basis: entry.snapshotBasis,
                servingSizes: entry.snapshotServingSizes,
                nutrients: entry.labelNutrients,
                incomplete: entry.incompleteNutrients
            )
        }
        self.amount = entry.amount
    }

    /// One draft per entry, in logged order (`createdAt`), repeats kept
    /// separate. Quick calories entries are left out: a stated calorie
    /// number isn't a reusable ingredient.
    public static func drafts(from entries: [FoodEntry]) -> [RecipeIngredientDraft] {
        entries.filter { !$0.isQuickCalories }.sorted { $0.createdAt < $1.createdAt }.map(RecipeIngredientDraft.init(entry:))
    }

    /// The ingredient's food, unless it was deleted since, perhaps in
    /// another window while this recipe was being edited.
    public var liveFood: Food? {
        guard let food, food.modelContext != nil, !food.isDeleted else { return nil }
        return food
    }

    /// Whether the ingredient's food was deleted. A reference food not
    /// copied yet isn't.
    public var isDeleted: Bool { liveFood == nil && reference == nil }

    /// The label the recipe uses: the food's current one, or the snapshot
    /// (a reference food's label, until it is copied).
    public var label: IngredientSnapshot {
        liveFood.map(IngredientSnapshot.init(food:)) ?? snapshot
    }

    public var values: RecipeIngredientValues { label.values(amount: amount) }
}

/// Why `RecipeStore.save` refused a recipe.
public enum RecipeSaveError: Error, Equatable {
    case emptyName
    /// The recipe's servings, cooked weight or ingredients are invalid.
    case invalid([RecipeProblem])
    /// An ingredient contains the recipe, directly or through nesting.
    case loop
    /// The recipe was deleted (perhaps in another window) while it was
    /// being edited.
    case recipeDeleted
}

/// The only way to write recipes, and the path every food save and delete
/// takes so recipes containing the food are recalculated. Each helper makes
/// its changes in the caller's context without saving, so one
/// `ModelContext.edit(undoManager:_:)` around the call makes the edit and
/// its whole recalculation chain one undoable change.
@MainActor
public enum RecipeStore {
    /// The nutrition `ingredients` give, for the editor's live summary.
    public static func calculate(_ ingredients: [RecipeIngredientDraft], servings: Double?, cookedWeightGrams: Double?) -> RecipeCalculation {
        RecipeCalculator.calculate(ingredients: ingredients.map(\.values), servings: servings, cookedWeightGrams: cookedWeightGrams)
    }

    /// Foods that can be added to `recipe` (any food for a new recipe), by
    /// name: not the recipe itself, nor a recipe that contains it.
    ///
    /// - Throws: `RecipeGraphError.loop` if the stored recipe already
    ///   contains itself (after concurrent edits on two devices).
    public static func candidates(for recipe: Food?, in context: ModelContext) throws -> [Food] {
        let foods = try context.fetch(Food.byName)
        let byID = Dictionary(foods.map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
        let ids = try graph(in: context).candidates(for: recipe?.persistentModelID, among: foods.map(\.persistentModelID))
        return ids.compactMap { byID[$0] }
    }

    /// Whether `recipe` contains itself in the stored data, so it can't be
    /// recalculated until an ingredient is removed.
    public static func containsLoop(_ recipe: Food, in context: ModelContext) -> Bool {
        (try? graph(in: context).containsLoop(through: recipe.persistentModelID)) ?? false
    }

    /// Saves a new recipe (`recipe` is `nil`) or an edited one, then
    /// recalculates every recipe that contains it. Reference food
    /// ingredients are copied into the user's foods (or their existing
    /// copies reused) with `ReferenceFoodStore`, in the same edit, and the
    /// rows link to the copies. Changes nothing if it throws.
    ///
    /// `method` and `sourceURL` are the recipe's method and source link,
    /// trimmed; blank or `nil` clears them. The editor always passes the
    /// current values, so leaving them out clears a recipe's method and
    /// link.
    /// - Parameters:
    ///   - photo: The recipe's photo, a JPEG already reduced to thumbnail
    ///     size (`LabelImage.thumbnailJPEG`), or `nil` for none. Written only
    ///     when it differs, so an unchanged photo isn't uploaded again.
    ///   - rating: Whole stars from 1 to 5, or `nil` for unrated. Values
    ///     outside the range save as unrated (`RecipeRating`).
    @discardableResult
    public static func save(
        _ recipe: Food?,
        name: String,
        servings: Double?,
        cookedWeightGrams: Double?,
        photo: Data?,
        rating: Int?,
        ingredients: [RecipeIngredientDraft],
        method: String? = nil,
        sourceURL: String? = nil,
        in context: ModelContext
    ) throws(RecipeSaveError) -> Food {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw .emptyName }
        let calculation = calculate(ingredients, servings: servings, cookedWeightGrams: cookedWeightGrams)
        guard calculation.isValid, let servings else { throw .invalid(calculation.problems) }
        // Follows a recipe that undo re-created after it was deleted.
        let existing = recipe.flatMap { context.liveModel(of: $0) }
        if recipe != nil, existing == nil { throw .recipeDeleted }
        if let recipe = existing {
            let ingredientIDs = ingredients.compactMap { $0.liveFood?.persistentModelID }
            let graph = (try? graph(in: context)) ?? RecipeGraph(recipes: [])
            guard !graph.replacingIngredients(of: recipe.persistentModelID, with: ingredientIDs).containsLoop(through: recipe.persistentModelID) else {
                throw .loop
            }
        }

        // Every check has passed, so copying reference foods can't leave a
        // copy behind from a refused save.
        var newCopies: [Food] = []
        let ingredients = ingredients.map { draft in
            guard draft.liveFood == nil, let reference = draft.reference else { return draft }
            var resolved = draft
            let copy = ReferenceFoodStore.food(for: reference, in: context)
            if context.insertedModelsArray.contains(where: { $0.persistentModelID == copy.persistentModelID }) {
                newCopies.append(copy)
            }
            resolved.food = copy
            resolved.reference = nil
            return resolved
        }
        // An existing copy (made in another window, or by sync, after the
        // ingredient was chosen) may have been edited, so the totals come
        // from the copies, as the rows' snapshots do.
        let resolvedCalculation = calculate(ingredients, servings: servings, cookedWeightGrams: cookedWeightGrams)
        guard resolvedCalculation.isValid else {
            for copy in newCopies { context.delete(copy) }
            throw .invalid(resolvedCalculation.problems)
        }

        let target: Food
        if let existing {
            target = existing
        } else {
            target = Food(name: name)
            context.insert(target)
        }
        update(target, \.name, to: name)
        update(target, \.recipeServings, to: servings)
        update(target, \.recipeCookedWeightGrams, to: cookedWeightGrams)
        update(target, \.recipeMethod, to: method.nonBlankTrimmed)
        update(target, \.recipeSourceURL, to: sourceURL.nonBlankTrimmed)
        update(target, \.thumbnailData, to: photo)
        update(target, \.rating, to: RecipeRating.normalized(rating))

        let rows = target.sortedIngredients
        for (position, draft) in ingredients.enumerated() {
            let row: RecipeIngredient
            if position < rows.count {
                row = rows[position]
            } else {
                row = RecipeIngredient(snapshot: draft.label, amount: draft.amount, position: position)
                context.insert(row)
                row.recipe = target
            }
            update(row, \.position, to: position)
            update(row, \.amount, to: draft.amount)
            update(row, \.snapshot, to: draft.label)
            if row.food?.persistentModelID != draft.liveFood?.persistentModelID {
                row.food = draft.liveFood
            }
        }
        for leftover in rows.dropFirst(ingredients.count) {
            context.delete(leftover)
        }

        apply(resolvedCalculation, to: target)
        // The graph is given the new ingredients explicitly: rows deleted
        // above stay in the relationship until the context saves.
        recalculateRecipes(containing: target, in: context, ingredients: ingredients.compactMap(\.liveFood))
        return target
    }

    /// Recalculates every recipe that contains `food`, directly or through
    /// nesting, after the food was edited. Call it in the same edit as the
    /// change. Recipes in a stored loop are left as they are (the editor
    /// shows the problem); every other containing recipe is recalculated.
    public static func foodDidChange(_ food: Food, in context: ModelContext) {
        recalculateRecipes(containing: food, in: context)
    }

    /// `recipe`'s ingredient rows, in the recipe's order, whose food's
    /// current label can't convert the row's amount (HealthCore's
    /// `StaleIngredients`). Recalculation keeps those rows' previous
    /// snapshots, so the recipe's nutrition is based on an old label until
    /// the amount is fixed in the recipe editor. Rows whose food was
    /// deleted aren't stale. Derived each time, never stored, so a label
    /// change from any path (an edit, a scan, a merge, iCloud) shows.
    public static func staleIngredients(of recipe: Food) -> [RecipeIngredient] {
        guard recipe.isRecipe else { return [] }
        return recipe.sortedIngredients.filter { row in
            isStale(row, against: currentLabel(of: row))
        }
    }

    /// Deletes foods and recipes. A recipe's ingredient rows go with it.
    /// Recipes that contained a deleted food keep it as a deleted
    /// ingredient, with its snapshot, so their nutrition doesn't change and
    /// nothing needs recalculating. Logged entries keep their snapshots.
    public static func delete(_ foods: [Food], in context: ModelContext) {
        for food in foods {
            context.delete(food)
        }
    }

    /// What deleting `foods` affects: the recipes that contain them
    /// (except recipes deleted with them) and how many times they've been
    /// logged. The Foods screen asks first when `needsConfirmation`.
    /// Deleted ingredient rows, recipes and entries don't count.
    public static func deletionImpact(of foods: [Food], in context: ModelContext) -> FoodDeletionImpact<PersistentIdentifier> {
        FoodDeletionImpact(uses: foods.map { food in
            let recipes = (food.usedIn ?? []).compactMap { row -> PersistentIdentifier? in
                guard !row.isDeleted, let recipe = row.recipe, !recipe.isDeleted else { return nil }
                return recipe.persistentModelID
            }
            let logged = (food.entries ?? []).count { !$0.isDeleted }
            return .init(food: food.persistentModelID, recipes: recipes, loggedCount: logged)
        })
    }

    // MARK: Merging foods

    /// Whether merging `merged` into `kept` would make a recipe contain
    /// itself. Ingredients that use a merged food would use `kept`, and the
    /// merged foods (with their own ingredients) go, so only a loop through
    /// `kept` can appear.
    static func mergeCreatesLoop(keeping kept: Food, merging merged: [Food], in context: ModelContext) -> Bool {
        guard let stored = try? recipes(in: context) else { return false }
        let keptID = kept.persistentModelID
        let mergedIDs = Set(merged.map(\.persistentModelID))
        let graph = RecipeGraph(recipes: stored.filter { !mergedIDs.contains($0.persistentModelID) }.map { recipe in
            (recipe: recipe.persistentModelID, ingredients: recipe.sortedIngredients.compactMap { row in
                row.food.map { mergedIDs.contains($0.persistentModelID) ? keptID : $0.persistentModelID }
            })
        })
        return graph.containsLoop(through: keptID)
    }

    /// Points the recipe ingredients that use a merged food at `kept`. Part
    /// of `Food.merge`, which then recalculates the recipes containing
    /// `kept`.
    static func repointIngredients(from merged: [Food], to kept: Food) {
        for food in merged {
            // Copy first: setting the link removes the row from `usedIn`.
            for row in Array(food.usedIn ?? []) where !row.isDeleted {
                row.food = kept
            }
        }
    }

    // MARK: Recalculation

    /// The stored recipes' ingredient links.
    static func graph(in context: ModelContext) throws -> RecipeGraph<PersistentIdentifier> {
        try graph(of: recipes(in: context))
    }

    private static func graph(of recipes: [Food]) -> RecipeGraph<PersistentIdentifier> {
        RecipeGraph(recipes: recipes.map { recipe in
            (recipe: recipe.persistentModelID, ingredients: recipe.sortedIngredients.compactMap { $0.food?.persistentModelID })
        })
    }

    private static func recipes(in context: ModelContext) throws -> [Food] {
        try context.fetch(FetchDescriptor<Food>(
            predicate: #Predicate { $0.recipeServings != nil },
            sortBy: [SortDescriptor(\.createdAt)]
        ))
    }

    /// - Parameter ingredients: `food`'s ingredients when it is a recipe
    ///   just saved, in place of what its relationship holds.
    private static func recalculateRecipes(containing food: Food, in context: ModelContext, ingredients: [Food]? = nil) {
        do {
            let recipes = try recipes(in: context)
            let byID = Dictionary(recipes.map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
            var graph = graph(of: recipes)
            if let ingredients {
                graph = graph.replacingIngredients(of: food.persistentModelID, with: ingredients.map(\.persistentModelID))
            }
            let update = graph.updateOrder(after: food.persistentModelID)
            if !update.inLoop.isEmpty {
                logger.error("\(update.inLoop.count, privacy: .public) recipes contain themselves and weren’t recalculated")
            }
            for id in update.order {
                if let recipe = byID[id] {
                    recalculate(recipe)
                }
            }
        } catch {
            logger.error("Couldn’t recalculate the recipes containing a food: \(error, privacy: .public)")
        }
    }

    /// Refreshes `recipe`'s ingredient snapshots from their foods and
    /// recalculates it. An ingredient whose food's new label can't scale
    /// its amount keeps its previous snapshot, so the recipe never silently
    /// loses an ingredient; Foods (`staleIngredients(of:)`) and the editor
    /// flag it.
    private static func recalculate(_ recipe: Food) {
        let rows = recipe.sortedIngredients
        for row in rows {
            guard let fresh = currentLabel(of: row), !isStale(row, against: fresh) else { continue }
            update(row, \.snapshot, to: fresh)
        }
        let calculation = RecipeCalculator.calculate(
            ingredients: rows.map { $0.snapshot.values(amount: $0.amount) },
            servings: recipe.recipeServings,
            cookedWeightGrams: recipe.recipeCookedWeightGrams
        )
        guard !calculation.problems.contains(.invalidServings), !calculation.problems.contains(.invalidCookedWeight) else { return }
        apply(calculation, to: recipe)
    }

    /// The row's food's current name and label, or `nil` when the food was
    /// deleted.
    private static func currentLabel(of row: RecipeIngredient) -> IngredientSnapshot? {
        guard let food = row.food, food.modelContext != nil, !food.isDeleted else { return nil }
        return IngredientSnapshot(food: food)
    }

    /// The one rule for whether a row keeps its snapshot on recalculation
    /// and is flagged in Foods.
    private static func isStale(_ row: RecipeIngredient, against label: IngredientSnapshot?) -> Bool {
        StaleIngredients.isStale(row.amount, basis: label?.basis, servings: label?.servingSizes ?? [])
    }

    /// Writes a calculation's per-serving values into the recipe's label.
    private static func apply(_ calculation: RecipeCalculation, to recipe: Food) {
        var changed = false
        changed = update(recipe, \.labelBasis, to: calculation.basis) || changed
        changed = update(recipe, \.servingSizes, to: []) || changed
        changed = update(recipe, \.nutrients, to: calculation.perServing) || changed
        changed = update(recipe, \.incompleteNutrients, to: calculation.incomplete) || changed
        if changed {
            recipe.modifiedAt = .now
        }
    }

    /// Sets a value only when it differs, so unchanged rows and recipes stay
    /// out of the undo record and out of iCloud. Returns whether it changed.
    @discardableResult
    private static func update<Model: AnyObject, Value: Equatable>(_ model: Model, _ keyPath: ReferenceWritableKeyPath<Model, Value>, to value: Value) -> Bool {
        guard model[keyPath: keyPath] != value else { return false }
        model[keyPath: keyPath] = value
        return true
    }
}

private extension Optional where Wrapped == String {
    /// The text without surrounding whitespace, or `nil` when that leaves
    /// nothing.
    var nonBlankTrimmed: String? {
        guard let trimmed = self?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

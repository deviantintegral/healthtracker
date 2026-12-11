import Foundation
import HealthCore
import Observation

/// An ingredient as the recipe editor's model sees it. The app's ingredient
/// draft adopts it, and keeps reading its food's current label, so a food
/// edited in another window still changes the open editor.
public protocol RecipeEditorIngredient: Identifiable where ID == UUID {
    /// The label and amount the calculation uses.
    var values: RecipeIngredientValues { get }
    /// The amount used. The model sets it when the user edits it.
    var amount: EntryAmount { get set }
    /// Identifies the stored food, or `nil` when it was deleted or isn't
    /// stored yet. Compared with the saved recipe's rows.
    var storedFoodKey: AnyHashable? { get }
    /// A reference food that is copied into the user's foods on Save.
    var isUncopiedReference: Bool { get }
}

/// An imported line that still needs a food.
public protocol RecipeUnmatchedLine: Identifiable where ID == UUID {
    /// The line as written, for the "From ..." caption once it has a food.
    var text: String { get }
}

/// An imported ingredient line: matched to an ingredient, or left for the
/// user.
public enum RecipeImportedRow<Ingredient, Unmatched> {
    case matched(Ingredient, line: String)
    case unmatched(Unmatched)
}

/// The saved recipe as plain values, to tell whether the form has changed.
public struct SavedRecipe: Equatable {
    public struct Row: Equatable {
        public var foodKey: AnyHashable?
        public var amount: EntryAmount

        public init(foodKey: AnyHashable?, amount: EntryAmount) {
            self.foodKey = foodKey
            self.amount = amount
        }
    }

    public var name: String
    public var servings: Double?
    public var cookedWeightGrams: Double?
    public var photo: Data?
    public var rating: Int?
    public var method: String?
    public var sourceURL: String?
    public var rows: [Row]

    public init(
        name: String, servings: Double?, cookedWeightGrams: Double?, photo: Data?,
        rating: Int?, method: String?, sourceURL: String?, rows: [Row]
    ) {
        self.name = name
        self.servings = servings
        self.cookedWeightGrams = cookedWeightGrams
        self.photo = photo
        self.rating = RecipeRating.normalized(rating)
        self.method = method
        self.sourceURL = sourceURL
        self.rows = rows
    }
}

/// What Save hands to `RecipeStore.save`, which the view calls inside its
/// undoable edit.
public struct RecipeSaveValues<Ingredient> {
    public var name: String
    public var servings: Double?
    public var cookedWeightGrams: Double?
    public var photo: Data?
    public var rating: Int?
    public var ingredients: [Ingredient]
    public var method: String
    /// The normalised link, or `nil` for none.
    public var sourceURL: String?
}

/// The recipe editor's state and rules: the form's values, what the live
/// nutrition summary says, when Save is enabled, whether the form differs
/// from the saved recipe, ingredient order, the review of an imported
/// recipe, the photo load and the suggested name. The view draws it and owns
/// the navigation, pickers, focus, words and the write.
///
/// - `Ingredient`: the app's ingredient draft.
/// - `Unmatched`: the app's imported line without a food.
@MainActor @Observable
public final class RecipeEditorModel<Ingredient: RecipeEditorIngredient, Unmatched: RecipeUnmatchedLine> {
    public typealias ImportedRow = RecipeImportedRow<Ingredient, Unmatched>

    public var name: String
    public var servings: Double?
    public var cookedWeightGrams: Double?
    public var method: String
    public var sourceLink: String
    public var rating: Int?
    public private(set) var ingredients: [Ingredient]
    /// The dish's photo as it will be stored.
    public private(set) var photo: Data?
    /// Imported lines still without a food.
    public private(set) var unmatched: [Unmatched] = []
    /// The line each matched imported ingredient came from, by ingredient ID.
    public private(set) var importedLines: [UUID: String] = [:]

    @ObservationIgnored private let saved: SavedRecipe?
    /// The meal's default name, when the recipe starts from a meal.
    @ObservationIgnored private let mealName: String?
    /// Every imported line's place in the recipe, by ingredient or unmatched
    /// ID, so a line resolved later goes back to its place.
    @ObservationIgnored private var order: [UUID: Int] = [:]
    @ObservationIgnored private var photoLoad: UUID?
    @ObservationIgnored private var nameSuggestionAsked = false

    /// - Parameters:
    ///   - saved: The recipe being edited, or `nil` for a new one.
    ///   - ingredients: The starting ingredients, before any `importedRows`.
    ///   - importedRows: An import to review, in the recipe's order.
    ///   - mealName: The default name of a recipe made from a meal.
    public init(
        saved: SavedRecipe? = nil,
        name: String = "",
        servings: Double? = nil,
        cookedWeightGrams: Double? = nil,
        ingredients: [Ingredient] = [],
        importedRows: [ImportedRow] = [],
        method: String = "",
        sourceLink: String = "",
        photo: Data? = nil,
        rating: Int? = nil,
        mealName: String? = nil
    ) {
        self.saved = saved
        self.name = name
        self.servings = servings
        self.cookedWeightGrams = cookedWeightGrams
        self.ingredients = ingredients
        self.method = method
        self.sourceLink = sourceLink
        self.photo = photo
        self.rating = RecipeRating.normalized(rating)
        self.mealName = mealName
        for (position, row) in importedRows.enumerated() {
            switch row {
            case .matched(let ingredient, let line):
                self.ingredients.append(ingredient)
                importedLines[ingredient.id] = line
                order[ingredient.id] = position
            case .unmatched(let item):
                unmatched.append(item)
                order[item.id] = position
            }
        }
    }

    // MARK: Nutrition and Save

    /// The live summary, from HealthCore's calculator.
    public var calculation: RecipeCalculation {
        RecipeCalculator.calculate(ingredients: ingredients.map(\.values), servings: servings, cookedWeightGrams: cookedWeightGrams)
    }

    /// Save waits for a photo still loading, for every imported line to have
    /// a food or be removed, and for a valid link (or none).
    public var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && calculation.isValid && photoLoad == nil
            && unmatched.isEmpty && RecipeLink.parse(sourceLink) != .invalid
    }

    /// Whether the form differs from the saved recipe, so Share (which sends
    /// the saved recipe) is offered only when they match. A new recipe has
    /// nothing saved to share.
    public var hasUnsavedChanges: Bool {
        guard let saved else { return true }
        guard ingredients.count == saved.rows.count else { return true }
        for (ingredient, row) in zip(ingredients, saved.rows) {
            if ingredient.isUncopiedReference || ingredient.storedFoodKey != row.foodKey || ingredient.amount != row.amount {
                return true
            }
        }
        return name.trimmingCharacters(in: .whitespacesAndNewlines) != saved.name
            || servings != saved.servings
            || cookedWeightGrams != saved.cookedWeightGrams
            || photo != saved.photo
            || rating != saved.rating
            || Self.blankToNil(method) != Self.blankToNil(saved.method)
            || (RecipeLink.normalized(sourceLink) ?? Self.blankToNil(sourceLink)) != Self.blankToNil(saved.sourceURL)
    }

    /// The values to save, or `nil` while Save is disabled.
    public func saveValues() -> RecipeSaveValues<Ingredient>? {
        guard canSave else { return nil }
        return RecipeSaveValues(
            name: name, servings: servings, cookedWeightGrams: cookedWeightGrams,
            photo: photo, rating: rating, ingredients: ingredients,
            method: method, sourceURL: RecipeLink.normalized(sourceLink)
        )
    }

    private static func blankToNil(_ text: String?) -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    // MARK: Ingredients

    public func addIngredient(_ ingredient: Ingredient) {
        ingredients.append(ingredient)
    }

    public func setAmount(_ amount: EntryAmount, ofIngredient id: UUID) {
        guard let index = ingredients.firstIndex(where: { $0.id == id }) else { return }
        ingredients[index].amount = amount
    }

    public func canMoveUp(_ id: UUID) -> Bool {
        ingredients.firstIndex { $0.id == id }.map { $0 > 0 } ?? false
    }

    public func canMoveDown(_ id: UUID) -> Bool {
        ingredients.firstIndex { $0.id == id }.map { $0 < ingredients.count - 1 } ?? false
    }

    /// Swaps an ingredient with its neighbour: -1 is up, 1 is down.
    public func moveIngredient(_ id: UUID, by offset: Int) {
        guard let index = ingredients.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard ingredients.indices.contains(target) else { return }
        ingredients.swapAt(index, target)
    }

    /// A drag in the list, with the meaning of a list's move handler.
    public func moveIngredients(from source: IndexSet, to destination: Int) {
        let moving = source.map { ingredients[$0] }
        let before = source.filter { $0 < destination }.count
        for index in source.reversed() { ingredients.remove(at: index) }
        ingredients.insert(contentsOf: moving, at: destination - before)
    }

    public func removeIngredient(_ id: UUID) {
        ingredients.removeAll { $0.id == id }
    }

    /// A swipe in the list, with the meaning of a list's delete handler.
    public func removeIngredients(at offsets: IndexSet) {
        for index in offsets.reversed() { ingredients.remove(at: index) }
    }

    // MARK: Imported lines

    /// Replaces an unmatched line with the ingredient chosen for it, at the
    /// line's place in the recipe, and remembers the line for its caption.
    public func resolve(_ id: UUID, with ingredient: Ingredient) {
        guard let index = unmatched.firstIndex(where: { $0.id == id }) else { return }
        let item = unmatched.remove(at: index)
        let position = order[id] ?? Int.max
        let insertAt = ingredients.firstIndex { (order[$0.id] ?? Int.max) > position } ?? ingredients.count
        ingredients.insert(ingredient, at: insertAt)
        importedLines[ingredient.id] = item.text
        order[ingredient.id] = position
    }

    /// Drops an unmatched line without giving it a food.
    public func removeUnmatched(_ id: UUID) {
        unmatched.removeAll { $0.id == id }
    }

    // MARK: Photo

    /// Whether a photo is still loading from Photos.
    public var isLoadingPhoto: Bool { photoLoad != nil }

    /// Starts a load, dropping any earlier one. Pass the token to
    /// `finishPhotoLoad`.
    public func beginPhotoLoad() -> UUID {
        let token = UUID()
        photoLoad = token
        return token
    }

    /// Ends a load. Returns whether it was still the current one; a stale
    /// load is ignored, so a slow one can't replace a later photo.
    public func finishPhotoLoad(_ token: UUID) -> Bool {
        guard photoLoad == token else { return false }
        photoLoad = nil
        return true
    }

    /// Keeps a thumbnail the app made, and drops any load still running.
    public func setPhoto(_ thumbnail: Data) {
        photo = thumbnail
        photoLoad = nil
    }

    public func removePhoto() {
        photo = nil
        photoLoad = nil
    }

    // MARK: Suggested name

    /// Whether the name is still the meal's default.
    public var nameIsMealDefault: Bool { mealName != nil && name == mealName }

    /// Whether to ask for a dish name: only for a new recipe made from a
    /// meal, and once, though the view's task may run again.
    public func beginNameSuggestion() -> Bool {
        guard mealName != nil, saved == nil, !nameSuggestionAsked else { return false }
        nameSuggestionAsked = true
        return true
    }

    /// Puts the answer in the name field if it is usable and the user hasn't
    /// changed the default name. Returns whether it did.
    @discardableResult
    public func applyNameSuggestion(_ answer: String?) -> Bool {
        guard let mealName, let replacement = RecipeNameSuggestion.replacement(for: answer, current: name, defaultName: mealName) else { return false }
        name = replacement
        return true
    }
}

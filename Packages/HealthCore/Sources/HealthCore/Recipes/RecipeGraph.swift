/// The stored data contains a loop: a recipe that contains itself, which
/// two devices can create by each adding a recipe to the other before they
/// sync. Recalculation stops for the recipes involved until the user
/// removes an ingredient.
public enum RecipeGraphError: Error, Equatable, Sendable {
    case loop
}

/// Which foods each recipe contains, by identifier. Answers the loop check,
/// which foods can be added to a recipe, and the order to recalculate
/// recipes in after a food changes.
///
/// Every walk keeps a visited set, so it terminates even when the stored
/// data already contains a loop.
public struct RecipeGraph<ID: Hashable & Sendable>: Sendable {
    /// Recipes in a stable order, so results are deterministic.
    private let recipes: [ID]
    private let ingredients: [ID: [ID]]
    private let usedIn: [ID: [ID]]

    /// - Parameter recipes: each recipe with the foods it directly
    ///   contains (recipes or not). Ingredients whose food was deleted are
    ///   left out.
    public init(recipes: [(recipe: ID, ingredients: [ID])]) {
        var order: [ID] = []
        var ingredients: [ID: [ID]] = [:]
        var usedIn: [ID: [ID]] = [:]
        for (recipe, foods) in recipes {
            if ingredients[recipe] == nil { order.append(recipe) }
            ingredients[recipe, default: []].append(contentsOf: foods)
            for food in foods where !(usedIn[food]?.contains(recipe) ?? false) {
                usedIn[food, default: []].append(recipe)
            }
        }
        self.recipes = order
        self.ingredients = ingredients
        self.usedIn = usedIn
    }

    /// The same graph with `recipe`'s ingredients replaced, for checking an
    /// edit before it's saved.
    public func replacingIngredients(of recipe: ID, with foods: [ID]) -> RecipeGraph {
        var entries = recipes.filter { $0 != recipe }.map { (recipe: $0, ingredients: ingredients[$0] ?? []) }
        entries.append((recipe: recipe, ingredients: foods))
        return RecipeGraph(recipes: entries)
    }

    /// Whether `recipe` contains itself, directly or through nesting.
    public func containsLoop(through recipe: ID) -> Bool {
        reaches(recipe, from: ingredients[recipe] ?? [])
    }

    /// Whether `food` can be added to `recipe`: not when it is the recipe or
    /// contains it, directly or through nesting. A recipe not in the graph
    /// yet (being created) contains nothing.
    ///
    /// - Throws: `RecipeGraphError.loop` if `recipe` already contains itself.
    public func canAdd(_ food: ID, to recipe: ID) throws(RecipeGraphError) -> Bool {
        guard !containsLoop(through: recipe) else { throw .loop }
        return food != recipe && !reaches(recipe, from: [food])
    }

    /// The foods in `foods` that can be added to `recipe` (all of them for
    /// a new recipe, `nil`), in their given order.
    ///
    /// - Throws: `RecipeGraphError.loop` if `recipe` already contains itself.
    public func candidates(for recipe: ID?, among foods: [ID]) throws(RecipeGraphError) -> [ID] {
        guard let recipe else { return foods }
        guard !containsLoop(through: recipe) else { throw .loop }
        let excluded = ancestors(of: recipe).union([recipe])
        return foods.filter { !excluded.contains($0) }
    }

    /// Every recipe that contains `food`, directly or through nesting,
    /// ordered so each comes after the recipes it contains. Recalculating in
    /// this order uses each nested recipe's new values.
    ///
    /// - Throws: `RecipeGraphError.loop` if any of those recipes contains
    ///   itself, because no such order exists.
    public func updateOrder(after food: ID) throws(RecipeGraphError) -> [ID] {
        let affected = ancestors(of: food)
        var state: [ID: Bool] = [:] // false: in progress, true: done
        var order: [ID] = []

        func visit(_ recipe: ID) throws(RecipeGraphError) {
            switch state[recipe] {
            case true?: return
            case false?: throw .loop
            case nil: break
            }
            state[recipe] = false
            for ingredient in ingredients[recipe] ?? [] where affected.contains(ingredient) {
                try visit(ingredient)
            }
            state[recipe] = true
            order.append(recipe)
        }

        for recipe in recipes where affected.contains(recipe) {
            try visit(recipe)
        }
        return order
    }

    /// Recipes that contain `food`, directly or through nesting.
    private func ancestors(of food: ID) -> Set<ID> {
        var found = Set<ID>()
        var pending = usedIn[food] ?? []
        while let recipe = pending.popLast() {
            guard found.insert(recipe).inserted else { continue }
            pending.append(contentsOf: usedIn[recipe] ?? [])
        }
        return found
    }

    /// Whether `target` is among `start` or anything they contain.
    private func reaches(_ target: ID, from start: [ID]) -> Bool {
        var seen = Set<ID>()
        var pending = start
        while let food = pending.popLast() {
            if food == target { return true }
            guard seen.insert(food).inserted else { continue }
            pending.append(contentsOf: ingredients[food] ?? [])
        }
        return false
    }
}

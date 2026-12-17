/// What deleting some foods (recipes included) affects, and whether to ask
/// first: a food is "in use" when a recipe that isn't being deleted with it
/// contains it, or when it has been logged.
///
/// Nothing numeric is lost either way (a recipe keeps a deleted ingredient
/// with its values, and logged foods keep theirs), but the recipes lose the
/// link and Recents, Favourites and Log Again lose the food, so a food in
/// use is confirmed before it's deleted.
public struct FoodDeletionImpact<ID: Hashable & Sendable>: Equatable, Sendable {
    /// One food being deleted, with what uses it.
    public struct Use: Equatable, Sendable {
        public let food: ID
        /// Recipes that contain the food, through ingredients that aren't
        /// deleted.
        public let recipes: [ID]
        /// How many logged foods (not deleted) are this food.
        public let loggedCount: Int

        public init(food: ID, recipes: [ID], loggedCount: Int) {
            self.food = food
            self.recipes = recipes
            self.loggedCount = loggedCount
        }
    }

    /// How many foods are being deleted.
    public let foodCount: Int
    /// Distinct recipes, not themselves being deleted, that contain any of
    /// the foods.
    public let recipeCount: Int
    /// How many times the foods have been logged, in all.
    public let loggedCount: Int

    /// - Parameter uses: one per food being deleted.
    public init(uses: [Use]) {
        let deleting = Set(uses.map(\.food))
        let recipes = Set(uses.flatMap(\.recipes)).subtracting(deleting)
        foodCount = deleting.count
        recipeCount = recipes.count
        loggedCount = uses.reduce(0) { $0 + max($1.loggedCount, 0) }
    }

    /// Whether to ask before deleting.
    public var needsConfirmation: Bool {
        recipeCount > 0 || loggedCount > 0
    }
}

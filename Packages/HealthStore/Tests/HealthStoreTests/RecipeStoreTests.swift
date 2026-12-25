import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Recipes through `RecipeStore`: saving, nesting, recalculation after an
/// ingredient changes, deletion and undo. Checks read the store through a
/// second context, so they see what was saved.
@MainActor
struct RecipeStoreTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let undoManager = UndoManager()

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
        context = ModelContext(container)
        undoManager.groupsByEvent = false
    }

    private func edit(_ body: () throws -> Void) rethrows {
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        try context.edit(undoManager: undoManager, body)
    }

    /// The stored food named `name`, read through a new context.
    private func stored(_ name: String) throws -> Food {
        let foods = try ModelContext(container).fetch(Food.byName)
        return try #require(foods.first { $0.name == name }, "no food named \(name)")
    }

    /// The stored reference food copies, read through a new context.
    private func copies() throws -> [Food] {
        try ModelContext(container).fetch(FetchDescriptor<Food>(predicate: #Predicate { $0.referenceID != nil }))
    }

    private func energy(_ name: String) throws -> Double? {
        try stored(name).nutrients[.energy]
    }

    private func approximately(_ a: Double?, _ b: Double) -> Bool {
        guard let a else { return false }
        return abs(a - b) < 1e-9
    }

    /// 1 cup (200 g) of cooked lentils; states fat.
    private func lentils() -> Food {
        Food(
            name: "Lentils, cooked",
            labelBasis: .serving(ServingSize(name: "1 cup", grams: 200)),
            nutrients: NutrientValues([.energy: 230, .protein: 18, .totalFat: 0.8])
        )
    }

    /// ½ cup (125 g) of tomato sauce; doesn't state fat.
    private func tomatoSauce() -> Food {
        Food(
            name: "Tomato sauce",
            labelBasis: .serving(ServingSize(name: "½ cup", grams: 125)),
            nutrients: NutrientValues([.energy: 50, .protein: 2])
        )
    }

    /// 1 cup (140 g) of cooked spaghetti.
    private func spaghetti() -> Food {
        Food(
            name: "Spaghetti, cooked",
            labelBasis: .serving(ServingSize(name: "1 cup", grams: 140)),
            nutrients: NutrientValues([.energy: 220, .protein: 8, .totalFat: 1.3])
        )
    }

    private func one(_ food: Food, _ count: Double = 1) -> RecipeIngredientDraft {
        guard case .serving(let serving) = food.labelBasis else {
            return RecipeIngredientDraft(food: food, amount: .grams(100 * count))
        }
        return RecipeIngredientDraft(food: food, amount: .servings(count, servingName: serving.name))
    }

    private func recipeServing(_ count: Double = 1) -> EntryAmount {
        .servings(count, servingName: RecipeCalculator.servingName)
    }

    /// Lentil sauce (2 servings: lentils and tomato sauce) inside Lentil
    /// pasta (1 serving: spaghetti and one serving of the sauce).
    private func makeNestedRecipes() throws -> (lentils: Food, sauce: Food, spaghetti: Food, lentilSauce: Food, pasta: Food) {
        let lentils = lentils(), sauce = tomatoSauce(), spaghetti = spaghetti()
        var lentilSauce: Food!
        var pasta: Food!
        try edit {
            for food in [lentils, sauce, spaghetti] {
                context.insert(food)
            }
            lentilSauce = try RecipeStore.save(nil, name: "Lentil sauce", servings: 2, cookedWeightGrams: 650, photo: nil, rating: nil, ingredients: [one(lentils, 2), one(sauce, 2)], in: context)
            pasta = try RecipeStore.save(
                nil, name: "Lentil pasta", servings: 1, cookedWeightGrams: nil,
                photo: nil, rating: nil, ingredients: [one(spaghetti), RecipeIngredientDraft(food: lentilSauce, amount: recipeServing())],
                in: context
            )
        }
        return (lentils, sauce, spaghetti, lentilSauce, pasta)
    }

    /// A second lentils food, as a scan or typing might add, at 300 kcal.
    private func duplicateLentils() -> Food {
        Food(
            name: "Lentils",
            labelBasis: .serving(ServingSize(name: "1 cup", grams: 200)),
            nutrients: NutrientValues([.energy: 300, .protein: 18])
        )
    }

    @Test func mergingFoodsRepointsRecipeIngredientsAndRecalculatesUndoably() throws {
        let recipes = try makeNestedRecipes()
        let duplicate = duplicateLentils()
        try edit {
            context.insert(duplicate)
            try RecipeStore.save(nil, name: "Lentil salad", servings: 1, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [one(duplicate)], in: context)
        }
        #expect(approximately(try energy("Lentil salad"), 300))

        let plan = FoodMerge(keeping: recipes.lentils, merging: [recipes.lentils, duplicate])
        #expect(!plan.createsLoop)
        #expect(plan.repointedIngredientCount == 1)
        edit { Food.merge(plan, in: context) }
        // The salad uses the kept lentils now, and is recalculated.
        let salad = try stored("Lentil salad")
        #expect(salad.sortedIngredients.map { $0.food?.name } == ["Lentils, cooked"])
        #expect(approximately(salad.nutrients[.energy], 230))
        #expect(try stored("Lentils, cooked").usedIn?.count == 2)

        // One undo brings back the duplicate, the link and the nutrition.
        undoManager.undo()
        let restored = try stored("Lentil salad")
        #expect(restored.sortedIngredients.map { $0.food?.name } == ["Lentils"])
        #expect(approximately(restored.nutrients[.energy], 300))
    }

    @Test func aMergeThatWouldMakeARecipeContainItselfChangesNothing() throws {
        let recipes = try makeNestedRecipes()
        // The sauce contains the lentils; the pasta contains the sauce.
        #expect(FoodMerge(keeping: recipes.lentilSauce, merging: [recipes.lentils]).createsLoop)
        #expect(FoodMerge(keeping: recipes.pasta, merging: [recipes.lentils]).createsLoop)
        // Keeping the sauce for the spaghetti only nests it in the pasta twice.
        #expect(!FoodMerge(keeping: recipes.lentilSauce, merging: [recipes.spaghetti]).createsLoop)

        let looping = FoodMerge(keeping: recipes.pasta, merging: [recipes.lentils])
        edit { Food.merge(looping, in: context) }
        #expect(try stored("Lentils, cooked").usedIn?.count == 1)
        #expect(try stored("Lentil sauce").sortedIngredients.map { $0.food?.name } == ["Lentils, cooked", "Tomato sauce"])
        #expect(approximately(try energy("Lentil pasta"), 500))
    }

    @Test func updateExistingRecalculatesRecipesAndRecipesAreNeverDuplicates() throws {
        let recipes = try makeNestedRecipes()
        edit {
            recipes.lentils.replaceLabel(
                basis: recipes.lentils.labelBasis,
                servingSizes: recipes.lentils.servingSizes,
                nutrients: NutrientValues([.energy: 330, .protein: 18, .totalFat: 0.8]),
                thumbnailData: nil
            )
        }
        #expect(approximately(try energy("Lentil sauce"), 380))
        #expect(approximately(try energy("Lentil pasta"), 600))

        // A draft that matches a recipe exactly still doesn't offer it.
        let candidates = try Food.duplicateCandidates(for: recipes.lentilSauce.matchDescription, in: context)
        #expect(!candidates.contains { $0.food.isRecipe })
    }

    @Test func aRecipeIsAPerServingFoodThatLogsLikeAnyOther() throws {
        let recipes = try makeNestedRecipes()
        // Lentil sauce: (460 + 100) kcal ÷ 2 servings, 325 g each.
        let sauce = try stored("Lentil sauce")
        #expect(sauce.isRecipe)
        #expect(sauce.recipeServings == 2)
        #expect(approximately(sauce.nutrients[.energy], 280))
        #expect(sauce.labelBasis == .serving(ServingSize(name: RecipeCalculator.servingName, grams: 325, kind: .serving)))
        #expect(sauce.incompleteNutrients == [.totalFat])
        #expect(sauce.sortedIngredients.map(\.snapshot.name) == ["Lentils, cooked", "Tomato sauce"])
        // Lentil pasta: 220 + 280.
        #expect(approximately(try energy("Lentil pasta"), 500))
        #expect(try stored("Lentil pasta").incompleteNutrients == [.totalFat])

        // A logged portion snapshots the per-serving values and copies the
        // incomplete list, so the day's totals flag fat.
        let meal = Meal(mealType: .dinner)
        try edit {
            context.insert(meal)
            let entry = try FoodEntry.make(food: recipes.pasta, amount: recipeServing())
            context.insert(entry)
            entry.meal = meal
            // Grams need a cooked weight: the sauce has one, the pasta not.
            #expect(throws: ScalingError.self) { try FoodEntry.make(food: recipes.pasta, amount: .grams(100)) }
            let sauceEntry = try FoodEntry.make(food: recipes.lentilSauce, amount: .grams(130))
            context.insert(sauceEntry)
            sauceEntry.meal = meal
        }
        let summary = try DaySummary.load(day: meal.loggedDay, in: ModelContext(container))
        #expect(approximately(summary.eatenKilocalories, 500 + 112))
        #expect(summary.nutrition.incomplete == [.totalFat])
    }

    @Test func editingAnIngredientRecalculatesEveryRecipeContainingItButNotLoggedEntries() throws {
        let recipes = try makeNestedRecipes()
        let meal = Meal(mealType: .dinner)
        try edit {
            context.insert(meal)
            let entry = try FoodEntry.make(food: recipes.pasta, amount: recipeServing())
            context.insert(entry)
            entry.meal = meal
        }

        // The tomato sauce gets fat and 30 kcal more per serving.
        edit {
            recipes.sauce.nutrients = NutrientValues([.energy: 80, .protein: 2, .totalFat: 0.5])
            RecipeStore.foodDidChange(recipes.sauce, in: context)
        }
        // (460 + 160) ÷ 2, then 220 + 310.
        #expect(approximately(try energy("Lentil sauce"), 310))
        #expect(approximately(try energy("Lentil pasta"), 530))
        #expect(try stored("Lentil sauce").incompleteNutrients.isEmpty)
        #expect(try stored("Lentil pasta").incompleteNutrients.isEmpty)

        // The logged portion keeps what was eaten.
        let entries = try ModelContext(container).fetch(FetchDescriptor<FoodEntry>())
        #expect(entries.map(\.nutrients[.energy]) == [500])
        #expect(entries.map(\.incompleteNutrients) == [[.totalFat]])

        // Renaming a nested recipe refreshes its row's name in the outer one.
        try edit {
            try RecipeStore.save(
                recipes.lentilSauce, name: "Red lentil sauce", servings: 2, cookedWeightGrams: 650,
                photo: nil, rating: nil, ingredients: recipes.lentilSauce.sortedIngredients.map(RecipeIngredientDraft.init), in: context
            )
        }
        #expect(try stored("Lentil pasta").sortedIngredients.map(\.snapshot.name) == ["Spaghetti, cooked", "Red lentil sauce"])
    }

    @Test func oneUndoRevertsAnEditAndItsWholeRecalculationChain() throws {
        let recipes = try makeNestedRecipes()
        edit {
            recipes.lentils.nutrients = NutrientValues([.energy: 330, .protein: 18, .totalFat: 0.8])
            RecipeStore.foodDidChange(recipes.lentils, in: context)
        }
        #expect(approximately(try energy("Lentil sauce"), 380))
        #expect(approximately(try energy("Lentil pasta"), 600))

        undoManager.undo()
        #expect(try energy("Lentils, cooked") == 230)
        #expect(approximately(try energy("Lentil sauce"), 280))
        #expect(approximately(try energy("Lentil pasta"), 500))
        #expect(try stored("Lentil sauce").sortedIngredients.first?.snapshot.nutrients[.energy] == 230)

        undoManager.redo()
        #expect(approximately(try energy("Lentil pasta"), 600))
    }

    @Test func editingARecipesIngredientsReusesAndRemovesRowsAndUndoes() throws {
        let recipes = try makeNestedRecipes()
        // Drop the tomato sauce, use 3 cups of lentils.
        try edit {
            try RecipeStore.save(
                recipes.lentilSauce, name: "Lentil sauce", servings: 2, cookedWeightGrams: nil,
                photo: nil, rating: nil, ingredients: [one(recipes.lentils, 3)], in: context
            )
        }
        #expect(approximately(try energy("Lentil sauce"), 345))
        #expect(approximately(try energy("Lentil pasta"), 565))
        #expect(try stored("Lentil sauce").labelBasis == .serving(ServingSize(name: RecipeCalculator.servingName, kind: .serving)))
        #expect(try ModelContext(container).fetchCount(FetchDescriptor<RecipeIngredient>()) == 3)

        undoManager.undo()
        let sauce = try stored("Lentil sauce")
        #expect(sauce.sortedIngredients.map(\.amount) == [.servings(2, servingName: "1 cup"), .servings(2, servingName: "½ cup")])
        #expect(sauce.recipeCookedWeightGrams == 650)
        #expect(approximately(sauce.nutrients[.energy], 280))
        #expect(approximately(try energy("Lentil pasta"), 500))
    }

    @Test func aRecipesPhotoAndRatingSaveWithItAndUndoAsOneChange() throws {
        let recipes = try makeNestedRecipes()
        let photo = Data([0xFF, 0xD8, 0xFF, 0xD9])
        let drafts = recipes.lentilSauce.sortedIngredients.map(RecipeIngredientDraft.init)
        func save(photo: Data?, rating: Int?) throws {
            try RecipeStore.save(
                recipes.lentilSauce, name: "Lentil sauce", servings: 2, cookedWeightGrams: 650,
                photo: photo, rating: rating, ingredients: drafts, in: context
            )
        }

        try edit { try save(photo: photo, rating: 4) }
        #expect(try stored("Lentil sauce").thumbnailData == photo)
        #expect(try stored("Lentil sauce").rating == 4)
        // Only the photo and rating changed: the nutrition is as it was.
        #expect(approximately(try energy("Lentil sauce"), 280))

        // Saving the same values writes nothing, so the photo isn't
        // uploaded to iCloud again.
        try save(photo: photo, rating: 4)
        #expect(!recipes.lentilSauce.hasChanges)
        #expect(!context.hasChanges)

        // A rating outside 1-5 saves as unrated; no photo removes it.
        try edit { try save(photo: nil, rating: 9) }
        #expect(try stored("Lentil sauce").thumbnailData == nil)
        #expect(try stored("Lentil sauce").rating == nil)

        // Each save is one undoable change.
        undoManager.undo()
        #expect(try stored("Lentil sauce").thumbnailData == photo)
        #expect(try stored("Lentil sauce").rating == 4)
        undoManager.undo()
        #expect(try stored("Lentil sauce").thumbnailData == nil)
        #expect(try stored("Lentil sauce").rating == nil)
    }

    @Test func deletingAnIngredientKeepsTheRecipesNutritionThroughItsSnapshot() throws {
        let recipes = try makeNestedRecipes()
        edit { RecipeStore.delete([recipes.sauce], in: context) }
        let sauce = try stored("Lentil sauce")
        let rows = sauce.sortedIngredients
        #expect(rows.map(\.snapshot.name) == ["Lentils, cooked", "Tomato sauce"])
        #expect(rows.map { $0.food == nil } == [false, true])
        #expect(approximately(sauce.nutrients[.energy], 280))

        // The editor keeps the deleted ingredient, and saving still works.
        let drafts = rows.map(RecipeIngredientDraft.init)
        #expect(drafts.map(\.isDeleted) == [false, true])
        #expect(RecipeStore.calculate(drafts, servings: 2, cookedWeightGrams: nil).isValid)

        // Undoing the deletion links the row to the food again.
        undoManager.undo()
        #expect(try stored("Lentil sauce").sortedIngredients.map { $0.food?.name } == ["Lentils, cooked", "Tomato sauce"])
    }

    @Test func deletingARecipeDeletesItsRowsButKeepsEntriesAndOuterRecipes() throws {
        let recipes = try makeNestedRecipes()
        let meal = Meal(mealType: .lunch)
        try edit {
            context.insert(meal)
            let entry = try FoodEntry.make(food: recipes.lentilSauce, amount: recipeServing(2))
            context.insert(entry)
            entry.meal = meal
        }
        edit { RecipeStore.delete([recipes.lentilSauce], in: context) }

        let check = ModelContext(container)
        // The pasta's two rows remain; the sauce's two are gone.
        #expect(try check.fetchCount(FetchDescriptor<RecipeIngredient>()) == 2)
        #expect(try check.fetch(FetchDescriptor<FoodEntry>()).map(\.nutrients[.energy]) == [560])
        let pasta = try stored("Lentil pasta")
        #expect(pasta.sortedIngredients.map { $0.food == nil } == [false, true])
        #expect(approximately(pasta.nutrients[.energy], 500))

        // Undo restores the recipe with its ingredients, linked both ways.
        undoManager.undo()
        let sauce = try stored("Lentil sauce")
        #expect(sauce.sortedIngredients.map { $0.food?.name } == ["Lentils, cooked", "Tomato sauce"])
        #expect(try stored("Lentil pasta").sortedIngredients.last?.food?.name == "Lentil sauce")
        #expect(try ModelContext(container).fetch(FetchDescriptor<FoodEntry>()).first?.food?.name == "Lentil sauce")
    }

    @Test func deletionImpactCountsLiveRecipesAndLogsOutsideTheDeletion() throws {
        let recipes = try makeNestedRecipes()
        let unused = duplicateLentils()
        let meal = Meal(mealType: .lunch)
        try edit {
            context.insert(unused)
            context.insert(meal)
            for _ in 0..<2 {
                let entry = try FoodEntry.make(food: recipes.lentils, amount: .grams(100))
                context.insert(entry)
                entry.meal = meal
            }
        }

        // An unused food asks nothing.
        let none = RecipeStore.deletionImpact(of: [unused], in: context)
        #expect(!none.needsConfirmation)

        // Lentils: in the sauce, and logged twice.
        let lentils = RecipeStore.deletionImpact(of: [recipes.lentils], in: context)
        #expect(lentils.recipeCount == 1)
        #expect(lentils.loggedCount == 2)

        // The sauce is in the pasta, but not when the pasta goes too.
        #expect(RecipeStore.deletionImpact(of: [recipes.lentilSauce], in: context).recipeCount == 1)
        let together = RecipeStore.deletionImpact(of: [recipes.lentilSauce, recipes.pasta], in: context)
        #expect(!together.needsConfirmation)
        #expect(together.foodCount == 2)

        // Deleted entries, and a deleted recipe's rows, don't count.
        edit {
            for entry in recipes.lentils.entries ?? [] { context.delete(entry) }
            RecipeStore.delete([recipes.lentilSauce], in: context)
        }
        let afterwards = RecipeStore.deletionImpact(of: [recipes.lentils], in: context)
        #expect(afterwards.loggedCount == 0)
        #expect(afterwards.recipeCount == 0)
        #expect(!afterwards.needsConfirmation)
    }

    @Test func aRecipeKeepsItsMethodAndLinkAndOneUndoRevertsThem() throws {
        let recipes = try makeNestedRecipes()
        try edit {
            try RecipeStore.save(
                recipes.lentilSauce, name: "Lentil sauce", servings: 2, cookedWeightGrams: 650,
                photo: nil, rating: nil, ingredients: [one(recipes.lentils, 2), one(recipes.sauce, 2)],
                method: "  Simmer the lentils.\n\nAdd the sauce.\n ", sourceURL: " https://example.com/lentil-sauce ", in: context
            )
        }
        var sauce = try stored("Lentil sauce")
        #expect(sauce.recipeMethod == "Simmer the lentils.\n\nAdd the sauce.")
        #expect(sauce.recipeSourceURL == "https://example.com/lentil-sauce")

        // The editor always passes the current values, so blank or nil clears them.
        try edit {
            try RecipeStore.save(
                recipes.lentilSauce, name: "Red lentil sauce", servings: 2, cookedWeightGrams: 650,
                photo: nil, rating: nil, ingredients: [one(recipes.lentils, 2), one(recipes.sauce, 2)],
                method: " \n ", sourceURL: nil, in: context
            )
        }
        sauce = try stored("Red lentil sauce")
        #expect(sauce.recipeMethod == nil)
        #expect(sauce.recipeSourceURL == nil)

        // One undo brings back the name, method and link together.
        undoManager.undo()
        sauce = try stored("Lentil sauce")
        #expect(sauce.recipeMethod == "Simmer the lentils.\n\nAdd the sauce.")
        #expect(sauce.recipeSourceURL == "https://example.com/lentil-sauce")

        // Undoing a delete restores them too.
        edit { RecipeStore.delete([recipes.lentilSauce], in: context) }
        #expect(try ModelContext(container).fetch(Food.byName).allSatisfy { $0.name != "Lentil sauce" })
        undoManager.undo()
        sauce = try stored("Lentil sauce")
        #expect(sauce.recipeMethod == "Simmer the lentils.\n\nAdd the sauce.")
        #expect(sauce.recipeSourceURL == "https://example.com/lentil-sauce")
    }

    @Test func aRecipeCantContainItself() throws {
        let recipes = try makeNestedRecipes()
        // The sauce can't take the pasta, which contains it, nor itself.
        #expect(throws: RecipeSaveError.loop) {
            try RecipeStore.save(
                recipes.lentilSauce, name: "Lentil sauce", servings: 2, cookedWeightGrams: nil,
                photo: nil, rating: nil, ingredients: [one(recipes.lentils), RecipeIngredientDraft(food: recipes.pasta, amount: recipeServing())], in: context
            )
        }
        #expect(throws: RecipeSaveError.loop) {
            try RecipeStore.save(
                recipes.lentilSauce, name: "Lentil sauce", servings: 2, cookedWeightGrams: nil,
                photo: nil, rating: nil, ingredients: [RecipeIngredientDraft(food: recipes.lentilSauce, amount: recipeServing())], in: context
            )
        }
        let candidates = try RecipeStore.candidates(for: recipes.lentilSauce, in: context).map(\.name)
        #expect(candidates == ["Lentils, cooked", "Spaghetti, cooked", "Tomato sauce"])
        #expect(try RecipeStore.candidates(for: nil, in: context).count == 5)

        // Invalid recipes are refused too, and nothing is written.
        #expect(throws: RecipeSaveError.emptyName) {
            try RecipeStore.save(nil, name: " ", servings: 2, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [one(recipes.lentils)], in: context)
        }
        #expect(throws: RecipeSaveError.invalid([.unscalableIngredient(index: 0)])) {
            try RecipeStore.save(nil, name: "Odd", servings: 2, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [RecipeIngredientDraft(food: recipes.pasta, amount: .grams(10))], in: context)
        }
        #expect(try context.fetchCount(FetchDescriptor<Food>()) == 5)
    }

    @Test func anIngredientDeletedWhileTheRecipeIsBeingEditedSavesAsDeleted() throws {
        let recipes = try makeNestedRecipes()
        // The editor's drafts, then the tomato sauce is deleted (by another
        // window, or by undoing its creation) before Save.
        let drafts = recipes.lentilSauce.sortedIngredients.map(RecipeIngredientDraft.init)
        context.delete(recipes.sauce)

        #expect(drafts.map(\.isDeleted) == [false, true])
        #expect(drafts.last?.label.name == "Tomato sauce")
        try edit {
            try RecipeStore.save(recipes.lentilSauce, name: "Lentil sauce", servings: 2, cookedWeightGrams: 650, photo: nil, rating: nil, ingredients: drafts, in: context)
        }
        let rows = try stored("Lentil sauce").sortedIngredients
        #expect(rows.map { $0.food == nil } == [false, true])
        #expect(rows.last?.snapshot.nutrients[.energy] == 50)
        #expect(approximately(try energy("Lentil sauce"), 280))

        // Saving a recipe deleted elsewhere is refused.
        edit { RecipeStore.delete([recipes.pasta], in: context) }
        #expect(throws: RecipeSaveError.recipeDeleted) {
            try RecipeStore.save(recipes.pasta, name: "Lentil pasta", servings: 1, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [one(recipes.spaghetti)], in: context)
        }

        // Undoing the deletion re-creates it, and the open editor's Save
        // goes to that one.
        undoManager.undo()
        try edit {
            try RecipeStore.save(recipes.pasta, name: "Plain pasta", servings: 1, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [one(recipes.spaghetti)], in: context)
        }
        #expect(try stored("Plain pasta").sortedIngredients.map { $0.food?.name } == ["Spaghetti, cooked"])
        #expect(try !ModelContext(container).fetch(Food.byName).contains { $0.name == "Lentil pasta" })
    }

    /// Sync deletes through another context, which the editor's own copy of
    /// the recipe doesn't show (issue #426).
    @Test func savingARecipeDeletedThroughAnotherContextIsRefused() throws {
        let recipes = try makeNestedRecipes()
        let other = ModelContext(container)
        RecipeStore.delete([try #require(other.liveModel(of: recipes.pasta))], in: other)
        try other.save()

        #expect(throws: RecipeSaveError.recipeDeleted) {
            try RecipeStore.save(recipes.pasta, name: "Lentil pasta", servings: 1, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [one(recipes.spaghetti)], in: context)
        }
    }

    @Test func aStoredLoopStopsRecalculationInsteadOfHanging() throws {
        let recipes = try makeNestedRecipes()
        // Simulate two devices each adding one recipe to the other.
        let row = RecipeIngredient(snapshot: IngredientSnapshot(food: recipes.pasta), amount: recipeServing(), position: 2)
        context.insert(row)
        row.recipe = recipes.lentilSauce
        row.food = recipes.pasta
        try context.save()

        #expect(RecipeStore.containsLoop(recipes.lentilSauce, in: context))
        #expect(throws: RecipeGraphError.loop) { try RecipeStore.candidates(for: recipes.lentilSauce, in: context) }
        // A third recipe uses the lentils outside the loop.
        try edit {
            try RecipeStore.save(nil, name: "Lentil salad", servings: 1, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [one(recipes.lentils)], in: context)
        }
        // Editing an ingredient leaves the looped recipes as they were, but
        // still recalculates the salad.
        edit {
            recipes.lentils.nutrients = NutrientValues([.energy: 330])
            RecipeStore.foodDidChange(recipes.lentils, in: context)
        }
        #expect(approximately(try energy("Lentil pasta"), 500))
        #expect(approximately(try energy("Lentil sauce"), 280))
        #expect(approximately(try energy("Lentil salad"), 330))
        // Removing the offending ingredient fixes it.
        try edit {
            try RecipeStore.save(
                recipes.lentilSauce, name: "Lentil sauce", servings: 2, cookedWeightGrams: nil,
                photo: nil, rating: nil, ingredients: [one(recipes.lentils, 2), one(recipes.sauce, 2)], in: context
            )
        }
        #expect(!RecipeStore.containsLoop(recipes.lentilSauce, in: context))
        #expect(approximately(try energy("Lentil pasta"), 220 + 380))
    }

    @Test func aReferenceFoodIngredientIsCopiedOnceAndReused() throws {
        let flour = ReferenceFood(
            id: "cnf:4422", dataset: .cnf, name: "Wheat flour, white, all purpose", group: "Cereals",
            nutrients: NutrientValues([.energy: 364, .protein: 10.3]),
            portions: [ServingSize(name: "1 cup", grams: 125)]
        )
        let draft = RecipeIngredientDraft(reference: flour, amount: .servings(1, servingName: "1 cup"))
        #expect(!draft.isDeleted)
        #expect(draft.label == IngredientSnapshot(reference: flour))

        // A refused save copies nothing.
        #expect(throws: RecipeSaveError.emptyName) {
            try edit { try RecipeStore.save(nil, name: " ", servings: 4, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [draft], in: context) }
        }
        #expect(try copies().isEmpty)

        // Saving copies it in the same edit and links the row to the copy.
        try edit {
            try RecipeStore.save(nil, name: "Pancakes", servings: 4, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [draft], in: context)
        }
        let copy = try #require(try copies().first)
        #expect(try copies().count == 1)
        #expect(copy.referenceID == "cnf:4422")
        #expect(copy.name == "Wheat flour, white, all purpose")
        #expect(copy.brand == nil)
        #expect(copy.labelBasis == .per100Grams)
        #expect(copy.servingSizes == [ServingSize(name: "1 cup", grams: 125)])
        #expect(!copy.isRecipe)
        let pancakes = try stored("Pancakes")
        #expect(pancakes.sortedIngredients.map { $0.food?.persistentModelID } == [copy.persistentModelID])
        #expect(pancakes.referenceID == nil)
        // 125 g of 364 kcal per 100 g, over 4 servings.
        #expect(approximately(pancakes.nutrients[.energy], 455 / 4))

        // A second recipe reuses the copy.
        try edit {
            try RecipeStore.save(
                nil, name: "Flatbread", servings: 2, cookedWeightGrams: nil,
                photo: nil, rating: nil, ingredients: [RecipeIngredientDraft(reference: flour, amount: .grams(200))], in: context
            )
        }
        #expect(try copies().count == 1)
        #expect(try stored("Flatbread").sortedIngredients.map { $0.food?.persistentModelID } == [copy.persistentModelID])
    }

    /// The flour was copied and edited (in another window, say) after it
    /// was chosen: the recipe's totals use the copy, as its rows do.
    @Test func anEditedExistingCopyGivesTheRecipesTotals() throws {
        let flour = ReferenceFood(
            id: "cnf:4422", dataset: .cnf, name: "Wheat flour, white, all purpose", group: "Cereals",
            nutrients: NutrientValues([.energy: 364]),
            portions: [ServingSize(name: "1 cup", grams: 125)]
        )
        let draft = RecipeIngredientDraft(reference: flour, amount: .grams(100))
        edit {
            ReferenceFoodStore.food(for: flour, in: context).nutrients = NutrientValues([.energy: 400])
        }
        try edit {
            try RecipeStore.save(nil, name: "Pancakes", servings: 1, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: [draft], in: context)
        }
        #expect(try copies().count == 1)
        #expect(approximately(try stored("Pancakes").nutrients[.energy], 400))

        // A copy whose serving was renamed can't scale "1 cup": the save is
        // refused and makes no new copy.
        let oats = ReferenceFood(
            id: "cnf:4500", dataset: .cnf, name: "Oats, rolled", group: "Cereals",
            nutrients: NutrientValues([.energy: 380]),
            portions: [ServingSize(name: "1 cup", grams: 81)]
        )
        edit {
            ReferenceFoodStore.food(for: oats, in: context).servingSizes = [ServingSize(name: "1 bowl", grams: 81)]
        }
        let cup = RecipeIngredientDraft(reference: oats, amount: .servings(1, servingName: "1 cup"))
        #expect(throws: RecipeSaveError.self) {
            try edit {
                try RecipeStore.save(
                    nil, name: "Porridge", servings: 1, cookedWeightGrams: nil,
                    photo: nil, rating: nil, ingredients: [RecipeIngredientDraft(reference: flour, amount: .grams(10)), cup], in: context
                )
            }
        }
        #expect(try copies().count == 2)
    }

    // MARK: Stale ingredients

    @Test func anAmountTheIngredientsNewLabelCantConvertIsStaleUntilFixed() throws {
        let oats = Food(
            name: "Rolled oats",
            labelBasis: .serving(ServingSize(name: "1 packet", grams: 40)),
            nutrients: NutrientValues([.energy: 150, .protein: 5])
        )
        let milk = Food(name: "Milk", labelBasis: .per100Milliliters, nutrients: NutrientValues([.energy: 50, .protein: 3.4]))
        let sauce = tomatoSauce()
        var recipe: Food!
        try edit {
            for food in [oats, milk, sauce] {
                context.insert(food)
            }
            recipe = try RecipeStore.save(
                nil, name: "Overnight oats", servings: 1, cookedWeightGrams: nil,
                photo: nil, rating: nil, ingredients: [
                    RecipeIngredientDraft(food: oats, amount: .grams(80)),
                    RecipeIngredientDraft(food: milk, amount: .milliliters(200)),
                    one(sauce),
                ],
                in: context
            )
        }
        #expect(RecipeStore.staleIngredients(of: recipe).isEmpty)
        // 300 + 100 + 50.
        #expect(approximately(try energy("Overnight oats"), 450))

        // A deleted ingredient keeps its snapshot and isn't stale.
        edit { RecipeStore.delete([sauce], in: context) }
        #expect(RecipeStore.staleIngredients(of: recipe).isEmpty)

        // The oats' serving loses its weight, so 80 g no longer converts:
        // the row keeps its old values and is reported, by its live food.
        edit {
            oats.labelBasis = .serving(ServingSize(name: "1 packet"))
            oats.nutrients = NutrientValues([.energy: 160, .protein: 5])
            RecipeStore.foodDidChange(oats, in: context)
        }
        #expect(RecipeStore.staleIngredients(of: recipe).map { $0.food?.name } == ["Rolled oats"])
        #expect(approximately(try energy("Overnight oats"), 450))
        // Only recipes have ingredients.
        #expect(RecipeStore.staleIngredients(of: oats).isEmpty)
        #expect(RecipeStore.staleIngredients(of: milk).isEmpty)

        // Undoing the label change clears it.
        undoManager.undo()
        #expect(RecipeStore.staleIngredients(of: recipe).isEmpty)
        undoManager.redo()
        #expect(RecipeStore.staleIngredients(of: recipe).count == 1)

        // Saving the recipe with an amount the new label converts clears
        // it, and the recipe uses the new label: 2 × 160 + 100 + 50.
        try edit {
            var drafts = recipe.sortedIngredients.map(RecipeIngredientDraft.init)
            drafts[0].amount = .servings(2, servingName: "1 packet")
            try RecipeStore.save(recipe, name: "Overnight oats", servings: 1, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: drafts, in: context)
        }
        #expect(RecipeStore.staleIngredients(of: recipe).isEmpty)
        #expect(approximately(try energy("Overnight oats"), 470))
    }
}

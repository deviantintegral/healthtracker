import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Duplicate candidates, Update Existing and Merge Foods against the store.
/// Checks read the store through a second context, as `ModelUndoTests` do.
@MainActor
struct DuplicateFoodTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let undoManager = UndoManager()
    private let day = LoggedDay(year: 2026, month: 11, day: 30)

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

    private func stored<M: PersistentModel>(_ type: M.Type) throws -> [M] {
        try ModelContext(container).fetch(FetchDescriptor<M>())
    }

    private let cheeriosLabel = LabelBasis.serving(ServingSize(name: "⅔ cup (29 g)", grams: 29))
    private let cheeriosNutrients = NutrientValues([.energy: 110, .totalFat: 2, .totalCarbohydrate: 22, .totalSugars: 1, .protein: 3, .sodium: 160])

    private func yogurt(_ name: String, energy: Double, brand: String? = nil, notes: String? = nil) -> Food {
        Food(
            name: name, brand: brand, notes: notes,
            labelBasis: .serving(ServingSize(name: "¾ cup (175 g)", grams: 175)),
            nutrients: NutrientValues([.energy: energy, .totalFat: 0, .protein: 18])
        )
    }

    /// Logs one serving of each food in a breakfast on `day`.
    private func logBreakfast(_ foods: [Food]) throws {
        let meal = Meal(timestamp: day.start(in: .current).addingTimeInterval(8 * 3600), timeZone: .current, mealType: .breakfast)
        context.insert(meal)
        for food in foods {
            let entry = try FoodEntry.make(food: food, amount: .servings(1, servingName: "¾ cup (175 g)"))
            context.insert(entry)
            entry.meal = meal
        }
    }

    @Test func candidatesForAScannedDraft() throws {
        let typed = Food(name: "cheerios", labelBasis: cheeriosLabel, nutrients: cheeriosNutrients)
        let honeyNut = Food(
            name: "Honey Nut Cheerios", brand: "General Mills",
            labelBasis: .serving(ServingSize(name: "¾ cup (29 g)", grams: 29)),
            nutrients: NutrientValues([.energy: 110, .totalFat: 1.5, .totalCarbohydrate: 23, .totalSugars: 9, .protein: 2, .sodium: 150])
        )
        for food in [typed, honeyNut, Food(name: "Rolled Oats")] { context.insert(food) }
        try context.save()

        let draft = FoodMatchDescription(name: "Cheerios", brand: "General Mills", labelBasis: .per100Grams, nutrients: cheeriosNutrients.scaled(by: 100 / 29))
        let found = try Food.duplicateCandidates(for: draft, in: context)
        #expect(found.map(\.food.name) == ["cheerios"])
        #expect(found.first?.reasons.name == .same)
        #expect(found.first?.reasons.brand == .notCompared)
    }

    /// New Food's "You already have…" needs the same name, and never offers
    /// a recipe.
    @Test func alreadyHaveFindsTheSameNameOnly() throws {
        let recipe = Food(name: "Peanut Butter")
        recipe.recipeServings = 4
        for food in [Food(name: "Butter"), recipe] { context.insert(food) }
        try context.save()

        let draft = FoodMatchDescription(name: "peanut butter", labelBasis: .per100Grams, nutrients: NutrientValues())
        #expect(try Food.duplicateCandidates(for: draft, in: context).map(\.food.name) == ["Butter"])
        #expect(try Food.alreadyHave(draft, in: context).isEmpty)

        context.insert(Food(name: "Peanut Butter", brand: "Kraft"))
        try context.save()
        #expect(try Food.alreadyHave(draft, in: context).map(\.food.brand) == ["Kraft"])
    }

    /// A food with the scan's barcode comes first, whatever its name; a
    /// recipe with it is never a candidate.
    @Test func aFoodWithTheDraftsBarcodeComesFirstAndARecipeNever() throws {
        let code = try #require(GTIN("065633073296")).digits
        let typed = Food(name: "Cheerios", labelBasis: cheeriosLabel, nutrients: cheeriosNutrients)
        let barcoded = Food(name: "Breakfast cereal", labelBasis: cheeriosLabel, nutrients: cheeriosNutrients)
        barcoded.barcode = code
        let recipe = Food(name: "Cheerios", labelBasis: cheeriosLabel, nutrients: cheeriosNutrients)
        recipe.recipeServings = 4
        recipe.barcode = code
        for food in [typed, recipe, barcoded] { context.insert(food) }
        try context.save()

        let draft = FoodMatchDescription(name: "Cheerios", labelBasis: cheeriosLabel, nutrients: cheeriosNutrients, barcode: code)
        let found = try Food.duplicateCandidates(for: draft, in: context)
        #expect(found.map(\.food.name) == ["Breakfast cereal", "Cheerios"])
        #expect(found.first?.reasons.barcode == true)
        #expect(found.last?.reasons.barcode == false)
        #expect(!found.contains { $0.food.isRecipe })
    }

    @Test func updateExistingReplacesTheLabelAndKeepsNameAndHistory() throws {
        let food = Food(name: "Cheerios", brand: "General Mills", notes: "Kids' bowl", labelBasis: .serving(ServingSize(name: "1 cup (27 g)", grams: 27)), nutrients: NutrientValues([.energy: 100]))
        try edit {
            context.insert(food)
            try logBreakfastWithServing(food, serving: "1 cup (27 g)")
        }
        let entryBefore = try #require(try stored(FoodEntry.self).first)
        let snapshot = (entryBefore.labelNutrients, entryBefore.snapshotBasis, entryBefore.healthSyncVersion)
        let thumbnail = Data([0xFF, 0xD8, 0xFF])
        let panel = Data([0xFF, 0xD8, 0xEE])

        edit {
            food.replaceLabel(basis: cheeriosLabel, servingSizes: [ServingSize(name: "1 cup", grams: 44)], nutrients: cheeriosNutrients, thumbnailData: thumbnail, panelPhotoData: panel)
        }

        let updated = try #require(try stored(Food.self).first)
        #expect(updated.name == "Cheerios")
        #expect(updated.brand == "General Mills")
        #expect(updated.notes == "Kids' bowl")
        #expect(updated.labelBasis == cheeriosLabel)
        #expect(updated.servingSizes == [ServingSize(name: "1 cup", grams: 44)])
        #expect(updated.nutrients == cheeriosNutrients)
        #expect(updated.thumbnailData == thumbnail)
        #expect(updated.panelPhotoData == panel)
        let entry = try #require(try stored(FoodEntry.self).first)
        #expect(entry.labelNutrients == snapshot.0)
        #expect(entry.snapshotBasis == snapshot.1)
        #expect(entry.healthSyncVersion == snapshot.2)

        // One undo step restores the old label.
        undoManager.undo()
        let restored = try #require(try stored(Food.self).first)
        #expect(restored.nutrients == NutrientValues([.energy: 100]))
        #expect(restored.thumbnailData == nil)
        #expect(restored.panelPhotoData == nil)

        // A scan without photos replaces the label and keeps both photos.
        edit {
            food.replaceLabel(basis: cheeriosLabel, servingSizes: [], nutrients: cheeriosNutrients, thumbnailData: thumbnail, panelPhotoData: panel)
        }
        edit {
            food.replaceLabel(basis: .per100Grams, servingSizes: [], nutrients: NutrientValues([.energy: 380]), thumbnailData: nil, panelPhotoData: nil)
        }
        let rescanned = try #require(try stored(Food.self).first)
        #expect(rescanned.nutrients == NutrientValues([.energy: 380]))
        #expect(rescanned.thumbnailData == thumbnail)
        #expect(rescanned.panelPhotoData == panel)
    }

    private func logBreakfastWithServing(_ food: Food, serving: String) throws {
        let meal = Meal(timestamp: day.start(in: .current).addingTimeInterval(8 * 3600), timeZone: .current, mealType: .breakfast)
        context.insert(meal)
        let entry = try FoodEntry.make(food: food, amount: .servings(1, servingName: serving))
        context.insert(entry)
        entry.meal = meal
    }

    @Test func mergeRepointsEntriesFillsBlanksAndKeepsTotals() throws {
        let kept = yogurt("Plain Greek Yogurt", energy: 100)
        let zero = yogurt("Greek yogurt, plain 0%", energy: 90, brand: "Oikos", notes: "Blue tub")
        let third = yogurt("Greek Yogurt Plain", energy: 95, brand: "Liberté")
        third.thumbnailData = Data([1, 2, 3])
        third.panelPhotoData = Data([4, 5])
        // A panel with no front (a correction scan without a front photo)
        // stays: it shows the kept food's own label, which the merge keeps.
        kept.panelPhotoData = Data([7])
        try edit {
            for food in [kept, zero, third] { context.insert(food) }
            // `zero` is the most logged, so it fills the brand before `third`.
            try logBreakfast([kept, zero, zero, third])
        }
        let totalsBefore = try DaySummary.load(day: day, in: context).nutrition

        let merge = FoodMerge(keeping: kept, merging: [kept, third, zero])
        #expect(merge.merged.map(\.name) == ["Greek yogurt, plain 0%", "Greek Yogurt Plain"])
        #expect(merge.repointedEntryCount == 3)
        #expect(merge.filled.map { $0.field } == [.thumbnail, .brand, .notes])
        #expect(merge.filled.map { $0.from.name } == ["Greek Yogurt Plain", "Greek yogurt, plain 0%", "Greek yogurt, plain 0%"])

        edit { Food.merge(merge, in: context) }

        let foods = try stored(Food.self)
        #expect(foods.map(\.name) == ["Plain Greek Yogurt"])
        let survivor = try #require(foods.first)
        #expect(survivor.brand == "Oikos")
        #expect(survivor.notes == "Blue tub")
        #expect(survivor.thumbnailData == Data([1, 2, 3]))
        #expect(survivor.panelPhotoData == Data([7]))
        #expect(survivor.nutrients == NutrientValues([.energy: 100, .totalFat: 0, .protein: 18]))
        let entries = try stored(FoodEntry.self)
        #expect(entries.count == 4)
        #expect(entries.allSatisfy { $0.food?.name == "Plain Greek Yogurt" })
        // Snapshots, and so the day's totals, are unchanged.
        #expect(Set(entries.map(\.name)) == ["Plain Greek Yogurt", "Greek yogurt, plain 0%", "Greek Yogurt Plain"])
        #expect(try DaySummary.load(day: day, in: ModelContext(container)).nutrition == totalsBefore)
    }

    @Test func mergeKeepsTheKeptFoodsOwnValues() throws {
        let kept = yogurt("Plain Greek Yogurt", energy: 100, brand: "Liberté", notes: "Fridge")
        kept.thumbnailData = Data([9])
        let other = yogurt("Greek yogurt, plain 0%", energy: 90, brand: "Oikos", notes: "Blue tub")
        other.thumbnailData = Data([1])
        other.panelPhotoData = Data([2])
        edit { for food in [kept, other] { context.insert(food) } }

        let merge = FoodMerge(keeping: kept, merging: [other])
        #expect(merge.filled.isEmpty)
        edit { Food.merge(merge, in: context) }

        let survivor = try #require(try stored(Food.self).first)
        #expect(survivor.brand == "Liberté")
        #expect(survivor.notes == "Fridge")
        #expect(survivor.thumbnailData == Data([9]))
        // The panel goes with its front, so the kept food's photo has none.
        #expect(survivor.panelPhotoData == nil)
        #expect(try stored(Food.self).count == 1)
    }

    /// An unrated recipe kept in a merge takes another recipe's rating; a
    /// plain food never gets one.
    @Test func mergeFillsAnUnratedRecipesRatingFromAnotherRecipe() throws {
        let serving = LabelBasis.serving(ServingSize(name: "serving"))
        func recipe(_ name: String, rating: Int?) -> Food {
            let food = Food(name: name, labelBasis: serving, nutrients: NutrientValues([.energy: 200]))
            food.recipeServings = 4
            food.rating = rating
            return food
        }
        let kept = recipe("Chili", rating: nil)
        let rated = recipe("Turkey chili", rating: 5)
        edit { for food in [kept, rated] { context.insert(food) } }

        let merge = FoodMerge(keeping: kept, merging: [rated])
        #expect(merge.filled.map(\.field) == [.rating])
        edit { Food.merge(merge, in: context) }
        #expect(try #require(try stored(Food.self).first).rating == 5)

        undoManager.undo()
        #expect(try stored(Food.self).first { $0.name == "Chili" }?.rating == nil)

        let plain = yogurt("Plain Greek Yogurt", energy: 100)
        edit { context.insert(plain) }
        #expect(FoodMerge(keeping: plain, merging: [rated]).filled.isEmpty)
    }

    /// A recipe kept in a merge takes a scanned food's front photo but never
    /// its nutrition panel: recipes have no panel.
    @Test func mergeNeverGivesARecipeAPanel() throws {
        let chili = Food(name: "Chili", labelBasis: .serving(ServingSize(name: "serving")), nutrients: NutrientValues([.energy: 200]))
        chili.recipeServings = 4
        let scanned = yogurt("Plain Greek Yogurt", energy: 100)
        scanned.thumbnailData = Data([1])
        scanned.panelPhotoData = Data([2])
        edit { for food in [chili, scanned] { context.insert(food) } }

        edit { Food.merge(FoodMerge(keeping: chili, merging: [scanned]), in: context) }
        let survivor = try #require(try stored(Food.self).first)
        #expect(survivor.thumbnailData == Data([1]))
        #expect(survivor.panelPhotoData == nil)
    }

    /// A reference copy's source isn't moved to the kept food: the kept
    /// food's values didn't come from it, so its Source row would be wrong.
    @Test func mergeKeepsTheKeptFoodsOwnReferenceID() throws {
        let kept = yogurt("Plain Greek Yogurt", energy: 100)
        let copy = yogurt("Yogurt, Greek, plain", energy: 97)
        copy.referenceID = "cnf:5832"
        edit { for food in [kept, copy] { context.insert(food) } }

        edit { Food.merge(FoodMerge(keeping: kept, merging: [copy]), in: context) }
        #expect(try #require(try stored(Food.self).first).referenceID == nil)

        // Keeping the copy keeps its source.
        undoManager.undo()
        let restored = try context.fetch(FetchDescriptor<Food>())
        #expect(restored.count == 2)
        let restoredCopy = try #require(restored.first { $0.referenceID == "cnf:5832" })
        let restoredKept = try #require(restored.first { $0.referenceID == nil })
        edit { Food.merge(FoodMerge(keeping: restoredCopy, merging: [restoredKept]), in: context) }
        #expect(try #require(try stored(Food.self).first).referenceID == "cnf:5832")
    }

    @Test func aMergedFavouriteKeepsTheKeptFoodAFavourite() throws {
        let kept = yogurt("Plain Greek Yogurt", energy: 100)
        let favourite = yogurt("Greek yogurt, plain 0%", energy: 90)
        favourite.isFavorite = true
        edit { for food in [kept, favourite] { context.insert(food) } }

        let merge = FoodMerge(keeping: kept, merging: [favourite])
        #expect(merge.makesFavorite)
        edit { Food.merge(merge, in: context) }
        #expect(try #require(try stored(Food.self).first).isFavorite)

        undoManager.undo()
        let restored = try stored(Food.self)
        #expect(restored.count == 2)
        #expect(restored.first { $0.name == "Plain Greek Yogurt" }?.isFavorite == false)
        #expect(restored.first { $0.name == "Greek yogurt, plain 0%" }?.isFavorite == true)

        // Keeping the favourite needs no change.
        #expect(!FoodMerge(keeping: favourite, merging: [kept]).makesFavorite)
    }

    @Test func undoingAMergeRestoresTheFoodsAndTheirLinks() throws {
        let kept = yogurt("Plain Greek Yogurt", energy: 100)
        let other = yogurt("Greek yogurt, plain 0%", energy: 90, brand: "Oikos")
        try edit {
            context.insert(kept)
            context.insert(other)
            try logBreakfast([kept, other])
        }
        edit { Food.merge(FoodMerge(keeping: kept, merging: [other]), in: context) }
        #expect(try stored(Food.self).count == 1)

        undoManager.undo()
        let foods = try stored(Food.self)
        #expect(Set(foods.map(\.name)) == ["Plain Greek Yogurt", "Greek yogurt, plain 0%"])
        #expect(foods.first { $0.name == "Plain Greek Yogurt" }?.brand == nil)
        let entries = try stored(FoodEntry.self)
        // Each entry links to the food it was logged from again.
        #expect(entries.allSatisfy { $0.food?.name == $0.name })

        undoManager.redo()
        #expect(try stored(Food.self).map(\.name) == ["Plain Greek Yogurt"])
        #expect(try stored(FoodEntry.self).allSatisfy { $0.food?.name == "Plain Greek Yogurt" })
    }

    /// A merged recipe's method and link fill the kept recipe's blanks, so
    /// merging never silently drops a method. A plain food never gets them:
    /// only the recipe editor shows them.
    @Test func mergeFillsARecipesMethodAndLinkFromADonor() throws {
        let lentils = yogurt("Lentils", energy: 230)
        var kept: Food!
        var donor: Food!
        try edit {
            context.insert(lentils)
            let ingredients = [RecipeIngredientDraft(food: lentils, amount: .servings(2, servingName: "¾ cup (175 g)"))]
            kept = try RecipeStore.save(nil, name: "Lentil soup", servings: 4, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: ingredients, in: context)
            donor = try RecipeStore.save(
                nil, name: "Lentil Soup", servings: 4, cookedWeightGrams: nil, photo: nil, rating: nil, ingredients: ingredients,
                method: "Simmer the lentils.", sourceURL: "https://example.com/lentil-soup", in: context
            )
        }

        let merge = FoodMerge(keeping: kept, merging: [donor])
        #expect(merge.filled.map { $0.field } == [.recipeMethod, .recipeSourceURL])
        #expect(merge.filled.map { $0.from.name } == ["Lentil Soup", "Lentil Soup"])
        #expect(FoodMerge(keeping: lentils, merging: [donor]).filled.isEmpty)

        edit { Food.merge(merge, in: context) }
        let survivor = try #require(try stored(Food.self).first { $0.name == "Lentil soup" })
        #expect(survivor.recipeMethod == "Simmer the lentils.")
        #expect(survivor.recipeSourceURL == "https://example.com/lentil-soup")
    }
}

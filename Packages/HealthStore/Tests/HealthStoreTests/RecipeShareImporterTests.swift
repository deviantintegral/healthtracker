import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Importing a shared recipe: a sender's store exports it with
/// `RecipeShareExporter`, the file goes through the codec, and a separate
/// recipient store plans and imports it.
@MainActor
struct RecipeShareImporterTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let undoManager = UndoManager()

    /// The sender's file: Dish (2 servings) = 2 servings of Sauce, 250 g of
    /// barcoded tomatoes and a muffin the sender deleted; Sauce (4
    /// servings) = 1 cup of a reference food's copy (lentils) and 1 tbsp of
    /// olive oil.
    private let shared: SharedRecipe
    /// Dish's energy per serving at the sender.
    private let sentEnergy: Double

    private static let lentils = ReferenceFood(
        id: "cnf:9001", dataset: .cnf, name: "Lentils, boiled", group: "Legumes",
        nutrients: NutrientValues([.energy: 116, .protein: 9]),
        portions: [ServingSize(name: "1 cup", grams: 198)]
    )
    private static let catalogue = ReferenceCatalogue(file: ReferenceCatalogueFile(sources: [], foods: [lentils]))
    private static let barcode = "00068700100017"

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
        context = ModelContext(container)
        // Tests have no run loop to close event groups, so group by hand.
        undoManager.groupsByEvent = false

        let sender = ModelContext(try HealthStoreContainer.make(.inMemory))
        let lentils = ReferenceFoodStore.food(for: Self.lentils, in: sender)
        let oil = Self.oil(energy: 120)
        let tomatoes = Self.tomatoes(grams: 125)
        tomatoes.barcode = Self.barcode
        let muffin = Food(name: "Muffin", labelBasis: .serving(ServingSize(name: "1 muffin", grams: 80)), nutrients: NutrientValues([.energy: 300]))
        for food in [oil, tomatoes, muffin] { sender.insert(food) }
        let sauce = try RecipeStore.save(
            nil, name: "Sauce", servings: 4, cookedWeightGrams: nil, photo: Data([0xFF, 0xD8, 0xFF, 7]), rating: 3,
            ingredients: [
                RecipeIngredientDraft(food: lentils, amount: .servings(1, servingName: "1 cup")),
                RecipeIngredientDraft(food: oil, amount: .servings(1, servingName: "1 tbsp")),
            ],
            method: "Simmer.", in: sender
        )
        let dish = try RecipeStore.save(
            nil, name: "Dish", servings: 2, cookedWeightGrams: nil, photo: nil, rating: nil,
            ingredients: [
                RecipeIngredientDraft(food: sauce, amount: .servings(2, servingName: RecipeCalculator.servingName)),
                RecipeIngredientDraft(food: tomatoes, amount: .grams(250)),
                RecipeIngredientDraft(food: muffin, amount: .servings(1, servingName: "1 muffin")),
            ],
            in: sender
        )
        RecipeStore.delete([muffin], in: sender)
        try sender.save()
        sentEnergy = try #require(dish.nutrients[.energy])
        shared = try SharedRecipeCodec.decode(SharedRecipeCodec.encode(RecipeShareExporter.sharedRecipe(for: dish)))
    }

    private static func oil(energy: Double, grams: Double? = 14, servingName: String = "1 tbsp") -> Food {
        Food(name: "Olive oil", labelBasis: .serving(ServingSize(name: servingName, grams: grams)), nutrients: NutrientValues([.energy: energy]))
    }

    private static func tomatoes(grams: Double?) -> Food {
        Food(name: "Crushed tomatoes", labelBasis: .serving(ServingSize(name: "1/2 cup", grams: grams)), nutrients: NutrientValues([.energy: 40]))
    }

    private func plan() -> RecipeImportPlan {
        RecipeShareImporter.plan(for: shared, in: context, catalogue: Self.catalogue)
    }

    private func planned(_ name: String, in plan: RecipeImportPlan) throws -> RecipeImportPlan.PlannedFood {
        try #require(plan.foods.first { $0.name == name })
    }

    @discardableResult
    private func importRecipe(_ plan: RecipeImportPlan, choosing chosen: Set<String> = []) throws -> Food {
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        return try RecipeShareImporter.importRecipe(plan, usingSuggestions: chosen, in: context, undoManager: undoManager)
    }

    /// The store's foods, read through a new context.
    private func storedFoods() throws -> [Food] {
        try ModelContext(container).fetch(FetchDescriptor<Food>())
    }

    private func isClose(_ a: Double?, _ b: Double?) -> Bool {
        guard let a, let b else { return false }
        return abs(a - b) < 0.01
    }

    @Test func importingIntoAnEmptyStoreRecreatesEverythingWithTheSameNutrition() throws {
        let plan = plan()
        // The file's order: Sauce's foods, then Dish's tomatoes.
        #expect(plan.foods.map(\.name) == ["Lentils, boiled", "Olive oil", "Crushed tomatoes"])
        guard case .reference(let reference, existingCopy: nil) = try planned("Lentils, boiled", in: plan).outcome else {
            Issue.record("Lentils should come from the catalogue")
            return
        }
        #expect(reference.id == "cnf:9001")
        guard case .new = try planned("Olive oil", in: plan).outcome, case .new = try planned("Crushed tomatoes", in: plan).outcome else {
            Issue.record("Oil and tomatoes should be new")
            return
        }
        #expect(plan.recipes.map(\.name) == ["Sauce", "Dish"])
        #expect(plan.recipes.allSatisfy { !$0.nameInUse })
        #expect(isClose(plan.preview(usingSuggestions: [])?.perServing[.energy], sentEnergy))

        let dish = try importRecipe(plan)
        #expect(dish.name == "Dish")
        #expect(isClose(dish.nutrients[.energy], sentEnergy))

        let foods = try storedFoods()
        #expect(foods.count == 5)
        let sauce = try #require(foods.first { $0.name == "Sauce" })
        #expect(sauce.thumbnailData == Data([0xFF, 0xD8, 0xFF, 7]))
        #expect(sauce.recipeMethod == "Simmer.")
        #expect(sauce.rating == nil)
        #expect(foods.first { $0.name == "Lentils, boiled" }?.referenceID == "cnf:9001")
        #expect(foods.first { $0.name == "Crushed tomatoes" }?.barcode == Self.barcode)
        // The deleted muffin is a snapshot without a food.
        let muffinRow = try #require(dish.sortedIngredients.last)
        #expect(muffinRow.food == nil)
        #expect(muffinRow.snapshot.name == "Muffin")
    }

    @Test func aReferenceFoodMissingFromTheCatalogueBecomesAnOrdinaryFood() throws {
        let plan = RecipeShareImporter.plan(for: shared, in: context, catalogue: nil)
        guard case .new = try planned("Lentils, boiled", in: plan).outcome else {
            Issue.record("Lentils should be new without a catalogue")
            return
        }
        let dish = try importRecipe(plan)
        #expect(isClose(dish.nutrients[.energy], sentEnergy))
        #expect(try storedFoods().allSatisfy { $0.referenceID == nil })
    }

    @Test func theRecipientsReferenceCopyAndBarcodedFoodAreReused() throws {
        // The recipient edited their copy, so the import uses their values.
        let copy = ReferenceFoodStore.food(for: Self.lentils, in: context)
        copy.nutrients = NutrientValues([.energy: 130])
        let tomatoes = Self.tomatoes(grams: 125)
        tomatoes.barcode = Self.barcode
        context.insert(tomatoes)
        try context.save()

        let plan = plan()
        guard case .reference(_, existingCopy: let existing?) = try planned("Lentils, boiled", in: plan).outcome,
              case .barcode(let barcoded) = try planned("Crushed tomatoes", in: plan).outcome
        else {
            Issue.record("Lentils and tomatoes should be exact matches")
            return
        }
        #expect(existing.persistentModelID == copy.persistentModelID)
        #expect(barcoded.persistentModelID == tomatoes.persistentModelID)
        #expect(try planned("Lentils, boiled", in: plan).isExactMatch)

        let preview = try #require(plan.preview(usingSuggestions: [])?.perServing[.energy])
        #expect(preview > sentEnergy)
        let dish = try importRecipe(plan)
        #expect(isClose(dish.nutrients[.energy], preview))

        let foods = try storedFoods()
        #expect(foods.filter { $0.referenceID == "cnf:9001" }.count == 1)
        #expect(foods.filter { $0.barcode == Self.barcode }.count == 1)
    }

    @Test func aSuggestionIsReusedOnlyWhenChosen() throws {
        context.insert(Self.oil(energy: 119))
        try context.save()
        let plan = plan()
        let oil = try planned("Olive oil", in: plan)
        guard case .suggestion(let match) = oil.outcome else {
            Issue.record("Olive oil should be a suggestion")
            return
        }
        #expect(match.food.name == "Olive oil")
        #expect(!oil.isExactMatch)
        #expect(plan.preview(usingSuggestions: [oil.id]) != plan.preview(usingSuggestions: []))

        // Declined in a second store with the same food: a new oil is added.
        let declinedContainer = try HealthStoreContainer.make(.inMemory)
        let declinedContext = ModelContext(declinedContainer)
        declinedContext.insert(Self.oil(energy: 119))
        try declinedContext.save()
        let declinedPlan = RecipeShareImporter.plan(for: shared, in: declinedContext, catalogue: Self.catalogue)
        try RecipeShareImporter.importRecipe(declinedPlan, usingSuggestions: [], in: declinedContext, undoManager: nil)
        #expect(try ModelContext(declinedContainer).fetch(FetchDescriptor<Food>()).filter { $0.name == "Olive oil" }.count == 2)

        // Chosen: the recipient's oil is used.
        let dish = try importRecipe(plan, choosing: [oil.id])
        #expect(try storedFoods().filter { $0.name == "Olive oil" }.count == 1)
        #expect(isClose(dish.nutrients[.energy], plan.preview(usingSuggestions: [oil.id])?.perServing[.energy]))
    }

    @Test func aSimilarFoodThatCantConvertTheAmountIsNotSuggested() throws {
        // Per serving with no weight and another serving name: "1 tbsp"
        // doesn't convert.
        context.insert(Self.oil(energy: 120, grams: nil, servingName: "1 serving"))
        try context.save()
        let fileOil = try #require(shared.foods.first { $0.name == "Olive oil" })
        let description = FoodMatchDescription(
            name: "Olive oil", labelBasis: try #require(fileOil.labelBasis), nutrients: try #require(fileOil.nutrients)
        )
        // It would otherwise be a duplicate candidate.
        #expect(try !Food.duplicateCandidates(for: description, in: context).isEmpty)

        guard case .new = try planned("Olive oil", in: plan()).outcome else {
            Issue.record("Olive oil should be new")
            return
        }
    }

    /// A recipe already in the recipient's store, `age` days old.
    @discardableResult
    private func existingRecipe(_ name: String, age: Double) throws -> Food {
        let rice = Food(name: "Rice", labelBasis: .serving(ServingSize(name: "1 cup", grams: 150)), nutrients: NutrientValues([.energy: 200]))
        context.insert(rice)
        let recipe = try RecipeStore.save(
            nil, name: name, servings: 1, cookedWeightGrams: nil, photo: nil, rating: nil,
            ingredients: [RecipeIngredientDraft(food: rice, amount: .servings(1, servingName: "1 cup"))], in: context
        )
        recipe.createdAt = Date(timeIntervalSinceNow: -age * 24 * 60 * 60)
        try context.save()
        return recipe
    }

    @Test func aRecipeWithAnExistingNameIsNoted() throws {
        try existingRecipe("Sauce", age: 1)
        let oldest = try existingRecipe(" sauce ", age: 3)
        try existingRecipe("SAUCE", age: 2)
        let plan = plan()
        #expect(plan.recipes.map(\.nameInUse) == [true, false])
        #expect(plan.recipes.first?.existing?.persistentModelID == oldest.persistentModelID)
        // Only the shared recipe can be renamed, and its name is free.
        #expect(plan.root?.name == "Dish")
        #expect(plan.suggestedName == "Dish")
    }

    @Test func anImportUnderAnotherNameLeavesTheExistingRecipeAlone() throws {
        let existing = try existingRecipe("dish", age: 1)
        let plan = plan()
        #expect(plan.root?.existing?.persistentModelID == existing.persistentModelID)
        #expect(plan.suggestedName == "Dish 2")

        undoManager.beginUndoGrouping()
        let imported = try RecipeShareImporter.importRecipe(plan, usingSuggestions: [], name: "Dish 2", in: context, undoManager: undoManager)
        undoManager.endUndoGrouping()
        #expect(imported.persistentModelID != existing.persistentModelID)
        let recipes = try storedFoods().filter(\.isRecipe)
        #expect(Set(recipes.map(\.name)) == ["dish", "Dish 2", "Sauce"])
        #expect(recipes.first { $0.name == "dish" }?.nutrients[.energy] == 200)

        undoManager.undo()
        #expect(try storedFoods().filter(\.isRecipe).map(\.name) == ["dish"])
    }

    @Test func undoRemovesEverythingTheImportAdded() throws {
        let tomatoes = Self.tomatoes(grams: 125)
        tomatoes.barcode = Self.barcode
        context.insert(tomatoes)
        try context.save()

        try importRecipe(plan())
        #expect(try storedFoods().count == 5)
        undoManager.undo()
        #expect(try storedFoods().map(\.name) == ["Crushed tomatoes"])
        #expect(try ModelContext(container).fetch(FetchDescriptor<RecipeIngredient>()).isEmpty)
    }

    @Test func aFailedSaveKeepsNothing() throws {
        let tomatoes = Self.tomatoes(grams: 125)
        tomatoes.barcode = Self.barcode
        context.insert(tomatoes)
        try context.save()
        let plan = plan()

        // The tomatoes lose their serving weight after the plan, so Dish
        // (saved after Sauce, the lentils copy and the new oil) can't
        // convert 250 g.
        tomatoes.labelBasis = .serving(ServingSize(name: "1/2 cup"))
        try context.save()

        #expect(throws: RecipeSaveError.self) {
            try RecipeShareImporter.importRecipe(plan, usingSuggestions: [], in: context, undoManager: undoManager)
        }
        #expect(!context.hasChanges)
        #expect(try storedFoods().map(\.name) == ["Crushed tomatoes"])
        #expect(try ModelContext(container).fetch(FetchDescriptor<RecipeIngredient>()).isEmpty)
        #expect(!undoManager.canUndo)
    }
}

import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Building a shared recipe file's content from the store. Recipes are made
/// only through `RecipeStore.save`, as the app does.
@MainActor
struct RecipeShareExporterTests {
    private let context: ModelContext

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    // The plan's guard: a field added to the backup's food or ingredient
    // records fails here until someone decides whether a shared recipe
    // carries it. Keep these sets in step with `RecipeShareExporter`.
    private static let sharedFoodFields: Set<String> = [
        "id", "name", "brand", "labelBasis", "servingSizes", "nutrients", "recipeServings",
        "recipeCookedWeightGrams", "incompleteNutrients", "ingredients", "referenceID", "barcode",
        "recipeMethod", "recipeSourceURL",
        "thumbnail",  // a recipe's photo only
    ]
    private static let privateFoodFields: Set<String> = ["notes", "createdAt", "modifiedAt", "isFavorite", "rating", "panelPhoto", "menuItemID"]
    private static let sharedIngredientFields: Set<String> = [
        "foodID", "amount", "name", "brand", "labelBasis", "servingSizes", "nutrients", "incompleteNutrients",
    ]
    private static let privateIngredientFields: Set<String> = ["createdAt"]

    private func fields(of value: Any) -> Set<String> {
        Set(Mirror(reflecting: value).children.compactMap(\.label))
    }

    @Test func everyBackupFoodAndIngredientFieldIsSharedOrPrivate() {
        #expect(fields(of: HealthBackup.Food()) == Self.sharedFoodFields.union(Self.privateFoodFields))
        #expect(Self.sharedFoodFields.isDisjoint(with: Self.privateFoodFields))
        #expect(fields(of: HealthBackup.RecipeIngredient()) == Self.sharedIngredientFields.union(Self.privateIngredientFields))
        #expect(Self.sharedIngredientFields.isDisjoint(with: Self.privateIngredientFields))
    }

    private func food(_ name: String, grams: Double) -> Food {
        Food(
            name: name,
            labelBasis: .serving(ServingSize(name: "1 cup", grams: grams)),
            nutrients: NutrientValues([.energy: 100, .protein: 4])
        )
    }

    private func save(_ name: String, rating: Int? = nil, photo: Data? = nil, _ ingredients: [RecipeIngredientDraft]) throws -> Food {
        try RecipeStore.save(
            nil, name: name, servings: 2, cookedWeightGrams: nil, photo: photo, rating: rating,
            ingredients: ingredients, method: "Simmer.", sourceURL: "https://example.com/r", in: context
        )
    }

    private func cups(_ food: Food, _ count: Double = 1) -> RecipeIngredientDraft {
        RecipeIngredientDraft(food: food, amount: .servings(count, servingName: "1 cup"))
    }

    @Test func aNestedRecipeExportsEveryFoodOnceWithoutPrivateFields() throws {
        let lentils = food("Lentils", grams: 200)
        let tomato = food("Tomato", grams: 120)
        let muffin = food("Muffin", grams: 80)
        let rice = food("Rice", grams: 150)
        lentils.notes = "Rinse first"
        lentils.isFavorite = true
        lentils.thumbnailData = Data([1, 2, 3])
        lentils.barcode = "00012345678905"
        rice.referenceID = "cnf:1234"
        rice.menuItemID = "4F2E9C1B-7A35-4D0E-B6C8-92D1E5A7F304/rice|"
        for item in [lentils, tomato, muffin, rice] { context.insert(item) }

        let sauce = try save("Sauce", rating: 4, photo: Data([9, 9]), [cups(lentils), cups(tomato), cups(muffin)])
        // Lentils are used twice, but export once.
        let dish = try save(
            "Dish", rating: 5,
            [cups(rice), RecipeIngredientDraft(food: sauce, amount: .servings(1, servingName: RecipeCalculator.servingName)), cups(lentils)]
        )
        dish.notes = "Family favourite"
        dish.isFavorite = true
        RecipeStore.delete([muffin], in: context)
        try context.save()

        #expect(RecipeShareExporter.problem(for: dish) == nil)
        let shared = try RecipeShareExporter.sharedRecipe(for: dish, exportedAt: Date(timeIntervalSince1970: 1_796_000_000), appVersion: "1.2.3")

        // Depth-first: dish, rice, sauce, lentils, tomato (the muffin is gone).
        #expect(shared.foods.map(\.name) == ["Dish", "Rice", "Sauce", "Lentils", "Tomato"])
        #expect(shared.foods.map(\.id) == ["food-1", "food-2", "food-3", "food-4", "food-5"])
        #expect(shared.recipeID == "food-1")
        #expect(shared.appVersion == "1.2.3")

        for record in shared.foods {
            #expect(record.notes == nil)
            #expect(record.isFavorite == nil)
            #expect(record.createdAt == nil)
            #expect(record.modifiedAt == nil)
            #expect(record.rating == nil)
            #expect(record.menuItemID == nil)
            for ingredient in record.ingredients ?? [] { #expect(ingredient.createdAt == nil) }
        }
        // Only a recipe keeps its photo.
        #expect(shared.foods.filter { $0.thumbnail != nil }.map(\.name) == ["Sauce"])

        let lentilRecord = try #require(shared.food(id: "food-4"))
        #expect(lentilRecord.barcode == "00012345678905")
        #expect(shared.food(id: "food-2")?.referenceID == "cnf:1234")
        let dishRecord = try #require(shared.root)
        #expect(dishRecord.recipeMethod == "Simmer.")
        #expect(dishRecord.recipeSourceURL == "https://example.com/r")
        #expect(dishRecord.ingredients?.map(\.foodID) == ["food-2", "food-3", "food-4"])

        // The deleted muffin stays in Sauce as a snapshot without a link.
        let sauceRow = try #require(shared.food(id: "food-3")?.ingredients?.last)
        #expect(sauceRow.foodID == nil)
        #expect(sauceRow.name == "Muffin")
        #expect(sauceRow.nutrients != nil)

        // The file decodes and validates.
        let decoded = try SharedRecipeCodec.decode(try SharedRecipeCodec.encode(shared))
        #expect(decoded.foods.count == 5)
        #expect(decoded.root?.name == "Dish")
    }

    @Test func aStaleIngredientInANestedRecipeCantBeShared() throws {
        let oats = Food(name: "Oats", labelBasis: .serving(ServingSize(name: "1 packet", grams: 40)), nutrients: NutrientValues([.energy: 150]))
        context.insert(oats)
        let inner = try save("Porridge", [RecipeIngredientDraft(food: oats, amount: .grams(80))])
        let outer = try save("Breakfast", [RecipeIngredientDraft(food: inner, amount: .servings(1, servingName: RecipeCalculator.servingName))])
        #expect(RecipeShareExporter.problem(for: outer) == nil)

        // The serving loses its weight, so 80 g no longer converts.
        oats.labelBasis = .serving(ServingSize(name: "1 packet"))
        oats.nutrients = NutrientValues([.energy: 160])
        RecipeStore.foodDidChange(oats, in: context)

        #expect(RecipeShareExporter.problem(for: outer) == .staleIngredient(recipeName: "Porridge"))
        #expect(RecipeShareExporter.problem(for: oats) == .notARecipe)
        #expect(throws: RecipeShareProblem.staleIngredient(recipeName: "Porridge")) {
            try RecipeShareExporter.sharedRecipe(for: outer)
        }
        #expect(throws: RecipeShareProblem.notARecipe) { try RecipeShareExporter.sharedRecipe(for: oats) }
    }

    @Test func fileNamesAreSafe() throws {
        let tomato = food("Tomato", grams: 100)
        context.insert(tomato)
        let odd = try save("  Mom's: soup/stew?  ", [cups(tomato)])
        #expect(RecipeShareExporter.fileName(for: odd) == "Mom's- soup-stew-.htrecipe")
        let long = try save(String(repeating: "a", count: 150), [cups(tomato)])
        #expect(RecipeShareExporter.fileName(for: long) == String(repeating: "a", count: 100) + ".htrecipe")
        let dots = try save("...", [cups(tomato)])
        #expect(RecipeShareExporter.fileName(for: dots) == "Recipe.htrecipe")
    }
}

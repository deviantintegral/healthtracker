import Foundation
import HealthCore
import Observation
import Testing

@testable import HealthScreenModels

/// Stands in for the app's ingredient draft: a label per 100 g with an
/// energy value, and a food key.
private struct Ingredient: RecipeEditorIngredient {
    let id = UUID()
    var name: String
    var kcalPer100g: Double = 100
    var amount: EntryAmount = .grams(100)
    var storedFoodKey: AnyHashable?
    var isUncopiedReference = false

    init(_ name: String, kcalPer100g: Double = 100, grams: Double = 100, food: Int? = nil, reference: Bool = false) {
        self.name = name
        self.kcalPer100g = kcalPer100g
        self.amount = .grams(grams)
        self.storedFoodKey = food
        self.isUncopiedReference = reference
    }

    var values: RecipeIngredientValues {
        RecipeIngredientValues(basis: .per100Grams, nutrients: NutrientValues([.energy: kcalPer100g]), amount: amount)
    }
}

private struct Line: RecipeUnmatchedLine {
    let id = UUID()
    let text: String
}

private typealias Model = RecipeEditorModel<Ingredient, Line>

@MainActor private let oil = Ingredient("Oil", kcalPer100g: 800, grams: 10, food: 1)
@MainActor private let bread = Ingredient("Bread", kcalPer100g: 250, grams: 40, food: 2)

@MainActor private func newRecipe(ingredients: [Ingredient] = [oil]) -> Model {
    Model(name: "Toast", servings: 1, ingredients: ingredients)
}

@MainActor private func saved(of ingredients: [Ingredient]) -> SavedRecipe {
    SavedRecipe(
        name: "Toast", servings: 2, cookedWeightGrams: nil, photo: nil, rating: 4,
        method: "Toast it.", sourceURL: "https://example.com/toast",
        rows: ingredients.map { .init(foodKey: $0.storedFoodKey, amount: $0.amount) }
    )
}

@MainActor
struct RecipeEditorModelTests {
    @Test func saveWaitsForEverythingTheFormNeedsAndHandsOverTheValues() {
        let model = newRecipe()
        #expect(model.canSave)
        // 10 g of oil at 800 kcal per 100 g, for one serving.
        #expect(model.calculation.perServing[.energy] == 80)

        model.name = "  "
        #expect(!model.canSave)
        model.name = "Toast"
        model.servings = nil
        #expect(!model.canSave)
        model.servings = 1
        model.removeIngredient(oil.id)
        #expect(!model.canSave)
        model.addIngredient(oil)

        // A link that isn't a web link blocks Save; a blank one doesn't.
        model.sourceLink = "not a link"
        #expect(!model.canSave)
        #expect(model.saveValues() == nil)
        model.sourceLink = "example.com/toast"
        #expect(model.canSave)
        model.sourceLink = ""
        #expect(model.canSave)

        model.sourceLink = "example.com/toast"
        model.rating = 9
        let values = model.saveValues()
        #expect(values?.sourceURL == "https://example.com/toast")
        #expect(values?.ingredients.map(\.name) == ["Oil"])
        #expect(values?.servings == 1)
    }

    @Test func unsavedChangesCompareTheFormWithTheSavedSnapshot() {
        let rows = [oil, bread]
        let make = { (ingredients: [Ingredient]) -> Model in
            Model(
                saved: saved(of: rows), name: "Toast", servings: 2, ingredients: ingredients,
                method: "Toast it.", sourceLink: "https://example.com/toast", rating: 4
            )
        }
        #expect(newRecipe().hasUnsavedChanges)
        #expect(!make(rows).hasUnsavedChanges)

        // Differences that do not count: spacing and a link typed without its
        // scheme.
        let same = make(rows)
        same.name = " Toast\n"
        same.method = "  Toast it.  "
        same.sourceLink = "example.com/toast"
        #expect(!same.hasUnsavedChanges)

        let edits: [(Model) -> Void] = [
            { $0.name = "Toasts" },
            { $0.servings = 3 },
            { $0.cookedWeightGrams = 300 },
            { $0.method = "" },
            { $0.sourceLink = "" },
            { $0.sourceLink = "not a link" },
            { $0.rating = nil },
            { $0.setPhoto(Data([1])) },
            { $0.setAmount(.grams(20), ofIngredient: $0.ingredients[0].id) },
            { $0.removeIngredient(bread.id) },
            { $0.moveIngredient(oil.id, by: 1) },
        ]
        for edit in edits {
            let model = make(rows)
            edit(model)
            #expect(model.hasUnsavedChanges)
        }

        // Another food in a row, or a reference food not copied yet.
        #expect(make([oil, Ingredient("Bread", food: 3, reference: false)]).hasUnsavedChanges)
        #expect(make([oil, Ingredient("Bread", grams: 40, food: 2, reference: true)]).hasUnsavedChanges)
    }

    @Test func ingredientsMoveRemoveAndChangeAmount() {
        let items = (1...5).map { Ingredient("I\($0)", kcalPer100g: Double($0) * 10) }
        let model = newRecipe(ingredients: items)
        func names() -> [String] { model.ingredients.map(\.name) }

        #expect(!model.canMoveUp(items[0].id))
        #expect(model.canMoveDown(items[0].id))
        #expect(!model.canMoveDown(items[4].id))
        model.moveIngredient(items[0].id, by: -1)
        model.moveIngredient(items[4].id, by: 1)
        #expect(names() == ["I1", "I2", "I3", "I4", "I5"])
        model.moveIngredient(items[1].id, by: -1)
        #expect(names() == ["I2", "I1", "I3", "I4", "I5"])

        // Drags follow a list's move handler: the destination is a position in
        // the list before the move.
        model.moveIngredients(from: [0], to: 3)
        #expect(names() == ["I1", "I3", "I2", "I4", "I5"])
        model.moveIngredients(from: [3, 4], to: 0)
        #expect(names() == ["I4", "I5", "I1", "I3", "I2"])

        model.removeIngredients(at: [0, 2])
        #expect(names() == ["I5", "I3", "I2"])
        model.removeIngredient(UUID())
        #expect(names() == ["I5", "I3", "I2"])

        // The summary follows an amount: 100 g of I5 and I3 and I2 is 100 kcal.
        #expect(model.calculation.perServing[.energy] == 100)
        model.setAmount(.grams(200), ofIngredient: items[4].id)
        #expect(model.calculation.perServing[.energy] == 150)
    }

    @Test func importedLinesGoBackToTheirPlaceAndBlockSaveUntilHandled() {
        let flour = Ingredient("Flour", food: 5)
        let water = Line(text: "2 cups water")
        let salt = Ingredient("Salt", food: 6)
        let yeast = Line(text: "1 tsp yeast")
        let model = Model(
            name: "Bread", servings: 4,
            importedRows: [.matched(flour, line: "500 g flour"), .unmatched(water), .matched(salt, line: "1 tsp salt"), .unmatched(yeast)]
        )
        #expect(model.ingredients.map(\.name) == ["Flour", "Salt"])
        #expect(model.unmatched.map(\.text) == ["2 cups water", "1 tsp yeast"])
        #expect(model.importedLines[salt.id] == "1 tsp salt")
        #expect(!model.canSave)

        // An ingredient the user adds later sits after the imported ones.
        let butter = Ingredient("Butter", food: 7)
        model.addIngredient(butter)

        // The yeast, resolved first, lands before the butter; the water, after.
        let yeastFood = Ingredient("Dry yeast", food: 8)
        model.resolve(yeast.id, with: yeastFood)
        #expect(model.ingredients.map(\.name) == ["Flour", "Salt", "Dry yeast", "Butter"])
        let waterFood = Ingredient("Water", food: 9)
        model.resolve(water.id, with: waterFood)
        #expect(model.ingredients.map(\.name) == ["Flour", "Water", "Salt", "Dry yeast", "Butter"])
        #expect(model.importedLines[waterFood.id] == "2 cups water")
        #expect(model.unmatched.isEmpty)
        #expect(model.canSave)

        // Resolving a line twice does nothing.
        model.resolve(water.id, with: Ingredient("Water again"))
        #expect(model.ingredients.count == 5)

        // A removed line also unblocks Save.
        let other = Model(name: "Bread", servings: 4, ingredients: [flour], importedRows: [.unmatched(water)])
        #expect(!other.canSave)
        other.removeUnmatched(water.id)
        #expect(other.canSave)
    }

    @Test func aStalePhotoLoadIsIgnoredAndSaveWaitsForTheCurrentOne() {
        let model = newRecipe()
        let first = model.beginPhotoLoad()
        #expect(model.isLoadingPhoto)
        #expect(!model.canSave)
        let second = model.beginPhotoLoad()

        // The slow first load finishes after the second began: ignored, and
        // the editor is still waiting for the second.
        #expect(!model.finishPhotoLoad(first))
        #expect(model.isLoadingPhoto)
        #expect(model.finishPhotoLoad(second))
        model.setPhoto(Data([1, 2]))
        #expect(model.photo == Data([1, 2]))
        #expect(model.canSave)

        // Choosing a photo another way, or removing it, drops a load.
        let third = model.beginPhotoLoad()
        model.setPhoto(Data([3]))
        #expect(!model.finishPhotoLoad(third))
        let fourth = model.beginPhotoLoad()
        model.removePhoto()
        #expect(model.photo == nil)
        #expect(!model.finishPhotoLoad(fourth))
        #expect(model.canSave)
    }

    @Test func aSuggestedNameReplacesOnlyTheMealsDefaultAndIsAskedOnce() {
        let model = Model(name: "Lunch, 3 May", mealName: "Lunch, 3 May")
        #expect(model.nameIsMealDefault)
        #expect(model.beginNameSuggestion())
        #expect(!model.beginNameSuggestion())

        #expect(!model.applyNameSuggestion(nil))
        #expect(!model.applyNameSuggestion("   "))
        #expect(model.name == "Lunch, 3 May")
        #expect(model.applyNameSuggestion("\"Peanut butter toast.\""))
        #expect(model.name == "Peanut butter toast")
        #expect(!model.nameIsMealDefault)

        // A name the user typed is never replaced.
        let typed = Model(name: "Lunch, 3 May", mealName: "Lunch, 3 May")
        typed.name = "My lunch"
        #expect(!typed.applyNameSuggestion("Peanut butter toast"))
        #expect(typed.name == "My lunch")

        // Only a new recipe from a meal asks.
        #expect(!Model(name: "Toast").beginNameSuggestion())
        #expect(!Model(saved: saved(of: []), name: "Toast", mealName: "Toast").beginNameSuggestion())
    }

    @Test func viewsAreToldWhenSaveEnablementChanges() {
        let model = newRecipe()
        let changed = SaveFlag()
        withObservationTracking {
            _ = model.canSave
        } onChange: {
            changed.value = true
        }
        #expect(!changed.value)
        model.servings = nil
        #expect(changed.value)
    }
}

private final class SaveFlag: @unchecked Sendable {
    var value = false
}

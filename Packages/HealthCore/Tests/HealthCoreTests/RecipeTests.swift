import Foundation
import Testing
@testable import HealthCore

struct RecipeCalculationTests {
    /// 1 cup (200 g) of cooked lentils.
    private let lentils = RecipeIngredientValues(
        basis: .serving(ServingSize(name: "1 cup", grams: 200)),
        nutrients: NutrientValues([.energy: 230, .protein: 18, .totalFat: 0.8]),
        amount: .servings(2, servingName: "1 cup")
    )
    /// Per 100 g, with no fat stated.
    private let tomatoes = RecipeIngredientValues(
        basis: .per100Grams,
        nutrients: NutrientValues([.energy: 20, .protein: 1]),
        amount: .grams(400)
    )
    /// Per 100 ml.
    private let stock = RecipeIngredientValues(
        basis: .per100Milliliters,
        nutrients: NutrientValues([.energy: 5, .protein: 0.5, .totalFat: 0.1]),
        amount: .milliliters(500)
    )

    private func approximately(_ a: Double?, _ b: Double, tolerance: Double = 1e-9) -> Bool {
        guard let a else { return false }
        return abs(a - b) <= tolerance
    }

    @Test func sumsMixedBasesAndDividesIntoServings() {
        let result = RecipeCalculator.calculate(ingredients: [lentils, tomatoes, stock], servings: 4, cookedWeightGrams: nil)
        #expect(result.problems.isEmpty)
        // 460 + 80 + 25 kcal; 36 + 4 + 2.5 g protein.
        #expect(approximately(result.total[.energy], 565))
        #expect(approximately(result.total[.protein], 42.5))
        #expect(approximately(result.perServing[.energy], 141.25))
        #expect(approximately(result.perServing[.protein], 10.625))
        #expect(result.basis == .serving(ServingSize(name: RecipeCalculator.servingName, kind: .serving)))
    }

    @Test func aNutrientSomeIngredientsDontStateIsAPartialSumAndIncomplete() {
        let result = RecipeCalculator.calculate(ingredients: [lentils, tomatoes, stock], servings: 4, cookedWeightGrams: nil)
        // Tomatoes don't state fat: 1.6 + 0.5 g is a lower bound.
        #expect(approximately(result.total[.totalFat], 2.1))
        #expect(result.incomplete == [.totalFat])
        // Nutrients no ingredient states stay unknown, not incomplete.
        #expect(result.total[.sodium] == nil)
    }

    @Test func anIngredientsOwnIncompleteNutrientsPassUpwards() {
        let inner = RecipeCalculator.calculate(ingredients: [lentils, tomatoes], servings: 2, cookedWeightGrams: nil)
        #expect(inner.incomplete == [.totalFat])
        let nested = RecipeIngredientValues(
            basis: inner.basis,
            nutrients: inner.perServing,
            incomplete: inner.incomplete,
            amount: .servings(1, servingName: RecipeCalculator.servingName)
        )
        // Stock states fat, and so does the nested recipe, but the nested
        // recipe's fat is itself a lower bound.
        let outer = RecipeCalculator.calculate(ingredients: [nested, stock], servings: 1, cookedWeightGrams: nil)
        #expect(outer.incomplete == [.totalFat])
        #expect(approximately(outer.total[.energy], 270 + 25))
    }

    @Test func aCookedWeightLetsARecipeBeLoggedInGrams() throws {
        let result = RecipeCalculator.calculate(ingredients: [lentils, tomatoes], servings: 4, cookedWeightGrams: 1000)
        #expect(result.basis == .serving(ServingSize(name: RecipeCalculator.servingName, grams: 250, kind: .serving)))
        // 540 kcal in 1000 g, so 100 g is 54 kcal.
        let factor = try ServingScaler.factor(for: .grams(100), basis: result.basis, servings: [])
        #expect(approximately((result.perServing[.energy] ?? 0) * factor, 54))
    }

    @Test func withoutACookedWeightGramsCantBeLogged() {
        let result = RecipeCalculator.calculate(ingredients: [lentils], servings: 2, cookedWeightGrams: nil)
        #expect(!ServingScaler.canScale(.grams(100), basis: result.basis, servings: []))
        #expect(ServingScaler.canScale(.servings(1, servingName: RecipeCalculator.servingName), basis: result.basis, servings: []))
    }

    @Test func anIngredientThatCantBeScaledIsReportedNotGuessed() {
        let perServingOnly = RecipeIngredientValues(
            basis: .serving(ServingSize(name: "1 bar")),
            nutrients: NutrientValues([.energy: 200]),
            amount: .grams(50)
        )
        let result = RecipeCalculator.calculate(ingredients: [lentils, perServingOnly], servings: 2, cookedWeightGrams: nil)
        #expect(result.problems == [.unscalableIngredient(index: 1)])
        #expect(approximately(result.total[.energy], 460))
    }

    @Test func invalidRecipesReportTheirProblems() {
        #expect(RecipeCalculator.calculate(ingredients: [], servings: 2, cookedWeightGrams: nil).problems == [.noIngredients])
        let noServings = RecipeCalculator.calculate(ingredients: [lentils], servings: 0, cookedWeightGrams: nil)
        #expect(noServings.problems == [.invalidServings])
        #expect(noServings.perServing.isEmpty)
        #expect(RecipeCalculator.calculate(ingredients: [lentils], servings: 2, cookedWeightGrams: 0).problems == [.invalidCookedWeight])
    }

    @Test func aLoggedEntrysIncompleteNutrientsReachTheDaysTotals() {
        let recipePortion = LoggedNutrition(nutrients: NutrientValues([.energy: 300, .totalFat: 4]), incomplete: [.totalFat])
        let apple = LoggedNutrition(nutrients: NutrientValues([.energy: 95, .totalFat: 0.3]))
        let total = DailyNutrition.total(logged: [recipePortion, apple])
        #expect(total.totals[.energy] == 395)
        #expect(total.incomplete == [.totalFat])
        // Without the stored list, both state fat and nothing is incomplete.
        #expect(DailyNutrition.total(of: [recipePortion.nutrients, apple.nutrients]).incomplete.isEmpty)
    }
}

struct RecipeGraphTests {
    // Foods are named by string. "pizza" contains "dough" and "sauce";
    // "dough" contains "flour"; "sauce" contains "tomato" and "spice";
    // "spice" is a recipe too.
    private let graph = RecipeGraph(recipes: [
        ("pizza", ["dough", "sauce", "cheese"]),
        ("dough", ["flour", "water"]),
        ("sauce", ["tomato", "spice"]),
        ("spice", ["paprika"]),
    ])

    @Test func aRecipeCantContainItselfDirectlyOrThroughNesting() throws {
        #expect(try !graph.canAdd("pizza", to: "pizza"))
        // Adding pizza to dough would make dough contain itself.
        #expect(try !graph.canAdd("pizza", to: "dough"))
        // Transitively: pizza → sauce → spice.
        #expect(try !graph.canAdd("pizza", to: "spice"))
        #expect(try !graph.canAdd("sauce", to: "spice"))
        #expect(try graph.canAdd("spice", to: "dough"))
        #expect(try graph.canAdd("flour", to: "sauce"))
        // A new recipe (not in the graph yet) can take anything but itself.
        #expect(try graph.canAdd("pizza", to: "calzone"))
    }

    @Test func candidatesLeaveOutTheRecipeAndRecipesThatContainIt() throws {
        let foods = ["pizza", "dough", "sauce", "spice", "flour", "water", "tomato", "paprika", "cheese"]
        #expect(try graph.candidates(for: "spice", among: foods) == ["dough", "flour", "water", "tomato", "paprika", "cheese"])
        #expect(try graph.candidates(for: nil, among: foods) == foods)
    }

    @Test func theUpdateOrderRecalculatesInnerRecipesFirst() {
        // A chain: paprika → spice → sauce → pizza.
        #expect(graph.updateOrder(after: "paprika") == RecipeUpdateOrder(order: ["spice", "sauce", "pizza"], inLoop: []))
        #expect(graph.updateOrder(after: "pizza").order.isEmpty)
        #expect(graph.updateOrder(after: "olive oil").order.isEmpty)
    }

    @Test func aDiamondRecalculatesEachRecipeOnceAfterBothItsParts() {
        // Oil is in dressing and marinade, which are both in the salad bowl;
        // dressing also contains the marinade.
        let diamond = RecipeGraph(recipes: [
            ("bowl", ["dressing", "marinade", "oil"]),
            ("dressing", ["oil", "marinade"]),
            ("marinade", ["oil"]),
        ])
        let order = diamond.updateOrder(after: "oil").order
        #expect(order.sorted() == ["bowl", "dressing", "marinade"])
        let position = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        #expect(position["marinade"]! < position["dressing"]!)
        #expect(position["dressing"]! < position["bowl"]!)
    }

    @Test func aStoredLoopIsReportedInsteadOfRecursingForever() throws {
        // Two devices each added one recipe to the other before syncing.
        // Broth also uses the bones but isn't in the loop; soup contains
        // the loop.
        let looped = RecipeGraph(recipes: [
            ("stew", ["stock"]),
            ("stock", ["bones", "stew"]),
            ("soup", ["stock"]),
            ("broth", ["bones"]),
        ])
        // Only the recipes in the loop are left out; the others still
        // recalculate.
        let update = looped.updateOrder(after: "bones")
        #expect(update.inLoop == ["stew", "stock"])
        #expect(update.order == ["soup", "broth"])
        #expect(throws: RecipeGraphError.self) { try looped.canAdd("bones", to: "stew") }
        // A loop elsewhere doesn't stop editing an unrelated recipe.
        #expect(try looped.canAdd("soup", to: "bread"))
        #expect(throws: RecipeGraphError.self) { try looped.candidates(for: "stew", among: ["soup", "bones"]) }
        #expect(looped.containsLoop(through: "stew"))
        #expect(!looped.containsLoop(through: "soup"))
        #expect(!graph.containsLoop(through: "pizza"))
    }
}

struct RecipeSaveCheckTests {
    private func check(
        nameIsBlank: Bool = false, ingredients: [RecipeIngredientValues], servings: Double? = 1, cookedWeight: Double? = nil,
        unmatchedLines: Int = 0, linkIsInvalid: Bool = false, photoIsLoading: Bool = false
    ) -> RecipeSaveCheck {
        let calculation = RecipeCalculator.calculate(ingredients: ingredients, servings: servings, cookedWeightGrams: cookedWeight)
        return RecipeSaveCheck(
            nameIsBlank: nameIsBlank, problems: calculation.problems, unmatchedLines: unmatchedLines,
            linkIsInvalid: linkIsInvalid, photoIsLoading: photoIsLoading
        )
    }

    private let lentils = RecipeIngredientValues(basis: .per100Grams, nutrients: NutrientValues([.energy: 116]), amount: .grams(200))
    /// Cups of a food with no cup size.
    private let stale = RecipeIngredientValues(basis: .per100Grams, nutrients: NutrientValues([.energy: 116]), amount: .servings(1, servingName: "1 cup"))

    @Test func aNamedRecipeWithAServingAndAnIngredientCanSave() {
        #expect(check(ingredients: [lentils]).canSave)
        #expect(check(ingredients: [lentils]).first == nil)
    }

    @Test func reasonsComeInAFixedOrder() {
        #expect(check(nameIsBlank: true, ingredients: [], servings: nil).reasons == [.name, .servings, .noIngredients])
        let all = check(
            nameIsBlank: true, ingredients: [stale, lentils, stale], servings: 0, cookedWeight: -1,
            unmatchedLines: 3, linkIsInvalid: true, photoIsLoading: true
        )
        #expect(all.reasons == [.name, .servings, .cookedWeight, .unmatchedLines(3), .unconvertibleAmount, .invalidLink, .photoLoading])
        #expect(!all.canSave)
        // Lines waiting for a food are the ingredients still to come.
        #expect(check(ingredients: [], unmatchedLines: 1).reasons == [.unmatchedLines(1)])
    }
}

struct RecipeNamesTests {
    @Test func theNextFreeNameSkipsNumbersInUse() {
        #expect(RecipeNames.nextFree(" Lentil soup ", existing: ["Chili"]) == "Lentil soup")
        #expect(RecipeNames.nextFree("Lentil soup", existing: ["Chili", " lentil SOUP "]) == "Lentil soup 2")
        #expect(RecipeNames.nextFree("Lentil soup", existing: ["Lentil soup", "lentil soup 2", "Lentil soup 4"]) == "Lentil soup 3")
        #expect(RecipeNames.nextFree("", existing: [""]) == "")
    }
}

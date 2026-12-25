import Foundation
import HealthCore
import Testing

private func fixture(_ name: String) throws -> String {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "html", subdirectory: "Fixtures"))
    return try String(contentsOf: url, encoding: .utf8)
}

private func page(_ json: String) -> String {
    "<html><head><script type=\"application/ld+json\">\(json)</script></head><body></body></html>"
}

struct RecipeBlockReaderTests {
    @Test func readsARecipeInAGraphSkippingMalformedBlocks() throws {
        let recipe = try #require(RecipeBlockReader.recipe(inHTML: try fixture("recipe-page-graph")))
        #expect(recipe.name == "Weeknight Lentil Soup & Greens")
        #expect(recipe.yield == "4")
        #expect(recipe.servings == 4)
        #expect(recipe.ingredients.map(\.text) == [
            "1 tbsp olive oil",
            "1 onion, finely chopped",
            "2–3 cloves garlic, minced",
            "1 cup (200 g) dried red lentils",
            "1 ½ litres vegetable stock",
            "1 (400 g) can diced tomatoes",
            "2 cups baby spinach",
            "Salt and pepper, to taste",
        ])
        #expect(recipe.method == """
            Make the soup

            Heat the oil in a large pot and cook the onion until soft, about 5 minutes.

            Add the garlic, lentils, stock and tomatoes. Simmer for 20 minutes.

            To finish

            Stir in the spinach until wilted, then season with salt and pepper.
            """)
    }

    @Test func readsAPlainObjectOrAListWithEveryInstructionShape() throws {
        let plain = try #require(RecipeBlockReader.recipe(inHTML: page("""
            {"@context": "https://schema.org", "@type": "Recipe", "name": "Toast", "recipeYield": 2,
             "recipeIngredient": ["2 slices bread"], "recipeInstructions": "Toast the bread.<br>Butter it."}
            """)))
        #expect(plain.name == "Toast")
        #expect(plain.yield == "2")
        #expect(plain.method == "Toast the bread.\n\nButter it.")

        let list = try #require(RecipeBlockReader.recipe(inHTML: page("""
            [{"@type": "Organization", "name": "Site"},
             {"@type": "http://schema.org/Recipe", "name": "Tea", "recipeYield": "Serves 1",
              "recipeIngredient": ["1 tea bag", "250 ml water"],
              "recipeInstructions": ["Boil the water.", "Steep the tea &amp; enjoy."]}]
            """)))
        #expect(list.name == "Tea")
        #expect(list.servings == 1)
        #expect(list.method == "Boil the water.\n\nSteep the tea & enjoy.")

        let steps = try #require(RecipeBlockReader.recipe(inHTML: page("""
            {"@type": "Recipe", "name": "Rice", "recipeIngredient": ["1 cup rice"],
             "recipeInstructions": [{"@type": "HowToStep", "text": "Rinse."}, {"@type": "HowToStep", "name": "Cook."}]}
            """)))
        #expect(steps.method == "Rinse.\n\nCook.")
        #expect(steps.yield == "")
        #expect(steps.servings == nil)
    }

    @Test func pagesWithoutARecipeHaveNone() {
        #expect(RecipeBlockReader.recipe(inHTML: page(#"{"@type": "Article", "name": "News"}"#)) == nil)
        #expect(RecipeBlockReader.recipe(inHTML: page("{broken")) == nil)
        #expect(RecipeBlockReader.recipe(inHTML: "<html><body>Hello</body></html>") == nil)
    }
}

struct RecipePageTextTests {
    @Test func aPageWithoutABlockGivesItsTextTitleMethodAndIngredientLines() throws {
        let html = try fixture("recipe-page-plain")
        #expect(RecipeBlockReader.recipe(inHTML: html) == nil)
        #expect(RecipePageText.title(html: html) == "Grandma's Oat Cookies")

        let text = RecipePageText.visibleText(html: html)
        #expect(!text.contains("analytics"))
        #expect(!text.contains("font-family"))
        #expect(!text.contains("About"))
        #expect(!text.contains("Copyright"))
        #expect(!text.contains("ad slot"))
        #expect(text.contains("Grandma’s Oat Cookies"))

        let recipe = ImportedRecipe.fromText(text, title: RecipePageText.title(html: html), source: .link("https://example.com/cookies"))
        #expect(recipe.name == "Grandma's Oat Cookies")
        #expect(recipe.yield == "Makes 24 cookies")
        #expect(recipe.servings == 24)
        #expect(recipe.ingredients.map(\.text) == [
            "1 cup butter, softened", "¾ cup brown sugar", "2 large eggs",
            "1½ cups all-purpose flour", "3 cups rolled oats", "1 tsp baking soda",
        ])
        #expect(recipe.method == """
            Cream the butter and sugar until light.
            Beat in the eggs, then stir in the flour, oats and baking soda.
            Drop spoonfuls onto a tray and bake at 180°C for 12 minutes.
            """)
        #expect(recipe.sourceLink == "https://example.com/cookies")
    }

    @Test func modelTextStartsNearTheIngredientsAndIsCapped() {
        let intro = String(repeating: "Story line.\n", count: 500)
        let text = intro + "Ingredients\n1 cup rice\n" + String(repeating: "x", count: 10_000)
        let modelText = RecipePageText.modelText(text)
        #expect(modelText.count == RecipePageText.modelTextLimit)
        #expect(modelText.contains("Ingredients\n1 cup rice"))
        #expect(modelText.hasPrefix("Story line."))
        #expect(RecipePageText.modelText("Short page") == "Short page")
        // OCR text with CRLF line endings.
        let crlf = String(repeating: "Story line.\r\n", count: 30) + "Ingredients\r\n1 cup rice"
        #expect(RecipePageText.modelText(crlf).hasSuffix("Ingredients\n1 cup rice"))
    }

    @Test(arguments: ["You'll need", "You’ll need:", "YOU&rsquo;LL NEED"])
    func findsTheIngredientsHeadingWithEitherApostrophe(heading: String) {
        let text = RecipePageText.plainText(fromMarkup: "<p>2 days ahead</p><h2>\(heading)</h2><p>1 cup rice</p>")
        #expect(IngredientLineParser.ingredientLines(in: text) == ["1 cup rice"])
    }

    @Test func decodesEntities() {
        #expect(RecipePageText.line(fromMarkup: "Fish &amp; chips &#189; &#xBD; &frac14; caf&eacute; &bogus; <i>now</i>") == "Fish & chips ½ ½ ¼ café &bogus; now")
    }
}

struct RecipeMethodSplitterTests {
    @Test func takesTheTextUnderAMethodHeadingUpToTheNextHeading() {
        let text = """
            Pancakes
            Ingredients
            1 cup flour
            DIRECTIONS:
            Whisk everything.
            Cook on a hot pan.
            Recipe Notes
            Use buttermilk if you have it.
            """
        #expect(RecipeMethodSplitter.method(in: text) == "Whisk everything.\nCook on a hot pan.")
    }

    @Test func stopsAtTheCapAndNeedsAHeading() {
        let line = String(repeating: "a", count: 99)
        let long = "Method\n" + Array(repeating: line, count: 100).joined(separator: "\n")
        let method = RecipeMethodSplitter.method(in: long)
        #expect(method.map { $0.count <= RecipeMethodSplitter.characterLimit } == true)
        #expect(method.map { $0.count > RecipeMethodSplitter.characterLimit - 100 } == true)
        #expect(RecipeMethodSplitter.method(in: "Mix it all.\nBake it.") == nil)
        #expect(RecipeMethodSplitter.method(in: "Steps\nNotes\nNothing") == nil)
    }
}

struct RecipeLinkTests {
    @Test func normalisesWebLinksAndRefusesOthers() {
        #expect(RecipeLink.parse("   ") == .empty)
        #expect(RecipeLink.parse(" example.com/soup ") == .valid("https://example.com/soup"))
        #expect(RecipeLink.parse("http://example.com/soup?x=1") == .valid("https://example.com/soup?x=1"))
        #expect(RecipeLink.parse("HTTPS://Example.com") == .valid("https://Example.com"))
        #expect(RecipeLink.parse("example.com:8080/soup") == .valid("https://example.com:8080/soup"))
        #expect(RecipeLink.parse("ftp://example.com/file") == .invalid)
        #expect(RecipeLink.parse("mailto:cook@example.com") == .invalid)
        #expect(RecipeLink.parse("javascript:alert(1)") == .invalid)
        #expect(RecipeLink.parse("https://") == .invalid)
        #expect(RecipeLink.parse("not a link") == .invalid)
        #expect(RecipeLink.normalized("example.com") == "https://example.com")
    }
}

struct RecipeYieldTests {
    @Test func readsServingsFromCommonYields() {
        #expect(RecipeYield.parse("4") == .init(servings: 4, isRange: false))
        #expect(RecipeYield.parse("Serves 4") == .init(servings: 4, isRange: false))
        #expect(RecipeYield.parse("4 servings") == .init(servings: 4, isRange: false))
        #expect(RecipeYield.parse("Makes 12 cookies") == .init(servings: 12, isRange: false))
        #expect(RecipeYield.parse("4-6 servings") == .init(servings: 4, isRange: true))
        #expect(RecipeYield.parse("Serves 4 to 6") == .init(servings: 4, isRange: true))
        #expect(RecipeYield.parse("Yield: 8 portions") == .init(servings: 8, isRange: false))
        #expect(RecipeYield.parse("1 loaf") == nil)
        #expect(RecipeYield.parse("") == nil)
        #expect(RecipeYield.parse("Serves 0") == nil)
    }
}

struct IngredientLineParserTests {
    private func parsed(_ line: String) -> ParsedIngredientLine? { IngredientLineParser.parse(line) }

    @Test func splitsQuantityUnitAndFood() {
        #expect(parsed("2 cups flour, sifted") == ParsedIngredientLine(text: "2 cups flour, sifted", quantity: 2, unit: "cup", food: "flour"))
        #expect(parsed("1 1/2 Tbsp. olive oil")?.quantity == 1.5)
        #expect(parsed("1 1/2 Tbsp. olive oil")?.unit == "tbsp")
        #expect(parsed("1 1/2 Tbsp. olive oil")?.food == "olive oil")
        #expect(parsed("½ tsp salt").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [0.5, "tsp", "salt"])
        #expect(parsed("1½ cups milk")?.quantity == 1.5)
        #expect(parsed("2–3 cloves garlic, minced").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [2, "clove", "garlic"])
        #expect(parsed("2 to 3 cloves garlic")?.quantity == 2)
        #expect(parsed("1,5 kg potatoes").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [1.5, "kg", "potatoes"])
        #expect(parsed("1,000 g flour").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [1000, "g", "flour"])
        #expect(parsed("200g dark chocolate").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [200, "g", "dark chocolate"])
        #expect(parsed("two eggs").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [2, nil, "eggs"])
        #expect(parsed("a pinch of salt").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [1, "pinch", "salt"])
        #expect(parsed("1 lb ground beef")?.unit == "lb")
        #expect(parsed("8 fl oz cream")?.unit == "floz")
    }

    @Test func prefersMetricInParenthesesAndDropsNotes() {
        #expect(parsed("1 cup (125 g) all-purpose flour").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [125, "g", "all-purpose flour"])
        #expect(parsed("1 (400 g) can diced tomatoes").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [400, "g", "diced tomatoes"])
        #expect(parsed("1 (14 oz) can chickpeas").map { [$0.quantity, $0.unit, $0.food] as [AnyHashable?] } == [1, "can", "chickpeas"])
        #expect(parsed("250 g (2 cups) flour")?.quantity == 250)
        #expect(parsed("1 onion (optional), diced")?.food == "onion")
        #expect(parsed("Salt and pepper, to taste") == ParsedIngredientLine(text: "Salt and pepper, to taste", quantity: nil, unit: nil, food: "Salt and pepper"))
    }

    @Test func dropsHeadersAndLinesWithoutFood() {
        #expect(parsed("For the sauce:") == nil)
        #expect(parsed("Topping:") == nil)
        #expect(parsed("Ingredients") == nil)
        #expect(parsed("2 1/2") == nil)
        #expect(parsed("  ") == nil)
        #expect(parsed("• 1 cup rice")?.food == "rice")
    }

    @Test func fallbackLinesStartWithAQuantityAndStopAtTheMethod() {
        let text = """
            Banana Bread
            Serves 8
            Ingredients
            3 ripe bananas
            For the topping:
            2 tbsp sugar
            A little love
            Method
            1. Mash the bananas.
            2 Bake for an hour.
            """
        #expect(IngredientLineParser.ingredientLines(in: text) == ["3 ripe bananas", "2 tbsp sugar"])
        #expect(IngredientLineParser.yieldLine(in: text) == "Serves 8")
        #expect(IngredientLineParser.ingredientLines(in: "1. Preheat the oven\n2 eggs") == ["2 eggs"])
    }
}

struct IngredientMatcherTests {
    private let cup = ServingSize(name: "1 cup (125 g)", grams: 125)

    private func food(_ id: String, _ name: String, basis: LabelBasis = .per100Grams, servings: [ServingSize] = []) -> IngredientCandidate<String> {
        IngredientCandidate(id: id, name: name, basis: basis, servingSizes: servings, rank: 0, isReference: false)
    }

    private func reference(_ id: String, _ name: String, rank: Int = 1, portions: [ServingSize] = []) -> IngredientCandidate<String> {
        IngredientCandidate(id: id, name: name, basis: .per100Grams, servingSizes: portions, rank: rank, isReference: true)
    }

    private func match(_ line: String, uncertain: Bool = false, _ candidates: [IngredientCandidate<String>]) -> IngredientMatch<String> {
        IngredientMatcher.match(IngredientLineParser.parse(line)!, isUncertain: uncertain, candidates: candidates)
    }

    @Test func resolvesOneExactFoodWithAnAmountThatFits() {
        let foods = [food("flour", "Flour", servings: [cup]), food("oat-flour", "Oat flour"), food("egg", "Egg", basis: .serving(ServingSize(name: "1 large egg", grams: 50)))]
        #expect(match("2 cups flour, sifted", foods) == .resolved("flour", .servings(2, servingName: "1 cup (125 g)")))
        #expect(match("200 g flour", foods) == .resolved("flour", .grams(200)))
        #expect(match("2 large eggs", foods) == .resolved("egg", .servings(2, servingName: "1 large egg")))
        // A bare count is never a count of a weighed serving.
        let banana = food("banana", "Banana", basis: .serving(ServingSize(name: "100 g", grams: 100)))
        #expect(match("3 bananas", [banana]) == .unresolved)
        let biscuit = food("biscuit", "Biscuit", basis: .serving(ServingSize(name: "2 biscuits", grams: 30)))
        #expect(match("4 biscuits", [biscuit]) == .resolved("biscuit", .servings(2, servingName: "2 biscuits")))
        // The model was unsure, or there is no amount.
        #expect(match("2 cups flour", uncertain: true, foods) == .unresolved)
        #expect(match("Flour, for dusting", foods) == .unresolved)
    }

    @Test func leavesAmbiguousAndPartialMatchesUnresolved() {
        let foods = [food("a", "Cream"), food("b", "Cream"), food("ice", "Ice cream")]
        #expect(match("100 g cream", foods) == .unresolved)
        // "cream" never matches "Ice cream", and "ice cream" isn't "Cream".
        #expect(match("100 g cream", [food("ice", "Ice cream")]) == .unresolved)
        #expect(match("100 g ice cream", [food("cream", "Cream")]) == .unresolved)
    }

    @Test func prefersTheUsersFoodsThenTheRegionsSource() {
        let ownCopy = food("copy", "Butter, salted")
        let cnf = reference("cnf:1", "Butter, regular", rank: 1, portions: [ServingSize(name: "15 ml", grams: 14.4)])
        let usda = reference("fdc:1", "Butter, salted", rank: 2)
        // The user's Food wins only when it is exact; here only references are.
        #expect(match("1 tbsp butter", [ownCopy, cnf, usda]) == .resolved("cnf:1", .servings(1, servingName: "15 ml")))
        // Two exact matches from the same source are ambiguous.
        let unsalted = reference("cnf:2", "Butter, unsalted", rank: 1)
        #expect(match("1 tbsp butter", [cnf, unsalted, usda]) == .unresolved)
    }

    @Test func usesNamedPortionsAndNeverGuessesADensity() {
        let flour = reference("fdc:2", "Wheat flour, white, all-purpose, enriched, bleached", portions: [ServingSize(name: "1 cup", grams: 125)])
        let sugar = reference("cnf:3", "Sugar, white")
        let line = IngredientLineParser.parse("1 1/2 cups sugar")!
        #expect(IngredientMatcher.match(line, isUncertain: false, candidates: [sugar]) == .unresolved)
        #expect(IngredientMatcher.amount(for: IngredientLineParser.parse("2 cups flour")!, basis: flour.basis, servingSizes: flour.servingSizes) == .servings(2, servingName: "1 cup"))
        #expect(IngredientMatcher.amount(for: IngredientLineParser.parse("250 ml stock")!, basis: .per100Milliliters, servingSizes: []) == .milliliters(250))
        #expect(IngredientMatcher.amount(for: IngredientLineParser.parse("1 cup milk")!, basis: .per100Milliliters, servingSizes: []) == .milliliters(250))
        #expect(IngredientMatcher.amount(for: IngredientLineParser.parse("2 cloves garlic")!, basis: .per100Grams, servingSizes: [ServingSize(name: "1 clove", grams: 3)]) == .servings(2, servingName: "1 clove"))
        #expect(IngredientMatcher.amount(for: IngredientLineParser.parse("2 cloves garlic")!, basis: .per100Grams, servingSizes: []) == nil)
        #expect(IngredientMatcher.amount(for: IngredientLineParser.parse("8 oz cheese")!, basis: .per100Grams, servingSizes: [])
            .map { if case .grams(let grams) = $0 { (grams * 10).rounded() / 10 } else { -1 } } == 226.8)
    }

    @Test func searchQueryIsTheSingularFoodWithoutDescriptors() {
        #expect(IngredientMatcher.searchQuery(for: IngredientLineParser.parse("3 large ripe tomatoes, chopped")!) == "ripe tomato")
        #expect(IngredientMatcher.searchQuery(for: IngredientLineParser.parse("2 cups all-purpose flour")!) == "all purpose flour")
    }

    private func suggestion(_ line: String, _ candidates: [IngredientCandidate<String>]) -> IngredientSuggestion<String>? {
        IngredientMatcher.suggestion(for: IngredientLineParser.parse(line)!, candidates: candidates)
    }

    @Test func suggestsTheBestCandidateForALineLeftUnresolved() {
        let clove = ServingSize(name: "1 clove", grams: 3)
        // An exact name beats one that contains the words, whatever the rank;
        // among equals the lower rank wins, then the given order.
        let powder = food("powder", "Garlic powder")
        let fdc = reference("fdc:1", "Garlic, raw", rank: 2, portions: [clove])
        let raw = reference("cnf:1", "Garlic, raw", rank: 1, portions: [clove])
        let roasted = reference("cnf:2", "Garlic, roasted", rank: 1)
        #expect(match("2 cloves garlic, minced", [powder, fdc, raw, roasted]) == .unresolved)
        #expect(suggestion("2 cloves garlic, minced", [powder, fdc, raw, roasted])
            == IngredientSuggestion(id: "cnf:1", amount: .servings(2, servingName: "1 clove")))
        // The user's own food comes first among names with the food words.
        // Its label can't take cloves, so the user enters the amount.
        #expect(suggestion("2 cloves garlic", [reference("cnf:3", "Bread, garlic"), powder]) == IngredientSuggestion(id: "powder", amount: nil))
        // Descriptors aren't food words, but a name that has them is better.
        #expect(suggestion("100 g chopped onions", [food("onion", "Onion"), food("chopped", "Chopped onions")])?.id == "chopped")
        #expect(suggestion("100 g diced onions", [food("ring", "Onion rings"), food("onion", "Onion")])?.id == "onion")
        #expect(suggestion("1 cup lentils, rinsed", [food("cooked", "Lentils, cooked", servings: [ServingSize(name: "1 cup", grams: 198)])])
            == IngredientSuggestion(id: "cooked", amount: .servings(1, servingName: "1 cup")))
        // The user's own "Lentils, …" before a reference food's.
        #expect(suggestion("1 cup lentils, rinsed", [reference("cnf:9", "Lentils, flour"), food("cooked", "Lentils, cooked")])?.id == "cooked")
    }

    @Test func suggestsNothingWithoutAllOfTheFoodWords() {
        #expect(suggestion("1 cup vegetable broth", [food("oil", "Vegetable oil"), reference("cnf:1", "Carrot, raw")]) == nil)
        #expect(suggestion("100 g cream", []) == nil)
    }

    @Test func onlyLinesWithNothingMeasurableHaveNoAmount() {
        func hasNoAmount(_ line: String) -> Bool { IngredientMatcher.hasNoAmount(IngredientLineParser.parse(line)!) }
        for line in ["Salt and pepper, to taste", "Oil for frying", "Flour, for dusting", "Fresh basil (optional)"] {
            #expect(hasNoAmount(line), "\(line)")
        }
        // After the first two, lines with an amount the parser doesn't read.
        for line in ["1 onion", "a pinch of salt", "Juice of 1 lemon", "Butter, 100 g", "Half an onion", "A small onion",
                     "Can of chickpeas", "Zest of two limes", "Sugar (½ cup)", "Juice of a lemon", "Large can of chickpeas",
                     "Small onion, diced", "Scant cup sugar", "Heaping tablespoon of peanut butter", "I cup flour", "Dozen eggs",
                     "Couple of eggs", "Several cloves of garlic", "Tomatoes, a can"] {
            #expect(!hasNoAmount(line), "\(line)")
        }
    }
}

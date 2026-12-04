import Foundation
import Testing
import HealthCore

private let medium = ServingSize(name: "1 medium (118 g)", grams: 118)
private let halfCup = ServingSize(name: "½ cup (40 g)", grams: 40)
private let slice = ServingSize(name: "1 slice (30 g)", grams: 30)

private func food(
    _ id: String,
    _ name: String,
    brand: String? = nil,
    basis: LabelBasis = .per100Grams,
    servings: [ServingSize] = [],
    favorite: Bool = false,
    lastLoggedAt: Date? = nil,
    lastAmount: EntryAmount? = nil
) -> SpokenFoodCandidate<String> {
    SpokenFoodCandidate(id: id, name: name, brand: brand, basis: basis, servingSizes: servings, isFavorite: favorite, lastLoggedAt: lastLoggedAt, lastAmount: lastAmount)
}

struct SpokenFoodMatcherTests {
    @Test func exactBeatsPrefixBeatsWordAndOnlyExactIsSingle() {
        let foods = [
            food("word", "Greek Yogurt Plain"),
            food("prefix", "Yogurt Parfait"),
            food("exact", "Yogurt", servings: [ServingSize(name: "1 cup", grams: 245)]),
        ]
        #expect(SpokenFoodMatcher.match(food: "yogurt", amount: "a cup", candidates: foods) == .single("exact", .servings(1, servingName: "1 cup")))
        // Without the exact food, the best tier is prefix, and a lone prefix
        // match is still only a candidate.
        #expect(SpokenFoodMatcher.match(food: "yogurt", amount: nil, candidates: Array(foods.prefix(2))) == .several(["prefix"]))
        #expect(SpokenFoodMatcher.match(food: "plain yogurt", amount: nil, candidates: foods) == .several(["word"]))
        #expect(SpokenFoodMatcher.match(food: "pizza", amount: nil, candidates: foods) == .none)
        #expect(SpokenFoodMatcher.ranked("yogurt", candidates: foods).map(\.id) == ["exact", "prefix", "word"])
    }

    @Test func normalisationIgnoresCaseAccentsPunctuationPluralsAndArticles() {
        let foods = [
            food("brulee", "Crème Brûlée", servings: [medium]),
            food("berries", "Mixed Berries", servings: [halfCup]),
            food("padThai", "Pad Thai!", servings: [slice]),
        ]
        #expect(SpokenFoodMatcher.match(food: "the creme brulees", amount: nil, candidates: foods) == .single("brulee", .servings(1, servingName: medium.name)))
        #expect(SpokenFoodMatcher.match(food: "mixed berry", amount: nil, candidates: foods) == .single("berries", .servings(1, servingName: halfCup.name)))
        #expect(SpokenFoodMatcher.match(food: "pad-thai", amount: nil, candidates: foods) == .single("padThai", .servings(1, servingName: slice.name)))
    }

    @Test func brandInEitherOrderIsExact() {
        let foods = [
            food("dempster", "Bagel", brand: "Dempster's", servings: [medium]),
            food("plain", "Bagel", servings: [medium]),
        ]
        #expect(SpokenFoodMatcher.match(food: "dempsters bagel", amount: nil, candidates: foods) == .single("dempster", .servings(1, servingName: medium.name)))
        #expect(SpokenFoodMatcher.match(food: "bagel dempster's", amount: nil, candidates: foods) == .single("dempster", .servings(1, servingName: medium.name)))
        // Two exact matches are never a single.
        #expect(SpokenFoodMatcher.match(food: "bagel", amount: nil, candidates: foods) == .several(["dempster", "plain"]))
    }

    @Test func tiesOrderByFavouriteThenRecencyButNeverPromoteAWeakMatch() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let foods = [
            food("old", "Apple", brand: "A", lastLoggedAt: now.addingTimeInterval(-100)),
            food("new", "Apple", brand: "B", lastLoggedAt: now),
            food("fav", "Apple", brand: "C", favorite: true),
            food("weakFav", "Apple Pie", favorite: true, lastLoggedAt: now),
        ]
        #expect(SpokenFoodMatcher.match(food: "apple", amount: nil, candidates: foods) == .several(["fav", "new", "old"]))
        #expect(SpokenFoodMatcher.match(food: "apple", amount: nil, candidates: [foods[3]]) == .several(["weakFav"]))

        let many = (0..<8).map { food("f\($0)", "Tea \($0)") }
        guard case .several(let ids) = SpokenFoodMatcher.match(food: "tea", amount: nil, candidates: many) else {
            Issue.record("expected several")
            return
        }
        #expect(ids.count == SpokenFoodMatcher.maxCandidates)
    }

    @Test func amountsMapToServingsCountsAndMeasures() {
        let apple = (basis: LabelBasis.per100Grams, servings: [medium])
        let a = { (spoken: String) in SpokenFoodMatcher.amount(spoken, basis: apple.basis, servingSizes: apple.servings, lastAmount: nil) }
        #expect(a("a medium") == .servings(1, servingName: medium.name))
        #expect(a("two mediums") == .servings(2, servingName: medium.name))
        #expect(a("150 grams") == .grams(150))
        #expect(a("150g") == .grams(150))
        #expect(a("2 kg") == .grams(2000))
        #expect(a("1.5") == .servings(1.5, servingName: medium.name))
        #expect(a("one and a half") == .servings(1.5, servingName: medium.name))
        #expect(a("1 1/2") == .servings(1.5, servingName: medium.name))
        #expect(a("half a medium") == .servings(0.5, servingName: medium.name))
        // Grams on a per-100 g label are fine; millilitres aren't.
        #expect(a("250 ml") == nil)
        // A serving the food doesn't have is never guessed.
        #expect(a("a slice") == nil)

        let oats = SpokenFoodMatcher.amount("a cup", basis: .serving(halfCup), servingSizes: [], lastAmount: nil)
        #expect(oats == .servings(2, servingName: halfCup.name))
        let spoons = SpokenFoodMatcher.amount("3 tablespoons", basis: .per100Grams, servingSizes: [ServingSize(name: "1 tbsp (15 g)", grams: 15)], lastAmount: nil)
        #expect(spoons == .servings(3, servingName: "1 tbsp (15 g)"))
        let milk = SpokenFoodMatcher.amount("half a litre", basis: .per100Milliliters, servingSizes: [], lastAmount: nil)
        #expect(milk == .milliliters(500))
    }

    @Test func aBasisThatCantTakeGramsNeedsAnAmount() {
        let cookie = food("cookie", "Cookie", basis: .serving(ServingSize(name: "1 cookie")))
        #expect(SpokenFoodMatcher.match(food: "cookie", amount: "30 grams", candidates: [cookie]) == .needsAmount("cookie", [ServingSize(name: "1 cookie")]))
        #expect(SpokenFoodMatcher.match(food: "cookie", amount: "a large", candidates: [cookie]) == .needsAmount("cookie", [ServingSize(name: "1 cookie")]))
        #expect(SpokenFoodMatcher.match(food: "cookie", amount: "two", candidates: [cookie]) == .single("cookie", .servings(2, servingName: "1 cookie")))
    }

    @Test func noAmountDefaultsToTheLastAmountThenTheLabelServing() {
        let last = SpokenFoodMatcher.amount(nil, basis: .serving(halfCup), servingSizes: [], lastAmount: .grams(60))
        #expect(last == .grams(60))
        // A last amount that no longer scales falls back to the label's serving.
        let stale = SpokenFoodMatcher.amount("  ", basis: .serving(halfCup), servingSizes: [], lastAmount: .servings(1, servingName: "gone"))
        #expect(stale == .servings(1, servingName: halfCup.name))
        // Per-100 g with no servings and no history: nothing to default to.
        let rice = food("rice", "Rice")
        #expect(SpokenFoodMatcher.amount(nil, basis: .per100Grams, servingSizes: [], lastAmount: nil) == nil)
        #expect(SpokenFoodMatcher.match(food: "rice", amount: nil, candidates: [rice]) == .needsAmount("rice", []))
    }

    @Test func aPhraseWithTheAmountInsideIsSplit() {
        let foods = [
            food("apple", "Apple", servings: [medium]),
            food("toast", "Toast", basis: .serving(slice)),
            food("pie", "Pie", servings: [slice]),
        ]
        #expect(SpokenFoodMatcher.match(food: "a medium apple", amount: nil, candidates: foods) == .single("apple", .servings(1, servingName: medium.name)))
        #expect(SpokenFoodMatcher.match(food: "two slices of toast", amount: nil, candidates: foods) == .single("toast", .servings(2, servingName: slice.name)))
        #expect(SpokenFoodMatcher.match(food: "200 g of apples", amount: nil, candidates: foods) == .single("apple", .grams(200)))
        // A split amount that fits nothing still pins the food.
        #expect(SpokenFoodMatcher.match(food: "a large apple", amount: nil, candidates: foods) == .needsAmount("apple", [medium]))
        // A second food isn't taken for an amount of the last one, so the
        // eggs aren't dropped without a word.
        #expect(SpokenFoodMatcher.match(food: "two eggs and toast", amount: nil, candidates: foods) == .none)
        // Words that aren't an amount aren't split off.
        #expect(SpokenFoodMatcher.match(food: "apple pie", amount: nil, candidates: foods) == .none)
        // With a separate amount, no split is attempted.
        #expect(SpokenFoodMatcher.match(food: "a medium apple", amount: "one", candidates: foods) == .none)
    }

    @Test func aRecipeIsLoggedByTheServing() {
        // RecipeCalculator's basis: one "serving", with grams when the
        // cooked weight is known.
        let chili = food("chili", "Turkey chili", basis: .serving(ServingSize(name: RecipeCalculator.servingName, grams: 350)))
        let serving = RecipeCalculator.servingName
        #expect(SpokenFoodMatcher.match(food: "turkey chili", amount: nil, candidates: [chili]) == .single("chili", .servings(1, servingName: serving)))
        #expect(SpokenFoodMatcher.match(food: "turkey chili", amount: "two servings", candidates: [chili]) == .single("chili", .servings(2, servingName: serving)))
        #expect(SpokenFoodMatcher.match(food: "a portion of turkey chili", amount: nil, candidates: [chili]) == .single("chili", .servings(1, servingName: serving)))
        #expect(SpokenFoodMatcher.match(food: "half a portion of turkey chili", amount: nil, candidates: [chili]) == .single("chili", .servings(0.5, servingName: serving)))
        #expect(SpokenFoodMatcher.match(food: "turkey chili", amount: "200 grams", candidates: [chili]) == .single("chili", .grams(200)))
        // Without a cooked weight, grams don't fit and Siri asks.
        let soup = food("soup", "Lentil soup", basis: .serving(ServingSize(name: RecipeCalculator.servingName)))
        #expect(SpokenFoodMatcher.match(food: "lentil soup", amount: "200 grams", candidates: [soup]) == .needsAmount("soup", [ServingSize(name: RecipeCalculator.servingName)]))
    }

    @Test func changedAmountKeepsTheUnitForABareNumber() {
        let basis = LabelBasis.serving(slice)
        let toast = [ServingSize(name: "1 cup", grams: 120)]
        #expect(SpokenFoodMatcher.changedAmount("two", current: .servings(1, servingName: "1 cup"), basis: basis, servingSizes: toast) == .servings(2, servingName: "1 cup"))
        #expect(SpokenFoodMatcher.changedAmount("200", current: .grams(150), basis: basis, servingSizes: toast) == .grams(200))
        // A unit is resolved like a new amount.
        #expect(SpokenFoodMatcher.changedAmount("three slices", current: .grams(150), basis: basis, servingSizes: toast) == .servings(3, servingName: "1 slice (30 g)"))
        // Millilitres don't fit a label with only weights.
        #expect(SpokenFoodMatcher.changedAmount("2", current: .milliliters(250), basis: basis, servingSizes: toast) == nil)
        #expect(SpokenFoodMatcher.changedAmount("", current: .grams(150), basis: basis, servingSizes: toast) == nil)
    }

    @Test func amountPhraseIsTheWordsBeforeTheChosenFood() {
        let toast = food("toast", "Toast", brand: "Dempster's", servings: [slice])
        #expect(SpokenFoodMatcher.amountPhrase(in: "two slices of toast", for: toast) == "two slice")
        #expect(SpokenFoodMatcher.amountPhrase(in: "a slice of Dempster's toast", for: toast) == "a slice")
        #expect(SpokenFoodMatcher.amountPhrase(in: "toast", for: toast) == nil)
        // The phrase resolves against the chosen food's servings.
        #expect(SpokenFoodMatcher.amount("two slice", basis: .per100Grams, servingSizes: [slice], lastAmount: nil) == .servings(2, servingName: "1 slice (30 g)"))
    }
}

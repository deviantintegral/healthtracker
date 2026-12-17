import Foundation
import Testing
import HealthCore

private func date(_ iso: String) -> Date {
    try! Date(iso, strategy: .iso8601)
}

struct RecentFoodsTests {
    private func use(_ food: String?, _ iso: String, key: String = UUID().uuidString, amount: EntryAmount = .servings(1, servingName: "1 cup")) -> LoggedFoodUse<String> {
        LoggedFoodUse(foodID: food, key: key, loggedAt: date(iso), amount: amount)
    }

    @Test func distinctFoodsMostRecentFirstWithTheirLastAmount() {
        let ranked = RecentFoods.rank([
            use("oats", "2026-03-01T08:00:00Z", amount: .servings(1, servingName: "1 cup")),
            use("banana", "2026-03-02T08:00:00Z"),
            use("oats", "2026-03-03T08:00:00Z", amount: .grams(60)),
            use("coffee", "2026-03-02T09:00:00Z"),
        ])
        #expect(ranked.map(\.foodID) == ["oats", "coffee", "banana"])
        #expect(ranked.first?.lastAmount == .grams(60))
        #expect(ranked.first?.lastLoggedAt == date("2026-03-03T08:00:00Z"))
    }

    @Test func entriesWhoseFoodWasDeletedAreSkipped() {
        let ranked = RecentFoods.rank([
            use(nil, "2026-03-03T08:00:00Z"),
            use("oats", "2026-03-01T08:00:00Z"),
        ])
        #expect(ranked.map(\.foodID) == ["oats"])
    }

    @Test func rankingStopsAtTheLimit() {
        let uses = (0..<15).map { use("food\($0)", "2026-03-01T08:\(String(format: "%02d", $0)):00Z") }
        let ranked = RecentFoods.rank(uses)
        #expect(ranked.count == 10)
        #expect(ranked.first?.foodID == "food14")
        #expect(RecentFoods.rank(uses, limit: 3).map(\.foodID) == ["food14", "food13", "food12"])
    }

    @Test func tiesAreBrokenByKeyWhateverTheInputOrder() {
        let same = "2026-03-01T08:00:00Z"
        let a = use("yogurt", same, key: "A", amount: .grams(100))
        let b = use("oats", same, key: "B", amount: .grams(40))
        let c = use("yogurt", same, key: "C", amount: .grams(175))
        for order in [[a, b, c], [c, b, a], [b, c, a]] {
            let ranked = RecentFoods.rank(order)
            #expect(ranked.map(\.foodID) == ["yogurt", "oats"])
            #expect(ranked.first?.lastAmount == .grams(100))
        }
    }

    @Test func lastAmountIsTheMostRecentEntrysAmount() {
        #expect(RecentFoods.lastAmount(in: [LoggedFoodUse<String>]()) == nil)
        let amount = RecentFoods.lastAmount(in: [
            use("oats", "2026-03-03T08:00:00Z", amount: .grams(60)),
            use("oats", "2026-03-04T08:00:00Z", amount: .servings(2, servingName: "1 cup")),
            use("oats", "2026-03-01T08:00:00Z", amount: .grams(30)),
        ])
        #expect(amount == .servings(2, servingName: "1 cup"))
    }
}

struct AmountPrefillTests {
    private let cup = LabelBasis.serving(ServingSize(name: "1 cup", grams: 40))

    @Test func lastAmountIsUsedOnlyWhileItStillScales() {
        let last = EntryAmount.servings(2, servingName: "1 cup")
        // The last amount comes back in the unit it was logged in.
        #expect(AmountPrefill.initialAmount(lastAmount: last, basis: cup, servingSizes: []) == last)
        #expect(AmountPrefill.initialAmount(lastAmount: .grams(80), basis: cup, servingSizes: []) == .grams(80))
        // The serving was removed, or the label lost its weight: one of the
        // label's serving.
        #expect(AmountPrefill.initialAmount(lastAmount: .servings(1, servingName: "1 bowl"), basis: cup, servingSizes: []) == .servings(1, servingName: "1 cup"))
        #expect(AmountPrefill.initialAmount(lastAmount: .grams(80), basis: .serving(ServingSize(name: "1 cup")), servingSizes: []) == .servings(1, servingName: "1 cup"))
        #expect(AmountPrefill.initialAmount(lastAmount: nil, basis: cup, servingSizes: []) == .servings(1, servingName: "1 cup"))
        #expect(AmountPrefill.initialAmount(lastAmount: nil, basis: .per100Grams, servingSizes: []) == .grams(100))
        // A drink with a measured volume starts in millilitres.
        let measure = [ServingSize(name: "250 ml", grams: 257.819, milliliters: 250)]
        #expect(AmountPrefill.initialAmount(lastAmount: nil, basis: .per100Grams, servingSizes: measure, foodName: "Milk, fluid, 2%") == .milliliters(100))
    }
}

struct RelogRuleTests {
    @Test func currentLabelWhenTheFoodExistsAndTheAmountScales() {
        let label = FoodLabelScale(basis: .serving(ServingSize(name: "1 slice", grams: 35)), servingSizes: [])
        #expect(RelogRule.source(amount: .servings(2, servingName: "1 slice"), currentLabel: label) == .currentLabel)
        #expect(RelogRule.source(amount: .grams(70), currentLabel: label) == .currentLabel)
    }

    @Test func previousSnapshotWhenTheFoodIsGone() {
        #expect(RelogRule.source(amount: .grams(70), currentLabel: nil) == .previousSnapshot)
    }

    @Test func previousSnapshotWhenTheAmountNoLongerScales() {
        // "2 tbsp" was removed from the food since the entry was logged.
        let label = FoodLabelScale(basis: .per100Grams, servingSizes: [ServingSize(name: "1 cup", grams: 240)])
        #expect(RelogRule.source(amount: .servings(1, servingName: "2 tbsp"), currentLabel: label) == .previousSnapshot)
        #expect(RelogRule.source(amount: .milliliters(250), currentLabel: label) == .previousSnapshot)
    }
}

struct LogAgainRuleTests {
    private let today = LoggedDay(year: 2026, month: 3, day: 10)
    private let yesterday = LoggedDay(year: 2026, month: 3, day: 9)

    private func meal(_ id: Int, _ type: MealType, _ iso: String, on day: LoggedDay) -> MealSlot<Int> {
        MealSlot(id: id, mealType: type, timestamp: date(iso), day: day)
    }

    @Test func anEntryFromAnotherDayGoesToTodaysMealOfTheSameType() {
        let source = meal(1, .breakfast, "2026-03-09T12:00:00Z", on: yesterday)
        let todays = [
            meal(2, .lunch, "2026-03-10T16:00:00Z", on: today),
            meal(3, .breakfast, "2026-03-10T12:00:00Z", on: today),
        ]
        #expect(LogAgainRule.target(forEntryIn: source, today: today, todaysMeals: todays) == .existing(3))
    }

    @Test func withSeveralMealsOfThatTypeTheLatestIsUsed() {
        let source = meal(1, .snack, "2026-03-09T20:00:00Z", on: yesterday)
        let todays = [
            meal(2, .snack, "2026-03-10T19:00:00Z", on: today),
            meal(3, .snack, "2026-03-10T14:00:00Z", on: today),
        ]
        #expect(LogAgainRule.target(forEntryIn: source, today: today, todaysMeals: todays) == .existing(2))
    }

    @Test func withNoMealOfThatTypeANewOneIsMade() {
        let source = meal(1, .dinner, "2026-03-09T23:00:00Z", on: yesterday)
        let todays = [meal(2, .breakfast, "2026-03-10T12:00:00Z", on: today)]
        #expect(LogAgainRule.target(forEntryIn: source, today: today, todaysMeals: todays) == .newMeal(.dinner))
        #expect(LogAgainRule.target(forEntryIn: source, today: today, todaysMeals: []) == .newMeal(.dinner))
    }

    @Test func anEntryOnTodayGoesBackIntoItsOwnMeal() {
        // A later breakfast exists, but the copy stays with the original.
        let source = meal(1, .breakfast, "2026-03-10T11:00:00Z", on: today)
        let todays = [source, meal(2, .breakfast, "2026-03-10T13:00:00Z", on: today)]
        #expect(LogAgainRule.target(forEntryIn: source, today: today, todaysMeals: todays) == .existing(1))
    }

    @Test func aWholeMealIsOfferedOnlyWhenItIsNotOnToday() {
        let past = meal(1, .lunch, "2026-03-09T16:00:00Z", on: yesterday)
        let current = meal(2, .lunch, "2026-03-10T16:00:00Z", on: today)
        #expect(LogAgainRule.canLogMealAgain(past, today: today))
        #expect(!LogAgainRule.canLogMealAgain(current, today: today))
        #expect(LogAgainRule.target(forMeal: past, today: today, todaysMeals: [current]) == .existing(2))
        #expect(LogAgainRule.target(forMeal: current, today: today, todaysMeals: [current]) == nil)
    }

    @Test func aMealTypeTargetsTodaysLatestMealOfThatTypeOrANewOne() {
        let todays = [
            meal(1, .breakfast, "2026-03-10T12:00:00Z", on: today),
            meal(2, .breakfast, "2026-03-10T14:00:00Z", on: today),
            meal(3, .lunch, "2026-03-10T17:00:00Z", on: today),
            // Not today, so ignored even if passed in.
            meal(4, .dinner, "2026-03-09T23:00:00Z", on: yesterday),
        ]
        #expect(LogAgainRule.target(forMealType: .breakfast, today: today, todaysMeals: todays) == .existing(2))
        #expect(LogAgainRule.target(forMealType: .lunch, today: today, todaysMeals: todays) == .existing(3))
        #expect(LogAgainRule.target(forMealType: .dinner, today: today, todaysMeals: todays) == .newMeal(.dinner))
    }
}

struct PasteRuleTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    @Test func keepsTheSourcesLocalTimeOfDayOnTheShownDay() {
        // 07:45 in Toronto on 9 March.
        let source = date("2026-03-09T11:45:00Z")
        let pasted = PasteRule.timestamp(of: source, sourceTimeZone: toronto, onto: LoggedDay(year: 2026, month: 3, day: 2), timeZone: toronto)
        // 2 March is still EST (UTC−5).
        #expect(pasted == date("2026-03-02T12:45:00Z"))
        #expect(LoggedDay(date: pasted, timeZone: toronto) == LoggedDay(year: 2026, month: 3, day: 2))
    }

    @Test func usesTheCurrentTimeZoneForTheNewMeal() {
        // Logged at 19:30 in Tokyo; pasted while in Toronto.
        let source = date("2026-03-09T10:30:00Z")
        let pasted = PasteRule.timestamp(of: source, sourceTimeZone: tokyo, onto: LoggedDay(year: 2026, month: 3, day: 12), timeZone: toronto)
        #expect(pasted == date("2026-03-12T23:30:00Z"))
    }

    @Test func pastingOntoTodayKeepsALaterTimeOfDay() {
        // Pasting a 19:00 dinner onto today in the morning still gives 19:00.
        let source = date("2026-03-09T23:00:00Z")
        let today = LoggedDay(year: 2026, month: 3, day: 10)
        let pasted = PasteRule.timestamp(of: source, sourceTimeZone: toronto, onto: today, timeZone: toronto)
        #expect(pasted == date("2026-03-10T23:00:00Z"))
        #expect(LoggedDay(date: pasted, timeZone: toronto) == today)
    }
}

struct FavoriteRuleTests {
    @Test func theFoodFormKeepsAFavouriteChangedElsewhereUnlessTheUserChangedIt() {
        // Starred elsewhere while the form was open, untouched in the form.
        #expect(FavoriteRule.savedValue(form: false, whenOpened: false, current: true))
        // Unstarred elsewhere, untouched in the form.
        #expect(!FavoriteRule.savedValue(form: true, whenOpened: true, current: false))
        // Changed in the form: the form wins.
        #expect(FavoriteRule.savedValue(form: true, whenOpened: false, current: false))
        #expect(!FavoriteRule.savedValue(form: false, whenOpened: true, current: true))
        // A new food takes the form's value.
        #expect(FavoriteRule.savedValue(form: true, whenOpened: nil, current: false))
        #expect(!FavoriteRule.savedValue(form: false, whenOpened: nil, current: true))
    }
}

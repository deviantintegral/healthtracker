import Foundation
import HealthCore
import HealthStore
import SwiftData
import Testing
@testable import HealthIntents

/// The Siri actions against an in-memory store, as the intents use them:
/// the confirm-when-unsure rules, writes only through HealthStore's helpers
/// (versions, tombstones), Health weights refused, and answers that match
/// Today and Trends.
@MainActor
struct SiriActionsTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    /// 12:30 in Toronto on 10 March 2026.
    private let now = try! Date("2026-03-10T16:30:00Z", strategy: .iso8601)
    private let units = SiriAnswers.Units(energy: .kilocalories, weight: .kilograms, locale: Locale(identifier: "en_CA"))
    private var today: LoggedDay { LoggedDay(year: 2026, month: 3, day: 10) }

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
        context.autosaveEnabled = false
    }

    private var actions: SiriActions {
        SiriActions(context: context, now: now, timeZone: toronto, units: units)
    }

    @discardableResult
    private func food(_ name: String, brand: String? = nil, serving: String = "1 serving", grams: Double? = nil, kcal: Double) -> Food {
        let food = Food(name: name, brand: brand, labelBasis: .serving(ServingSize(name: serving, grams: grams)), nutrients: NutrientValues([.energy: kcal, .protein: kcal / 20]))
        context.insert(food)
        return food
    }

    private func entries() throws -> [FoodEntry] {
        try ModelContext(context.container).fetch(FetchDescriptor<FoodEntry>())
    }

    /// Counts the saves `body` makes on the test context.
    private func saves(_ body: () throws -> Void) rethrows -> Int {
        final class Counter: @unchecked Sendable { var value = 0 }
        let counter = Counter()
        let observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: context, queue: nil) { _ in counter.value += 1 }
        defer { NotificationCenter.default.removeObserver(observer) }
        try body()
        return counter.value
    }

    // MARK: Logging food

    @Test func anExactSingleMatchIsLoggedWithItsAmountAndSeveralItemsShareOneMealAndOneSave() throws {
        food("Egg", serving: "1 large (50 g)", grams: 50, kcal: 72)
        food("Toast", serving: "1 slice (35 g)", grams: 35, kcal: 90)
        try context.save()

        var items: [SpokenLogItem] = []
        for phrase in ["two eggs", "a slice of toast"] {
            guard case .food(let food, let amount) = try actions.resolve(phrase) else {
                Issue.record("\(phrase) wasn't a single match")
                return
            }
            items.append(SpokenLogItem(food: food, amount: amount))
        }
        #expect(items.map(\.amount) == [.servings(2, servingName: "1 large (50 g)"), .servings(1, servingName: "1 slice (35 g)")])

        var answer = ""
        let count = try saves {
            answer = try actions.log(items, meal: .breakfast, day: nil).answer
        }
        #expect(count == 1)
        let logged = try entries()
        #expect(logged.count == 2)
        #expect(Set(logged.compactMap { $0.meal?.persistentModelID }).count == 1)
        #expect(logged.first?.meal?.mealType == .breakfast)
        #expect(answer == "Logged Egg and Toast for breakfast today.")
    }

    @Test func aSecondLogJoinsTheDaysMealOfThatType() throws {
        let apple = food("Apple", serving: "1 medium (182 g)", grams: 182, kcal: 95)
        try context.save()
        try actions.log([SpokenLogItem(food: apple, amount: .servings(1, servingName: "1 medium (182 g)"))], meal: .lunch, day: nil)
        try actions.log([SpokenLogItem(food: apple, amount: .servings(1, servingName: "1 medium (182 g)"))], meal: .lunch, day: nil)
        #expect(try Meal.on(today, in: context).count == 1)
        #expect(try entries().count == 2)
    }

    @Test func severalMatchesAskAndNoMatchLogsNothing() throws {
        food("Greek yogurt", brand: "Oikos", kcal: 130)
        food("Greek yogurt", brand: "Liberté", kcal: 150)
        try context.save()

        guard case .several(let foods) = try actions.resolve("greek yogurt") else {
            Issue.record("Two foods with one name should ask")
            return
        }
        #expect(foods.count == 2)
        // A prefix match is never logged straight away.
        guard case .several = try actions.resolve("greek") else {
            Issue.record("A prefix match should ask")
            return
        }
        guard case .notFound(let name) = try actions.resolve("banana bread") else {
            Issue.record("An unknown food should be not found")
            return
        }
        #expect(name == "banana bread")
        #expect(try entries().isEmpty)
    }

    @Test func anAmountThatFitsNoServingAsks() throws {
        let rice = Food(name: "Rice", labelBasis: .per100Grams, servingSizes: [], nutrients: NutrientValues([.energy: 130]))
        context.insert(rice)
        try context.save()
        // "two slices" fits neither grams nor a serving.
        guard case .needsAmount(let food) = try actions.resolve("two slices of rice") else {
            Issue.record("An amount that fits nothing should ask")
            return
        }
        // With no amount said, a per-100 g label logs 100 g.
        guard case .food(_, let defaulted) = try actions.resolve("rice") else {
            Issue.record("No amount should use the default")
            return
        }
        #expect(defaulted == .grams(100))
        #expect(actions.amount(answer: "150 grams", for: food) == .grams(150))
        #expect(actions.amount(answer: "two cups", for: food) == nil)
        #expect(actions.amountQuestion(for: food) == "How much Rice? For example 100 g.")
    }

    @Test func aChosenFoodKeepsTheAmountSaidWithIt() throws {
        let oikos = food("Greek yogurt", brand: "Oikos", serving: "¾ cup (175 g)", grams: 175, kcal: 130)
        try context.save()
        #expect(actions.amount(inItem: "two greek yogurts", for: oikos) == .servings(2, servingName: "¾ cup (175 g)"))
        #expect(actions.amount(inItem: "greek yogurt", for: oikos) == .servings(1, servingName: "¾ cup (175 g)"))
    }

    @Test func aRecipePortionIsLoggedByName() throws {
        let beans = food("Black beans", serving: "½ cup (130 g)", grams: 130, kcal: 110)
        let turkey = food("Ground turkey", serving: "100 g", grams: 100, kcal: 150)
        let chili = try RecipeStore.save(
            nil, name: "Turkey chili", servings: 4, cookedWeightGrams: 1400,
            photo: nil, rating: nil, ingredients: [
                RecipeIngredientDraft(food: beans, amount: .servings(4, servingName: "½ cup (130 g)")),
                RecipeIngredientDraft(food: turkey, amount: .grams(500)),
            ],
            in: context
        )
        try context.save()

        guard case .food(let found, let amount) = try actions.resolve("a portion of turkey chili") else {
            Issue.record("A recipe should resolve like any food")
            return
        }
        #expect(found.persistentModelID == chili.persistentModelID)
        let entry = try #require(try actions.log([SpokenLogItem(food: found, amount: amount)], meal: .dinner, day: nil).entries.first)
        // A quarter of (4 × 110 + 5 × 150) kcal.
        #expect(abs((entry.nutrients[.energy] ?? 0) - Double(4 * 110 + 5 * 150) / 4) < 0.001)
        #expect(entry.name == "Turkey chili")
    }

    // MARK: Changing and deleting

    @Test func changingAnEntryBumpsItsVersionAndMovingItLeavesNoEmptyMeal() throws {
        let banana = food("Banana", serving: "1 medium (118 g)", grams: 118, kcal: 105)
        try context.save()
        let entry = try #require(try actions.log([SpokenLogItem(food: banana, amount: .servings(1, servingName: "1 medium (118 g)"))], meal: .breakfast, day: nil).entries.first)
        let version = entry.healthSyncVersion

        #expect(try actions.change(entry, amount: "two", meal: nil, time: nil) == "Changed Banana to 2 × 1 medium (118 g).")
        #expect(entry.amount == .servings(2, servingName: "1 medium (118 g)"))
        #expect(entry.healthSyncVersion == version + 1)

        #expect(try actions.change(entry, amount: nil, meal: .lunch, time: nil) == "Moved Banana to lunch.")
        #expect(entry.meal?.mealType == .lunch)
        #expect(entry.healthSyncVersion == version + 2)
        #expect(try Meal.on(today, in: context).map(\.mealType) == [.lunch])

        #expect(throws: SiriActionError.amountDoesntFit(name: "Banana")) {
            try actions.change(entry, amount: "two litres", meal: nil, time: nil)
        }
    }

    @Test func aSpokenTimeKeepsTheMealsDayAndAmountAndMealChangeTogether() throws {
        let banana = food("Banana", serving: "1 medium (118 g)", grams: 118, kcal: 105)
        try context.save()
        let yesterday = LoggedDay(year: 2026, month: 3, day: 9)
        let entry = try #require(try actions.log([SpokenLogItem(food: banana, amount: .servings(1, servingName: "1 medium (118 g)"))], meal: .breakfast, day: yesterday).entries.first)

        // Siri resolves "8am" to a date today (or tomorrow); only the time
        // of day is kept, on the meal's own day.
        let eightToday = try Date("2026-03-10T12:00:00Z", strategy: .iso8601)
        _ = try actions.change(entry, amount: nil, meal: nil, time: eightToday)
        #expect(entry.meal?.loggedDay == yesterday)
        #expect(entry.meal?.timestamp == (try Date("2026-03-09T12:00:00Z", strategy: .iso8601)))

        #expect(try actions.change(entry, amount: "two", meal: .lunch, time: nil) == "Changed Banana to 2 × 1 medium (118 g) and moved it to lunch.")
        #expect(entry.meal?.mealType == .lunch)
        #expect(entry.meal?.loggedDay == yesterday)
    }

    @Test func nothingToLogAddsNoMeal() throws {
        #expect(throws: SiriActionError.nothingToLog) {
            try actions.log([], meal: .lunch, day: nil)
        }
        #expect(try ModelContext(context.container).fetch(FetchDescriptor<Meal>()).isEmpty)
    }

    @Test func deletingAnEntryLeavesATombstone() throws {
        let banana = food("Banana", kcal: 105)
        try context.save()
        let entry = try #require(try actions.log([SpokenLogItem(food: banana, amount: .servings(1, servingName: "1 serving"))], meal: .snack, day: nil).entries.first)
        let identifier = entry.healthSyncIdentifier
        #expect(actions.deleteQuestion(for: entry) == "Delete Banana from your snack today?")
        #expect(actions.delete(entry) == "Deleted Banana.")
        #expect(try entries().isEmpty)
        #expect(try PendingHealthDeletion.tombstones(in: ModelContext(context.container)).map(\.syncIdentifier) == [identifier])
    }

    @Test func weightsAreLoggedAndHealthWeightsAreRefused() throws {
        let logged = actions.logWeight(kilograms: 82.4, at: nil)
        #expect(logged.answer == "Logged 82.4 kg.")
        #expect(logged.weight.origin == .app)
        #expect(try actions.change(logged.weight, kilograms: 82.0, date: nil) == "Changed your weight to 82.0 kg.")
        #expect(logged.weight.healthSyncVersion == 2)

        let fromHealth = try WeightEntry.upsertFromHealth(sampleUUID: UUID(), date: now, kilograms: 81, sourceName: "Smart Scale", in: context)
        try context.save()
        let refusal = SiriActionError.healthWeightIsReadOnly(sourceName: "Smart Scale")
        #expect(throws: refusal) { try actions.change(fromHealth, kilograms: 80, date: nil) }
        #expect(throws: refusal) { try actions.deleteQuestion(for: fromHealth) }
        #expect(throws: refusal) { try actions.delete(fromHealth) }
        #expect(fromHealth.kilograms == 81)

        #expect(try actions.deleteQuestion(for: logged.weight) == "Delete your weight of 82.0 kg from today?")
        _ = try actions.delete(logged.weight)
        #expect(try PendingHealthDeletion.tombstones(in: ModelContext(context.container)).count == 1)
    }

    // MARK: Quick calories

    private func foodCount() throws -> Int {
        try ModelContext(context.container).fetchCount(FetchDescriptor<Food>())
    }

    @Test func spokenCaloriesLogAQuickEntryWithNoFoodAlongsideFoodsInOneMeal() throws {
        let coffee = food("Coffee", kcal: 5)
        try CalorieGoal.set(kilocalories: 2000, from: today.adding(days: -10), timeZone: toronto, in: context)
        try context.save()

        guard case .quickCalories(let pizza) = try actions.resolve("2 slices of pizza at 260 calories each") else {
            Issue.record("An item stating its energy should be quick calories")
            return
        }
        #expect(pizza == QuickCalories(name: "Pizza", energyKilocalories: 260, servings: 2, servingName: "slice"))
        // An item that names no energy still goes to the food matcher.
        guard case .food(let matched, let amount) = try actions.resolve("a coffee") else {
            Issue.record("Coffee should match its food")
            return
        }

        var answer = ""
        let count = try saves {
            answer = try actions.log([SpokenLogItem(food: matched, amount: amount), SpokenLogItem(quickCalories: pizza)], meal: .lunch, day: nil).answer
        }
        #expect(count == 1)
        #expect(try foodCount() == 1)
        let logged = try entries()
        #expect(logged.count == 2)
        #expect(Set(logged.compactMap { $0.meal?.persistentModelID }).count == 1)
        let quick = try #require(logged.first { $0.isQuickCalories })
        #expect(quick.food == nil)
        #expect(quick.name == "Pizza")
        #expect(quick.amount == .servings(2, servingName: "slice"))
        #expect(logged.first { !$0.isQuickCalories }?.food?.persistentModelID == coffee.persistentModelID)
        #expect(try DaySummary.load(day: today, in: context).eatenKilocalories == 525)
        #expect(answer == "Logged Coffee and 2 slices of pizza, 520 calories for lunch today. You have 1,475 calories left.")
    }

    @Test func anUnclearBasisAsksThenEachOrTotalSetsTheEnergy() throws {
        guard case .quickCaloriesBasisUnclear(let parsed) = try actions.resolve("2 slices of pizza, 260 calories") else {
            Issue.record("Two servings with no each or total should ask")
            return
        }
        #expect(actions.quickCaloriesBasisQuestion(for: parsed) == "Is that 260 calories each, or in total?")
        #expect(actions.quickCalories(parsed, basis: QuickCaloriesBasisAppEnum.each.basis)?.totalKilocalories == 520)
        let total = try #require(actions.quickCalories(parsed, basis: QuickCaloriesBasisAppEnum.inTotal.basis))
        #expect(total.energyKilocalories == 130)
        #expect(total.totalKilocalories == 260)
        #expect(try actions.log([SpokenLogItem(quickCalories: total)], meal: .dinner, day: nil).answer == "Logged 2 slices of pizza, 260 calories for dinner today.")
    }

    @Test func typedQuickCaloriesReadCaloriesAsKilocaloriesAndConvertKilojoules() throws {
        let food = try #require(actions.quickCalories(energy: Measurement(value: 260, unit: .kilocalories), name: "Pizza", servings: 2))
        #expect(food == QuickCalories(name: "Pizza", energyKilocalories: 260, servings: 2))
        // Siri may hear "260 calories" as small calories: still 260 kcal.
        #expect(actions.quickCalories(energy: Measurement(value: 260, unit: .calories), name: nil, servings: nil)?.energyKilocalories == 260)
        let fromKilojoules = try #require(actions.quickCalories(energy: Measurement(value: 418.4, unit: .kilojoules), name: "  ", servings: nil))
        #expect(abs(fromKilojoules.energyKilocalories - 100) < 0.000_1)
        #expect(fromKilojoules.servings == 1)

        let logged = try actions.logQuickCalories(food, meal: .lunch, day: nil)
        #expect(logged.entry.isQuickCalories)
        #expect(logged.entry.food == nil)
        #expect(logged.answer == "Logged 2 servings of pizza, 520 calories for lunch today.")
        try actions.logQuickCalories(fromKilojoules, meal: .lunch, day: nil)
        #expect(try Meal.on(today, in: context).count == 1)
        #expect(try entries().map(\.name).sorted() == ["Pizza", "Quick Calories"])
    }

    @Test func invalidQuickCaloriesLogNothing() throws {
        let banana = food("Banana", kcal: 105)
        try context.save()
        #expect(actions.quickCalories(energy: Measurement(value: 0, unit: .kilocalories), name: nil, servings: nil) == nil)
        #expect(actions.quickCalories(energy: Measurement(value: 200, unit: .kilocalories), name: nil, servings: 0) == nil)
        #expect(throws: SiriActionError.invalidQuickCalories) {
            try actions.logQuickCalories(QuickCalories(energyKilocalories: 20_000), meal: .lunch, day: nil)
        }
        guard case .quickCalories(let zero) = try actions.resolve("a cookie, 0 calories") else {
            Issue.record("An item stating its energy should be quick calories")
            return
        }
        // One bad item stops the whole log, foods included.
        #expect(throws: SiriActionError.invalidQuickCalories) {
            try actions.log([SpokenLogItem(food: banana, amount: .servings(1, servingName: "1 serving")), SpokenLogItem(quickCalories: zero)], meal: .lunch, day: nil)
        }
        #expect(try entries().isEmpty)
        #expect(try ModelContext(context.container).fetch(FetchDescriptor<Meal>()).isEmpty)
    }

    // MARK: Questions

    @Test func answersMatchTodayAndTrends() throws {
        let oats = food("Rolled oats", serving: "½ cup (40 g)", grams: 40, kcal: 150)
        try CalorieGoal.set(kilocalories: 2000, from: today.adding(days: -10), timeZone: toronto, in: context)
        try context.save()
        try actions.log([SpokenLogItem(food: oats, amount: .servings(2, servingName: "½ cup (40 g)"))], meal: .breakfast, day: nil)
        try actions.log([SpokenLogItem(food: oats, amount: .servings(1, servingName: "½ cup (40 g)"))], meal: .breakfast, day: today.adding(days: -1))

        let summary = try DaySummary.load(day: today, in: context)
        #expect(summary.remaining == .kilocalories(1700))
        #expect(try actions.caloriesLeft(on: nil) == "You have 1,700 calories left today.")
        #expect(try actions.nutrientTotal(.protein, on: nil) == "You've had 15 g of protein today.")
        #expect(try actions.dayLog(on: today.adding(days: -1), meal: .breakfast) == "Yesterday you had Rolled oats for breakfast.")

        let report = try actions.report(.week)
        #expect(try actions.averageCalories(over: .week) == SiriAnswers.averageCalories(report.calories.summary, range: .week, units: units))
        #expect(report.calories.summary.averageEatenKilocalories == 150)

        #expect(try actions.latestWeight() == "You haven't logged a weight yet.")
        actions.logWeight(kilograms: 82.4, at: now)
        #expect(try actions.latestWeight() == "Your latest weight is 82.4 kg, from today.")
        #expect(try actions.weightTrend(over: .week) == SiriAnswers.weightChange(try actions.report(.week).weight.change, range: .week, units: units))
    }

    @Test func appEnumsMirrorHealthCore() {
        #expect(NutrientAppEnum.allCases.map(\.nutrient) == Nutrient.allCases)
        #expect(TrendRangeAppEnum.allCases.map(\.range) == TrendRange.allCases)
        #expect(MealType.allCases.map { MealTypeAppEnum($0).mealType } == MealType.allCases)
        #expect(QuickCaloriesBasisAppEnum.allCases.map(\.basis) == [.perServing, .total])
    }
}

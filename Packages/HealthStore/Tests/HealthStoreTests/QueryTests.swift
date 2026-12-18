import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct QueryTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    private let march1 = LoggedDay(year: 2026, month: 3, day: 1)

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    @Test func mealsAreOnTheDayOfTheirOwnTimeZone() throws {
        // The same instant is 1 March in Toronto and 2 March in Tokyo.
        let instant = date("2026-03-02T04:30:00Z")
        let torontoMeal = Meal(timestamp: instant, timeZone: toronto)
        let tokyoMeal = Meal(timestamp: instant, timeZone: tokyo)
        let earlier = Meal(timestamp: date("2026-03-01T13:00:00Z"), timeZone: toronto)
        for meal in [torontoMeal, tokyoMeal, earlier] { context.insert(meal) }
        try context.save()

        #expect(try Meal.on(march1, in: context).map(\.timestamp) == [earlier.timestamp, torontoMeal.timestamp])
        #expect(try Meal.on(march1.adding(days: 1), in: context).count == 1)
        #expect(torontoMeal.mealType == .snack)  // 23:30 local
        #expect(earlier.mealType == .breakfast)  // 08:00 local
    }

    @Test func foodSearchMatchesNameOrBrandInsensitively() throws {
        context.insert(Food(name: "Crème fraîche", brand: "Liberté"))
        context.insert(Food(name: "Oats", brand: "Quaker"))
        context.insert(Food(name: "Apple"))
        try context.save()

        #expect(try Food.matching("creme", in: context).map(\.name) == ["Crème fraîche"])
        #expect(try Food.matching("QUAK", in: context).map(\.name) == ["Oats"])
        #expect(try Food.matching(" ", in: context).map(\.name) == ["Apple", "Crème fraîche", "Oats"])
    }

    @Test func settingAGoalTwiceInADayKeepsOneRecord() throws {
        try CalorieGoal.set(kilocalories: 2200, from: march1, timeZone: toronto, in: context)
        try CalorieGoal.set(kilocalories: 2000, from: march1.adding(days: 10), timeZone: toronto, in: context)
        try CalorieGoal.set(kilocalories: 1900, from: march1.adding(days: 10), timeZone: toronto, in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<CalorieGoal>()) == 2)
        #expect(try CalorieGoal.inEffect(on: march1.adding(days: -1), in: context) == nil)
        #expect(try CalorieGoal.inEffect(on: march1.adding(days: 5), in: context)?.kilocalories == 2200)
        #expect(try CalorieGoal.inEffect(on: march1.adding(days: 30), in: context)?.kilocalories == 1900)
    }

    @Test func aGoalRecordsItsSourceAndTheLatestSetForADayWins() throws {
        // Entered by default, stored as nil.
        let typed = try CalorieGoal.set(kilocalories: 2200, from: march1, timeZone: toronto, in: context)
        #expect(typed.source == .entered)
        #expect(typed.sourceRaw == nil)

        // Use This Goal on the same day updates the record and its source.
        let used = try CalorieGoal.set(kilocalories: 1820, from: march1, source: .weightGoal, timeZone: toronto, in: context)
        #expect(used === typed)
        #expect(used.source == .weightGoal)
        try context.save()
        #expect(try DaySummary.load(day: march1.adding(days: 3), in: context).goalSource == .weightGoal)

        // Typing a goal afterwards makes it entered again.
        try CalorieGoal.set(kilocalories: 1900, from: march1, timeZone: toronto, in: context)
        #expect(try CalorieGoal.inEffect(on: march1, in: context)?.source == .entered)

        // A later day's goal has its own source; earlier days keep theirs.
        try CalorieGoal.set(kilocalories: 1700, from: march1.adding(days: 10), source: .weightGoal, timeZone: toronto, in: context)
        try context.save()
        #expect(try DaySummary.load(day: march1.adding(days: 5), in: context).goalSource == .entered)
        #expect(try DaySummary.load(day: march1.adding(days: 12), in: context).goalSource == .weightGoal)
        #expect(try DaySummary.load(day: march1.adding(days: -1), in: context).goalSource == nil)

        // A value this version doesn't know reads as entered.
        used.sourceRaw = "somethingNewer"
        #expect(used.source == .entered)
    }

    @Test func activityUpsertUpdatesAndMergesDuplicates() throws {
        try DailyActivityStore.upsert(day: march1, timeZone: toronto, activeKilocalories: 100, in: context)
        try DailyActivityStore.upsert(day: march1, timeZone: toronto, activeKilocalories: 250, in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<DailyActivity>()) == 1)
        #expect(try DailyActivityStore.activity(for: march1, in: context)?.activeKilocalories == 250)

        // Simulate a second device's record for the same day arriving via sync.
        let duplicate = DailyActivity(day: march1, timeZone: toronto, activeKilocalories: 300)
        duplicate.updatedAt = .now.addingTimeInterval(60)
        context.insert(duplicate)
        try context.save()
        #expect(try DailyActivityStore.activity(for: march1, in: context)?.activeKilocalories == 300)

        try DailyActivityStore.upsert(day: march1, timeZone: toronto, activeKilocalories: 320, in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<DailyActivity>()) == 1)
        #expect(try DailyActivityStore.activity(for: march1, in: context)?.activeKilocalories == 320)
    }

    @Test func daySummaryCombinesFoodGoalAndActivity() throws {
        let oats = Food(name: "Oats", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 380, .protein: 13]))
        let apple = Food(name: "Apple", labelBasis: .serving(ServingSize(name: "1 apple")), nutrients: NutrientValues([.energy: 95]))
        let meal = Meal(timestamp: date("2026-03-01T13:00:00Z"), timeZone: toronto)
        context.insert(oats)
        context.insert(apple)
        context.insert(meal)
        for (food, amount) in [(oats, EntryAmount.grams(50)), (apple, .servings(1, servingName: "1 apple"))] {
            let entry = try FoodEntry.make(food: food, amount: amount)
            context.insert(entry)
            entry.meal = meal
        }
        try context.save()

        var summary = try DaySummary.load(day: march1, in: context)
        #expect(summary.eatenKilocalories == 285)
        #expect(summary.nutrition.incomplete == [.protein])
        #expect(summary.remaining == .noGoal)
        #expect(summary.activeKilocalories == nil)

        try CalorieGoal.set(kilocalories: 2000, from: march1, timeZone: toronto, in: context)
        try DailyActivityStore.upsert(day: march1, timeZone: toronto, activeKilocalories: 400, in: context)
        try context.save()
        summary = try DaySummary.load(day: march1, in: context)
        #expect(summary.remaining == .kilocalories(2115))
    }

    @Test func daySummaryKeepsTheInputsOfTheBreakdown() throws {
        let oats = Food(name: "Oats", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 380, .protein: 13]))
        let apple = Food(name: "Apple", labelBasis: .serving(ServingSize(name: "1 apple")), nutrients: NutrientValues([.energy: 95]))
        let breakfast = Meal(timestamp: date("2026-03-01T13:00:00Z"), timeZone: toronto, mealType: .breakfast)
        let snack = Meal(timestamp: date("2026-03-01T20:00:00Z"), timeZone: toronto, mealType: .snack)
        context.insert(oats)
        context.insert(apple)
        context.insert(breakfast)
        context.insert(snack)
        for (food, amount, meal) in [
            (oats, EntryAmount.grams(50), breakfast),
            (apple, .servings(1, servingName: "1 apple"), snack),
        ] {
            let entry = try FoodEntry.make(food: food, amount: amount)
            context.insert(entry)
            entry.meal = meal
        }
        try CalorieGoal.set(kilocalories: 2000, from: march1, timeZone: toronto, in: context)
        try DailyActivityStore.upsert(day: march1, timeZone: toronto, activeKilocalories: 400, in: context)
        try context.save()

        let summary = try DaySummary.load(day: march1, in: context)
        #expect(summary.entries.count == 2)
        #expect(Set(summary.entries.map(\.mealType)) == [.breakfast, .snack])
        #expect(DailyNutrition.total(logged: summary.entries.map(\.nutrition)) == summary.nutrition)
        #expect(summary.breakdown(of: .energy).total == summary.eatenKilocalories)
        // The apple doesn't list protein, so the total is a lower bound.
        let protein = summary.breakdown(of: .protein)
        #expect(protein.notListed.map(\.name) == ["Apple"])
        #expect(protein.isIncomplete)
        #expect(summary.goalEffectiveFrom == march1)
        let updatedAt = try #require(try DailyActivityStore.activity(for: march1, in: context)?.updatedAt)
        #expect(summary.activityUpdatedAt == updatedAt)
    }
}

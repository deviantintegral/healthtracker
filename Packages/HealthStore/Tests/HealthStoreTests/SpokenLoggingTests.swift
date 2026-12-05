import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct SpokenLoggingTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    /// 12:30 in Toronto on 10 March 2026.
    private let now = try! Date("2026-03-10T16:30:00Z", strategy: .iso8601)
    private var today: LoggedDay { LoggedDay(year: 2026, month: 3, day: 10) }

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func food(_ name: String, serving: String = "1 serving", grams: Double? = nil) -> Food {
        let food = Food(name: name, labelBasis: .serving(ServingSize(name: serving, grams: grams)), nutrients: NutrientValues([.energy: 100]))
        context.insert(food)
        return food
    }

    @Test func candidatesCarryFavouritesAndTheLastUse() throws {
        let apple = food("Apple")
        apple.isFavorite = true
        _ = food("Pear")
        let target = try Meal.spokenTarget(meal: .snack, day: nil, now: now, timeZone: toronto, in: context)
        try FoodEntry.log([SpokenLogItem(food: apple, amount: .servings(2, servingName: "1 serving"))], into: target, timeZone: toronto, now: now, in: context)

        let candidates = try Food.spokenCandidates(in: context)
        let byName = Dictionary(uniqueKeysWithValues: candidates.map { ($0.name, $0) })
        #expect(byName["Apple"]?.isFavorite == true)
        #expect(byName["Apple"]?.lastAmount == .servings(2, servingName: "1 serving"))
        #expect(byName["Apple"]?.lastLoggedAt == now)
        #expect(byName["Pear"]?.lastLoggedAt == nil)
    }

    @Test func aLogThatDoesntScaleInsertsNothing() throws {
        let apple = food("Apple")
        let rice = food("Rice")
        let target = try Meal.spokenTarget(meal: .lunch, day: nil, now: now, timeZone: toronto, in: context)
        #expect(throws: ScalingError.notConvertible) {
            // Grams against a serving with no weight.
            try FoodEntry.log([
                SpokenLogItem(food: apple, amount: .servings(1, servingName: "1 serving")),
                SpokenLogItem(food: rice, amount: .grams(150)),
            ], into: target, timeZone: toronto, now: now, in: context)
        }
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
    }

    @Test func movingAnEntryBumpsItsVersionAndDeletesTheEmptiedMeal() throws {
        let apple = food("Apple")
        let pear = food("Pear")
        let breakfast = try Meal.spokenTarget(meal: .breakfast, day: nil, now: now, timeZone: toronto, in: context)
        let logged = try FoodEntry.log([
            SpokenLogItem(food: apple, amount: .servings(1, servingName: "1 serving")),
            SpokenLogItem(food: pear, amount: .servings(1, servingName: "1 serving")),
        ], into: breakfast, timeZone: toronto, now: now, in: context)
        try context.save()

        let lunch = try Meal.spokenTarget(meal: .lunch, day: today, now: now, timeZone: toronto, in: context)
        logged.entries[0].move(to: lunch, timeZone: toronto, in: context)
        #expect(logged.entries[0].healthSyncVersion == 2)
        #expect(try Meal.on(today, in: context).map(\.mealType).sorted { $0.rawValue < $1.rawValue } == [.breakfast, .lunch])

        // The second move empties breakfast, which goes; lunch is joined.
        let joinLunch = try Meal.spokenTarget(meal: .lunch, day: today, now: now, timeZone: toronto, in: context)
        logged.entries[1].move(to: joinLunch, timeZone: toronto, in: context)
        try context.save()
        let meals = try Meal.on(today, in: context)
        #expect(meals.map(\.mealType) == [.lunch])
        #expect(meals.first?.entries?.count == 2)
    }
}

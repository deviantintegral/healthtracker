import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct WatchLoggingTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    /// 12:30 in Toronto on 10 March 2026: lunch time.
    private let now = try! Date("2026-03-10T16:30:00Z", strategy: .iso8601)
    private var today: LoggedDay { LoggedDay(year: 2026, month: 3, day: 10) }
    private let serving = "1 slice"

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func food(_ name: String, kilocalories: Double = 100, grams: Double? = nil) -> Food {
        let food = Food(name: name, labelBasis: .serving(ServingSize(name: serving, grams: grams)), nutrients: NutrientValues([.energy: kilocalories]))
        context.insert(food)
        return food
    }

    private func request(_ payload: WatchLogRequest.Payload, at date: Date? = nil) -> WatchLogRequest {
        WatchLogRequest(tappedAt: date ?? now, payload: payload)
    }

    @Test func aFoodRequestLogsIntoTheMealForTheTapTime() throws {
        let toast = food("Toast")
        // An existing lunch today: the watch's toast joins it.
        let lunch = Meal(timestamp: now.addingTimeInterval(-1800), timeZone: toronto, mealType: .lunch)
        context.insert(lunch)
        let tap = now.addingTimeInterval(-60)

        let failure = request(.food(id: "toast", amount: .servings(2, servingName: serving)), at: tap)
            .apply(food: toast.persistentModelID, timeZone: toronto, in: context)

        #expect(failure == nil)
        let entries = try context.fetch(FetchDescriptor<FoodEntry>())
        #expect(entries.count == 1)
        #expect(entries.first?.meal === lunch)
        #expect(entries.first?.amount == .servings(2, servingName: serving))
        #expect(entries.first?.createdAt == tap)
    }

    @Test func aQueuedFoodRequestLandsOnTheDayItWasTapped() throws {
        let toast = food("Toast")
        // Tapped at 08:00 yesterday, delivered now.
        let yesterdayBreakfast = try! Date("2026-03-09T12:00:00Z", strategy: .iso8601)
        #expect(request(.food(id: "toast", amount: .servings(1, servingName: serving)), at: yesterdayBreakfast)
            .apply(food: toast.persistentModelID, timeZone: toronto, in: context) == nil)
        let meal = try #require(try context.fetch(FetchDescriptor<Meal>()).first)
        #expect(meal.mealType == .breakfast)
        #expect(meal.loggedDay == today.adding(days: -1))
    }

    @Test func aDeletedFoodOrAnAmountThatNoLongerFitsLogsNothing() throws {
        let toast = food("Toast")
        let id = toast.persistentModelID
        // Grams against a serving with no weight.
        #expect(request(.food(id: "toast", amount: .grams(60))).apply(food: id, timeZone: toronto, in: context) == .amountDoesNotFit)
        #expect(request(.food(id: "toast", amount: .servings(1, servingName: "1 loaf"))).apply(food: id, timeZone: toronto, in: context) == .amountDoesNotFit)

        context.delete(toast)
        try context.save()
        #expect(request(.food(id: "toast", amount: .servings(1, servingName: serving))).apply(food: id, timeZone: toronto, in: context) == .foodNotFound)
        #expect(request(.food(id: "garbage", amount: .servings(1, servingName: serving))).apply(food: nil, timeZone: toronto, in: context) == .foodNotFound)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
    }

    @Test func aWeightRequestSavesAnAppWeightAtTheTapTime() throws {
        let tap = now.addingTimeInterval(-30)
        #expect(request(.weight(kilograms: 82.4), at: tap).apply(food: nil, in: context) == nil)
        let weight = try #require(try context.fetch(FetchDescriptor<WeightEntry>()).first)
        #expect(weight.kilograms == 82.4)
        #expect(weight.timestamp == tap)
        #expect(weight.origin == .app)
    }

    @Test func anOutOfRangeWeightIsRejected() throws {
        #expect(request(.weight(kilograms: 500)).apply(food: nil, in: context) == .weightOutOfRange)
        #expect(request(.weight(kilograms: 0)).apply(food: nil, in: context) == .weightOutOfRange)
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 0)
    }

    @Test func theSnapshotCarriesTodaysTotalsFoodsAndLastWeight() throws {
        let toast = food("Toast", kilocalories: 150)
        let apple = food("Apple", kilocalories: 95)
        apple.isFavorite = true
        let neverLogged = food("Kale")
        neverLogged.isFavorite = true
        _ = try CalorieGoal.set(kilocalories: 2000, from: today, timeZone: toronto, in: context)
        let target = try Meal.spokenTarget(meal: nil, day: nil, now: now, timeZone: toronto, in: context)
        try FoodEntry.log([
            SpokenLogItem(food: toast, amount: .servings(2, servingName: serving)),
            SpokenLogItem(food: apple, amount: .servings(1, servingName: serving)),
        ], into: target, timeZone: toronto, now: now, in: context)
        WeightEntry.log(kilograms: 80, at: now.addingTimeInterval(-86_400), in: context)
        WeightEntry.log(kilograms: 81.2, at: now.addingTimeInterval(-3600), in: context)
        try context.save()

        let snapshot = try WatchSnapshotStore.snapshot(
            now: now,
            timeZone: toronto,
            energyUnit: .kilojoules,
            weightUnit: .pounds,
            foodID: { "\($0.hashValue)" },
            amountText: { "\($0)" },
            in: context
        )

        #expect(snapshot.day == today)
        #expect(snapshot.eatenKilocalories == 395)
        #expect(snapshot.goalKilocalories == 2000)
        #expect(snapshot.remaining == .kilocalories(1605))
        #expect(snapshot.energyUnit == .kilojoules)
        #expect(snapshot.weightUnit == .pounds)
        #expect(snapshot.latestWeightKilograms == 81.2)
        // The favourite first; the never-logged favourite has no amount to
        // log, so it's left out.
        #expect(snapshot.foods.map(\.name) == ["Apple", "Toast"])
        #expect(snapshot.foods.map(\.isFavorite) == [true, false])
        #expect(snapshot.foods.last?.amount == .servings(2, servingName: serving))
    }
}

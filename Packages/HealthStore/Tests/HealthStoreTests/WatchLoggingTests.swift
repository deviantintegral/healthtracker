import Foundation
import HealthCore
import SQLite3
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

        let result = request(.food(id: "toast", amount: .servings(2, servingName: serving)), at: tap)
            .apply(food: toast.persistentModelID, timeZone: toronto, in: context)

        #expect(result.failure == nil)
        let entries = try context.fetch(FetchDescriptor<FoodEntry>())
        #expect(entries.count == 1)
        #expect(entries.first?.meal === lunch)
        #expect(entries.first?.amount == .servings(2, servingName: serving))
        #expect(entries.first?.createdAt == tap)
        #expect(result.loggedEntryIDs == entries.map(\.syncID))
    }

    @Test func aQueuedFoodRequestLandsOnTheDayItWasTapped() throws {
        let toast = food("Toast")
        // Tapped at 08:00 yesterday, delivered now.
        let yesterdayBreakfast = try! Date("2026-03-09T12:00:00Z", strategy: .iso8601)
        #expect(request(.food(id: "toast", amount: .servings(1, servingName: serving)), at: yesterdayBreakfast)
            .apply(food: toast.persistentModelID, timeZone: toronto, in: context).failure == nil)
        let meal = try #require(try context.fetch(FetchDescriptor<Meal>()).first)
        #expect(meal.mealType == .breakfast)
        #expect(meal.loggedDay == today.adding(days: -1))
    }

    @Test func aDeletedFoodOrAnAmountThatNoLongerFitsLogsNothing() throws {
        let toast = food("Toast")
        let id = toast.persistentModelID
        // Grams against a serving with no weight.
        #expect(request(.food(id: "toast", amount: .grams(60))).apply(food: id, timeZone: toronto, in: context).failure == .amountDoesNotFit)
        #expect(request(.food(id: "toast", amount: .servings(1, servingName: "1 loaf"))).apply(food: id, timeZone: toronto, in: context).failure == .amountDoesNotFit)

        context.delete(toast)
        try context.save()
        #expect(request(.food(id: "toast", amount: .servings(1, servingName: serving))).apply(food: id, timeZone: toronto, in: context).failure == .foodNotFound)
        #expect(request(.food(id: "garbage", amount: .servings(1, servingName: serving))).apply(food: nil, timeZone: toronto, in: context).failure == .foodNotFound)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
    }

    @Test func aWeightRequestSavesAnAppWeightAtTheTapTime() throws {
        let tap = now.addingTimeInterval(-30)
        #expect(request(.weight(kilograms: 82.4), at: tap).apply(food: nil, in: context).failure == nil)
        let weight = try #require(try context.fetch(FetchDescriptor<WeightEntry>()).first)
        #expect(weight.kilograms == 82.4)
        #expect(weight.timestamp == tap)
        #expect(weight.origin == .app)
    }

    @Test func anOutOfRangeWeightIsRejected() throws {
        #expect(request(.weight(kilograms: 500)).apply(food: nil, in: context).failure == .weightOutOfRange)
        #expect(request(.weight(kilograms: 0)).apply(food: nil, in: context).failure == .weightOutOfRange)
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
            identifier: { "\($0.hashValue)" },
            amountText: { "\($0)" },
            in: context
        )

        #expect(snapshot.day == today)
        #expect(snapshot.eatenKilocalories == 395)
        #expect(snapshot.goalKilocalories == 2000)
        #expect(snapshot.remaining == .kilocalories(1605))
        #expect(snapshot.energyUnit == .kilojoules)
        #expect(snapshot.weightUnit == .pounds)
        #expect(snapshot.latestWeight?.kilograms == 81.2)
        #expect(snapshot.latestWeight?.timestamp == now.addingTimeInterval(-3600))
        #expect(snapshot.latestWeight?.isEditable == true)
        // The favourite first; the never-logged favourite has no amount to
        // log, so it's left out.
        #expect(snapshot.foods.map(\.name) == ["Apple", "Toast"])
        #expect(snapshot.foods.map(\.isFavorite) == [true, false])
        #expect(snapshot.foods.last?.amount == .servings(2, servingName: serving))
        #expect(snapshot.meals.map(\.mealType) == [.lunch])
        #expect(snapshot.meals.first?.entries.map(\.name) == ["Toast", "Apple"])
        #expect(snapshot.meals.first?.kilocalories == 395)
    }

    @Test func theSnapshotsLatestWeightIsAnyOriginButOnlyAnAppWeightIsEditable() throws {
        let appWeight = WeightEntry.log(kilograms: 80, at: now.addingTimeInterval(-7200), in: context)
        try context.save()
        func latest() throws -> WatchSnapshot.LatestWeight? {
            try WatchSnapshotStore.snapshot(
                now: now, timeZone: toronto, energyUnit: .kilocalories, weightUnit: .kilograms,
                identifier: { "\($0.hashValue)" }, amountText: { "\($0)" }, in: context
            ).latestWeight
        }
        #expect(try latest() == WatchSnapshot.LatestWeight(
            id: "\(appWeight.persistentModelID.hashValue)", kilograms: 80, timestamp: appWeight.timestamp, isEditable: true
        ))

        // A newer weight from a scale, through Apple Health.
        try WeightEntry.upsertFromHealth(sampleUUID: UUID(), date: now.addingTimeInterval(-600), kilograms: 79.6, sourceName: "Scale", in: context)
        try context.save()
        #expect(try latest()?.kilograms == 79.6)
        #expect(try latest()?.isEditable == false)
    }

    @Test func anUpdateChangesOnlyTheWeightsValueAndBumpsItsSyncVersion() throws {
        let logged = now.addingTimeInterval(-3600)
        let weight = WeightEntry.log(kilograms: 82.4, at: logged, in: context)
        weight.note = "After a run"
        try context.save()
        let version = weight.healthSyncVersion
        let update = request(.updateWeight(id: "w", kilograms: 81.9))

        #expect(update.apply(food: nil, weight: weight.persistentModelID, in: context).failure == nil)
        #expect(weight.kilograms == 81.9)
        #expect(weight.timestamp == logged)
        #expect(weight.note == "After a run")
        #expect(weight.healthSyncVersion == version + 1)
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 1)

        // The same request again changes nothing more (the iPhone's ledger
        // also skips a request it already applied).
        #expect(update.apply(food: nil, weight: weight.persistentModelID, in: context).failure == nil)
        #expect(weight.healthSyncVersion == version + 1)

        // The watch's edit wins over a change made on the iPhone meanwhile.
        try weight.update(kilograms: 83)
        #expect(request(.updateWeight(id: "w", kilograms: 81.5)).apply(food: nil, weight: weight.persistentModelID, in: context).failure == nil)
        #expect(weight.kilograms == 81.5)
    }

    @Test func anUpdateForADeletedOrHealthWeightChangesNothing() throws {
        let deleted = WeightEntry.log(kilograms: 82.4, at: now, in: context)
        try context.save()
        let deletedID = deleted.persistentModelID
        try HealthRecords.delete(deleted, in: context)
        try context.save()
        #expect(request(.updateWeight(id: "w", kilograms: 81)).apply(food: nil, weight: deletedID, in: context).failure == .weightNotFound)
        // An identifier the iPhone couldn't decode.
        #expect(request(.updateWeight(id: "garbage", kilograms: 81)).apply(food: nil, weight: nil, in: context).failure == .weightNotFound)

        let fromHealth = try WeightEntry.upsertFromHealth(sampleUUID: UUID(), date: now, kilograms: 79.6, sourceName: "Scale", in: context)
        try context.save()
        #expect(request(.updateWeight(id: "w", kilograms: 81)).apply(food: nil, weight: fromHealth.persistentModelID, in: context).failure == .weightNotEditable)
        #expect(fromHealth.kilograms == 79.6)

        // A weight the watch saw as the app's that is now Health's (a
        // restore or sync replaced it).
        let became = WeightEntry.log(kilograms: 82, at: now, in: context)
        try context.save()
        became.origin = .health
        became.healthSampleUUID = UUID()
        let version = became.healthSyncVersion
        #expect(request(.updateWeight(id: "w", kilograms: 81)).apply(food: nil, weight: became.persistentModelID, in: context).failure == .weightNotEditable)
        #expect(became.kilograms == 82)
        #expect(became.healthSyncVersion == version)

        // Out of range is refused before the weight is looked up.
        #expect(request(.updateWeight(id: "w", kilograms: 500)).apply(food: nil, weight: nil, in: context).failure == .weightOutOfRange)
    }

    @Test func theSnapshotListsTodaysMealsApartInTimeOrder() throws {
        let toast = food("Toast", kilocalories: 150)
        let apple = food("Apple", kilocalories: 95)
        let breakfastTime = now.addingTimeInterval(-4 * 3600)
        // Two lunches at the same time, an empty meal, and one from
        // yesterday.
        let lunch1 = Meal(timestamp: now, timeZone: toronto, mealType: .lunch)
        let lunch2 = Meal(timestamp: now, timeZone: toronto, mealType: .lunch)
        let breakfast = Meal(timestamp: breakfastTime, timeZone: toronto, mealType: .breakfast)
        let empty = Meal(timestamp: now, timeZone: toronto, mealType: .snack)
        let yesterday = Meal(timestamp: now.addingTimeInterval(-86_400), timeZone: toronto, mealType: .dinner)
        for meal in [lunch1, lunch2, breakfast, empty, yesterday] { context.insert(meal) }
        for (food, servings, meal) in [(toast, 2.0, lunch1), (apple, 1, lunch2), (apple, 1, breakfast), (toast, 1, yesterday)] {
            let entry = try FoodEntry.make(food: food, amount: .servings(servings, servingName: serving))
            context.insert(entry)
            entry.meal = meal
        }
        try context.save()

        let snapshot = try WatchSnapshotStore.snapshot(
            now: now, timeZone: toronto, energyUnit: .kilocalories, weightUnit: .kilograms,
            identifier: { "\($0.hashValue)" }, amountText: { "\($0)" }, in: context
        )

        #expect(snapshot.meals.map(\.mealType) == [.breakfast, .lunch, .lunch])
        #expect(snapshot.meals.map(\.kilocalories).sorted() == [95, 95, 300])
        #expect(Set(snapshot.meals.map(\.id)).count == 3)
        #expect(snapshot.meals[0].time == breakfastTime)
    }

    @Test func searchFindsTheUsersFoodsAndRecipesRecentFirst() throws {
        let toast = food("Sourdough toast", kilocalories: 150)
        let rye = food("Rye toast", kilocalories: 120)
        rye.isFavorite = true
        let unlogged = food("Toast crackers")
        let soup = food("Tomato soup")
        let recipe = try RecipeStore.save(
            nil, name: "Toasted granola", servings: 4, cookedWeightGrams: nil, photo: nil, rating: nil,
            ingredients: [RecipeIngredientDraft(food: soup, amount: .servings(1, servingName: serving))], in: context
        )
        let target = try Meal.spokenTarget(meal: nil, day: nil, now: now, timeZone: toronto, in: context)
        try FoodEntry.log([SpokenLogItem(food: rye, amount: .servings(1, servingName: serving))], into: target, timeZone: toronto, now: now.addingTimeInterval(-7200), in: context)
        try FoodEntry.log([SpokenLogItem(food: recipe, amount: .servings(1, servingName: RecipeCalculator.servingName))], into: target, timeZone: toronto, now: now.addingTimeInterval(-3600), in: context)
        try FoodEntry.log([SpokenLogItem(food: toast, amount: .servings(2, servingName: serving))], into: target, timeZone: toronto, now: now, in: context)
        try context.save()

        let results = try WatchSnapshotStore.search("toast", identifier: { "\($0.hashValue)" }, amountText: { "\($0)" }, in: context)

        // Most recently logged first; the never-logged food has no amount
        // to suggest and the soup doesn't match.
        #expect(results.map(\.name) == ["Sourdough toast", "Toasted granola", "Rye toast"])
        #expect(results.map(\.isFavorite) == [false, false, true])
        #expect(results.first?.amount == .servings(2, servingName: serving))
        #expect(!results.contains { $0.name == unlogged.name })
    }

    // MARK: Undo

    /// Logs `food` from the watch (as the iPhone does: apply, then save) and
    /// returns the entries' sync IDs.
    private func logFromWatch(_ food: Food) throws -> [UUID] {
        let result = request(.food(id: "f", amount: .servings(1, servingName: serving)))
            .apply(food: food.persistentModelID, timeZone: toronto, in: context)
        try context.save()
        return result.loggedEntryIDs
    }

    private func undo(_ ids: [UUID]) throws -> WatchApplyResult {
        let result = request(.undoFood(requestID: UUID())).apply(food: nil, entries: ids, timeZone: toronto, in: context)
        try context.save()
        return result
    }

    private func foodTombstones() throws -> [PendingHealthDeletion] {
        try context.fetch(FetchDescriptor<PendingHealthDeletion>()).filter { $0.kind == .food }
    }

    @Test func anUndoDeletesTheEntryItsTombstoneAndTheMealItEmptied() throws {
        let ids = try logFromWatch(food("Toast"))
        let entry = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
        let identifier = entry.healthSyncIdentifier
        #expect(ids == [entry.syncID])

        let result = try undo(ids)

        #expect(result == WatchApplyResult())
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
        #expect(try foodTombstones().map(\.syncIdentifier) == [identifier])
    }

    @Test func anUndoKeepsAMealThatHasOtherFoods() throws {
        let toast = food("Toast")
        let apple = food("Apple")
        let appleIDs = try logFromWatch(apple)
        let toastIDs = try logFromWatch(toast)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 1)

        _ = try undo(toastIDs)

        let remaining = try context.fetch(FetchDescriptor<FoodEntry>())
        #expect(remaining.map(\.syncID) == appleIDs)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 1)
        #expect(try foodTombstones().count == 1)
        #expect(try foodTombstones().first?.syncIdentifier != remaining.first?.healthSyncIdentifier)
    }

    @Test func anUndoOfEveryEntryInAMealRecordsOneTombstoneEach() throws {
        let ids = try logFromWatch(food("Toast")) + logFromWatch(food("Apple"))
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 1)
        let identifiers = Set(try context.fetch(FetchDescriptor<FoodEntry>()).map(\.healthSyncIdentifier))

        _ = try undo(ids)

        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
        let tombstones = try foodTombstones().map(\.syncIdentifier)
        #expect(tombstones.count == 2)
        #expect(Set(tombstones) == identifiers)
    }

    @Test func anUndoStillDeletesAnEntryMovedToAnotherMeal() throws {
        let ids = try logFromWatch(food("Toast"))
        let entry = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
        let dinner = Meal(timestamp: now.addingTimeInterval(6 * 3600), timeZone: toronto, mealType: .dinner)
        context.insert(dinner)
        dinner.moveIn([entry], in: context)
        try context.save()

        _ = try undo(ids)

        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
        #expect(try foodTombstones().count == 1)
    }

    @Test func anUndoOfEntriesAlreadyDeletedChangesNothing() throws {
        let ids = try logFromWatch(food("Toast"))
        _ = try undo(ids)
        let tombstones = try foodTombstones().count

        let again = try undo(ids)

        #expect(again.failure == nil)
        #expect(try foodTombstones().count == tombstones)
    }

    // MARK: Quick calories

    /// Three servings of 285 kcal, as the watch's number pad sends them.
    private let quick = QuickCalories(energyKilocalories: 285, servings: 3)

    @Test func aQuickCaloriesRequestLogsAQuickEntryIntoTheMealForTheTapTime() throws {
        // An existing lunch today: the watch's quick calories join it.
        let lunch = Meal(timestamp: now.addingTimeInterval(-1800), timeZone: toronto, mealType: .lunch)
        context.insert(lunch)
        let tap = now.addingTimeInterval(-60)

        let result = request(.quickCalories(quick), at: tap).apply(food: nil, timeZone: toronto, in: context)
        try context.save()

        #expect(result.failure == nil)
        let entry = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 1)
        #expect(entry.meal === lunch)
        #expect(entry.isQuickCalories)
        #expect(entry.food == nil)
        #expect(entry.name == QuickCalories.defaultName)
        #expect(entry.createdAt == tap)
        // Reads back as the iPhone's form would have logged it, so the
        // iPhone can edit it.
        #expect(entry.quickCalories == quick)
        #expect(entry.nutrients[.energy] == 855)
        #expect(result.loggedEntryIDs == [entry.syncID])
        #expect(try DaySummary.load(day: today, in: context).eatenKilocalories == 855)
        // No food is made for it.
        #expect(try context.fetchCount(FetchDescriptor<Food>()) == 0)
    }

    @Test func aQueuedQuickCaloriesRequestMakesTheMealOfTheDayItWasTapped() throws {
        // Tapped at 08:00 yesterday, delivered now, with no meal yet.
        let yesterdayBreakfast = try! Date("2026-03-09T12:00:00Z", strategy: .iso8601)
        #expect(request(.quickCalories(quick), at: yesterdayBreakfast).apply(food: nil, timeZone: toronto, in: context).failure == nil)
        try context.save()
        let meal = try #require(try context.fetch(FetchDescriptor<Meal>()).first)
        #expect(meal.mealType == .breakfast)
        #expect(meal.loggedDay == today.adding(days: -1))
        #expect(meal.sortedEntries.map(\.isQuickCalories) == [true])
    }

    @Test func quickCaloriesOutsideTheLimitsLogNothing() throws {
        for value in [QuickCalories(energyKilocalories: 0), QuickCalories(energyKilocalories: 10_000), QuickCalories(energyKilocalories: 250, servings: 101)] {
            let result = request(.quickCalories(value)).apply(food: nil, timeZone: toronto, in: context)
            #expect(result == WatchApplyResult(failure: .quickCaloriesOutOfRange))
        }
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
    }

    @Test func theSnapshotListsQuickCaloriesAmongTodaysMeals() throws {
        _ = request(.quickCalories(quick)).apply(food: nil, timeZone: toronto, in: context)
        try context.save()

        let snapshot = try WatchSnapshotStore.snapshot(
            now: now, timeZone: toronto, energyUnit: .kilocalories, weightUnit: .kilograms,
            identifier: { "\($0.hashValue)" }, amountText: { "\($0)" }, in: context
        )

        #expect(snapshot.eatenKilocalories == 855)
        #expect(snapshot.meals.map(\.mealType) == [.lunch])
        #expect(snapshot.meals.first?.entries == [WatchSnapshot.Entry(name: QuickCalories.defaultName, kilocalories: 855)])
        // It has no food, so it adds nothing to the one-tap list.
        #expect(snapshot.foods.isEmpty)
    }

    @Test func anUndoDeletesAQuickCaloriesEntryItsTombstoneAndTheMealItEmptied() throws {
        let logged = request(.quickCalories(quick)).apply(food: nil, timeZone: toronto, in: context)
        try context.save()
        let entry = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
        let identifier = entry.healthSyncIdentifier

        let result = try undo(logged.loggedEntryIDs)

        #expect(result == WatchApplyResult())
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
        #expect(try foodTombstones().map(\.syncIdentifier) == [identifier])
    }

    @Test func anUndoOfQuickCaloriesKeepsTheMealsOtherFoods() throws {
        let toastIDs = try logFromWatch(food("Toast"))
        let logged = request(.quickCalories(quick)).apply(food: nil, timeZone: toronto, in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 1)

        _ = try undo(logged.loggedEntryIDs)

        #expect(try context.fetch(FetchDescriptor<FoodEntry>()).map(\.syncID) == toastIDs)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 1)
        #expect(try foodTombstones().count == 1)
    }

    // MARK: Handling requests

    /// Hands `request` to the iPhone's handler as the app does: encoded, and
    /// keeping the ledger it returns. "food" and "weight" are the
    /// identifiers of the models passed.
    private func handle(
        _ request: WatchLogRequest,
        food: Food? = nil,
        weight: WeightEntry? = nil,
        ledger: inout WatchRequestLedger,
        in other: ModelContext? = nil
    ) throws -> WatchLogReply {
        let ids = ["food": food?.persistentModelID, "weight": weight?.persistentModelID].compactMapValues { $0 }
        let handled = WatchRequestHandler.handle(
            try request.encoded(), ledger: ledger, identifier: { ids[$0] }, timeZone: toronto, in: other ?? context
        )
        ledger = handled.ledger
        return handled.reply
    }

    private var foodRequest: WatchLogRequest {
        request(.food(id: "food", amount: .servings(1, servingName: serving)))
    }

    @Test func aRepeatedRequestLogsOnce() throws {
        let toast = food("Toast")
        try context.save()
        var ledger = WatchRequestLedger()
        let log = foodRequest

        #expect(try handle(log, food: toast, ledger: &ledger) == WatchLogReply(requestID: log.id, failure: nil))
        #expect(!context.hasChanges)
        let entry = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
        #expect(ledger == WatchRequestLedger(
            ids: [log.id],
            outcomes: [WatchLogOutcome(requestID: log.id, failure: nil)],
            loggedEntries: [.init(requestID: log.id, syncIDs: [entry.syncID])]
        ))

        // A queued copy of the message that got through.
        let before = ledger
        #expect(try handle(log, food: toast, ledger: &ledger) == WatchLogReply(requestID: log.id, failure: nil))
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 1)
        #expect(ledger == before)

        // The same food tapped again is another request.
        _ = try handle(foodRequest, food: toast, ledger: &ledger)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 2)
    }

    @Test func aFailedRequestIsAppliedWhenSentAgain() throws {
        let toast = food("Toast")
        try context.save()
        var ledger = WatchRequestLedger()
        let log = foodRequest

        // The identifier can't be read.
        #expect(try handle(log, ledger: &ledger) == WatchLogReply(requestID: log.id, failure: .foodNotFound))
        #expect(ledger == WatchRequestLedger(outcomes: [WatchLogOutcome(requestID: log.id, failure: .foodNotFound)]))

        #expect(try handle(log, food: toast, ledger: &ledger).failure == nil)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 1)
        #expect(ledger.contains(log.id))
        #expect(ledger.outcomes == [WatchLogOutcome(requestID: log.id, failure: nil)])
    }

    @Test func anUndoBeforeItsLogFails() throws {
        let toast = food("Toast")
        try context.save()
        var ledger = WatchRequestLedger()
        let log = foodRequest
        let undo = request(.undoFood(requestID: log.id))

        #expect(try handle(undo, ledger: &ledger) == WatchLogReply(requestID: undo.id, failure: .undoNotFound))
        #expect(ledger == WatchRequestLedger(outcomes: [WatchLogOutcome(requestID: undo.id, failure: .undoNotFound)]))

        // The log still goes in when it arrives, and the undo then works if
        // it's sent again.
        #expect(try handle(log, food: toast, ledger: &ledger).failure == nil)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 1)
        #expect(try handle(undo, ledger: &ledger).failure == nil)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
    }

    @Test func anUndoOfAFailedLogSucceedsAndChangesNothing() throws {
        let toastIDs = try logFromWatch(food("Toast"))
        var ledger = WatchRequestLedger()
        let log = foodRequest
        #expect(try handle(log, ledger: &ledger).failure == .foodNotFound)
        let undo = request(.undoFood(requestID: log.id))

        #expect(try handle(undo, ledger: &ledger) == WatchLogReply(requestID: undo.id, failure: nil))
        #expect(ledger.ids == [undo.id])
        #expect(ledger.loggedEntries.isEmpty)
        #expect(try context.fetch(FetchDescriptor<FoodEntry>()).map(\.syncID) == toastIDs)
        #expect(try foodTombstones().isEmpty)
    }

    @Test func anUndoTwiceDeletesOnce() throws {
        let toast = food("Toast")
        try context.save()
        var ledger = WatchRequestLedger()
        let kept = foodRequest
        let log = foodRequest
        _ = try handle(kept, food: toast, ledger: &ledger)
        _ = try handle(log, food: toast, ledger: &ledger)
        let undo = request(.undoFood(requestID: log.id))

        // The same request twice, then a second undo of the same log.
        for undo in [undo, undo, request(.undoFood(requestID: log.id))] {
            #expect(try handle(undo, ledger: &ledger) == WatchLogReply(requestID: undo.id, failure: nil))
            #expect(!context.hasChanges)
            let remaining = try context.fetch(FetchDescriptor<FoodEntry>()).map(\.syncID)
            #expect(ledger.undoLookup(for: kept.id) == .entries(remaining))
            #expect(try foodTombstones().count == 1)
        }

        // A late copy of the undone log doesn't bring it back.
        #expect(try handle(log, food: toast, ledger: &ledger).failure == nil)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 1)
    }

    @Test func quickCaloriesAreLoggedOnceAndUndone() throws {
        var ledger = WatchRequestLedger()
        let log = request(.quickCalories(quick))

        for _ in 1...2 {
            #expect(try handle(log, ledger: &ledger) == WatchLogReply(requestID: log.id, failure: nil))
        }
        let entries = try context.fetch(FetchDescriptor<FoodEntry>())
        #expect(entries.map(\.quickCalories) == [quick])
        #expect(ledger.undoLookup(for: log.id) == .entries(entries.map(\.syncID)))

        #expect(try handle(request(.undoFood(requestID: log.id)), ledger: &ledger).failure == nil)
        #expect(!context.hasChanges)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
        #expect(try foodTombstones().count == 1)
    }

    @Test func weightsAreHandledOnceAndHaveNoEntriesToUndo() throws {
        var ledger = WatchRequestLedger()
        let log = request(.weight(kilograms: 82.4))
        for _ in 1...2 {
            #expect(try handle(log, ledger: &ledger) == WatchLogReply(requestID: log.id, failure: nil))
        }
        let weight = try #require(try context.fetch(FetchDescriptor<WeightEntry>()).first)
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 1)

        // An edit finds the weight by its identifier.
        #expect(try handle(request(.updateWeight(id: "weight", kilograms: 81.9)), weight: weight, ledger: &ledger).failure == nil)
        #expect(weight.kilograms == 81.9)
        #expect(!context.hasChanges)
        #expect(try handle(request(.updateWeight(id: "weight", kilograms: 80)), ledger: &ledger).failure == .weightNotFound)
        #expect(ledger.loggedEntries.isEmpty)

        // An undo naming a weight's request deletes nothing.
        #expect(try handle(request(.undoFood(requestID: log.id)), ledger: &ledger).failure == nil)
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 1)
    }

    @Test func aRequestThatCantBeReadChangesNothing() throws {
        let ledger = WatchRequestLedger(ids: [UUID()])
        var newer = request(.quickCalories(quick))
        newer.formatVersion = WatchLogRequest.currentFormatVersion + 1
        for (data, failure) in [(Data("garbage".utf8), WatchLogFailure.notSaved), (Data(), .notSaved), (try newer.encoded(), .unsupportedVersion)] {
            let handled = WatchRequestHandler.handle(data, ledger: ledger, identifier: { _ in nil }, timeZone: toronto, in: context)
            #expect(handled.reply == WatchLogReply(requestID: nil, failure: failure))
            #expect(handled.ledger == ledger)
        }
        #expect(!context.hasChanges)
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
    }

    @Test func aFailedSaveIsRolledBackAndNotRecordedAsApplied() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "WatchLoggingTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        var ledger = WatchRequestLedger()
        let saved = request(.quickCalories(quick))
        #expect(try handle(saved, ledger: &ledger, in: ModelContext(HealthStoreContainer.make(.local(url: url)))).failure == nil)
        let before = ledger

        // The same store, opened read-only: every save throws.
        let readOnly = ModelContext(try ModelContainer(
            for: HealthStoreContainer.schema,
            configurations: [
                ModelConfiguration(schema: HealthStoreContainer.mainSchema, url: url, allowsSave: false, cloudKitDatabase: .none),
                ModelConfiguration(
                    HealthStoreContainer.syncStateConfigurationName,
                    schema: HealthStoreContainer.syncStateSchema,
                    url: HealthStoreContainer.syncStateURL(besides: url),
                    allowsSave: false,
                    cloudKitDatabase: .none
                ),
            ]
        ))
        let lost = request(.quickCalories(quick))
        let lostUndo = request(.undoFood(requestID: saved.id))
        for failing in [lost, lostUndo] {
            #expect(try handle(failing, ledger: &ledger, in: readOnly) == WatchLogReply(requestID: failing.id, failure: .notSaved))
            #expect(!readOnly.hasChanges)
            #expect(try readOnly.fetch(FetchDescriptor<FoodEntry>()).map(\.quickCalories) == [quick])
            #expect(try readOnly.fetchCount(FetchDescriptor<Meal>()) == 1)
            #expect(try readOnly.fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 0)
            // Only the outcome is kept, for the watch's snapshot.
            #expect(ledger.outcomes.last == WatchLogOutcome(requestID: failing.id, failure: .notSaved))
            #expect(ledger.ids == before.ids)
            #expect(ledger.loggedEntries == before.loggedEntries)
        }

        // Both go through when they're sent again and the store can save.
        let writable = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try handle(lost, ledger: &ledger, in: writable).failure == nil)
        #expect(try writable.fetchCount(FetchDescriptor<FoodEntry>()) == 2)
        #expect(try handle(lostUndo, ledger: &ledger, in: writable).failure == nil)
        let remaining = try writable.fetch(FetchDescriptor<FoodEntry>()).map(\.syncID)
        #expect(ledger.undoLookup(for: lost.id) == .entries(remaining))
    }

    // MARK: Other unsaved changes

    /// Runs `body` with a context on a store file, and a function that runs
    /// SQL on that file, for `refuseInserts(into:)`.
    private func withStoreFile(_ body: (_ context: ModelContext, _ execute: (String) throws -> Void) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "WatchLoggingTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        // Only the handler saves.
        context.autosaveEnabled = false
        try body(context) { sql in
            var database: OpaquePointer?
            defer { sqlite3_close(database) }
            try #require(sqlite3_open_v2(url.path(percentEncoded: false), &database, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK)
            try #require(sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK, "\(String(cString: sqlite3_errmsg(database)))")
        }
    }

    /// SQL that makes only the saves adding a row to `table` fail, unlike a
    /// read-only store: the trigger reads a table that doesn't exist, which
    /// Core Data reports as an I/O error.
    private func refuseInserts(into table: String) -> String {
        "CREATE TRIGGER refuse BEFORE INSERT ON \(table) BEGIN SELECT * FROM missing; END"
    }

    @Test func aRequestThatCantBeSavedKeepsOtherUnsavedChanges() throws {
        try withStoreFile { context, execute in
            let toast = Food(name: "Toast", labelBasis: .serving(ServingSize(name: serving, grams: nil)), nutrients: NutrientValues([.energy: 100]))
            context.insert(toast)
            try context.save()
            try execute(refuseInserts(into: "ZFOODENTRY"))
            // Unsaved when the watch's request arrives.
            toast.name = "Rye toast"
            WeightEntry.log(kilograms: 82.4, at: now, in: context)
            var ledger = WatchRequestLedger()
            let log = foodRequest

            #expect(try handle(log, food: toast, ledger: &ledger, in: context) == WatchLogReply(requestID: log.id, failure: .notSaved))
            #expect(ledger == WatchRequestLedger(outcomes: [WatchLogOutcome(requestID: log.id, failure: .notSaved)]))

            // The other changes are kept, here and in the store; the
            // request left nothing.
            #expect(toast.name == "Rye toast")
            #expect(!context.hasChanges)
            for context in [context, ModelContext(context.container)] {
                #expect(try context.fetch(FetchDescriptor<Food>()).map(\.name) == ["Rye toast"])
                #expect(try context.fetch(FetchDescriptor<WeightEntry>()).map(\.kilograms) == [82.4])
                #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
                #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)
            }

            // Sent again once the store can save, it's logged.
            try execute("DROP TRIGGER refuse")
            #expect(try handle(log, food: toast, ledger: &ledger, in: context).failure == nil)
            #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 1)
        }
    }

    @Test func otherChangesThatCantBeSavedStayPendingAndFailTheRequest() throws {
        try withStoreFile { context, execute in
            try execute(refuseInserts(into: "ZWEIGHTENTRY"))
            WeightEntry.log(kilograms: 82.4, at: now, in: context)
            var ledger = WatchRequestLedger()
            let log = request(.quickCalories(quick))

            #expect(try handle(log, ledger: &ledger, in: context) == WatchLogReply(requestID: log.id, failure: .notSaved))
            #expect(ledger == WatchRequestLedger(outcomes: [WatchLogOutcome(requestID: log.id, failure: .notSaved)]))
            #expect(context.hasChanges)
            #expect(try context.fetch(FetchDescriptor<WeightEntry>()).map(\.kilograms) == [82.4])
            #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == 0)
            #expect(try context.fetchCount(FetchDescriptor<Meal>()) == 0)

            // Both are saved when the request is sent again and the store
            // can save.
            try execute("DROP TRIGGER refuse")
            #expect(try handle(log, ledger: &ledger, in: context).failure == nil)
            #expect(!context.hasChanges)
            let store = ModelContext(context.container)
            #expect(try store.fetch(FetchDescriptor<WeightEntry>()).map(\.kilograms) == [82.4])
            #expect(try store.fetch(FetchDescriptor<FoodEntry>()).map(\.quickCalories) == [quick])
        }
    }

    @Test func aRequestIsSavedWithOtherChangesAndSeenByTheContextAtOnce() throws {
        let toast = food("Toast")
        let lunch = Meal(timestamp: now, timeZone: toronto, mealType: .lunch)
        context.insert(lunch)
        try context.save()
        toast.name = "Rye toast"
        var ledger = WatchRequestLedger()

        #expect(try handle(foodRequest, food: toast, ledger: &ledger).failure == nil)

        // No fetch: the models a screen already holds have the entry.
        #expect(lunch.sortedEntries.map(\.name) == ["Rye toast"])
        #expect(!context.hasChanges)
        let store = ModelContext(context.container)
        #expect(try store.fetch(FetchDescriptor<Food>()).map(\.name) == ["Rye toast"])
        #expect(try store.fetchCount(FetchDescriptor<FoodEntry>()) == 1)
    }
}

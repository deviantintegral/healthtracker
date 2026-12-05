import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct QuickLoggingTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    /// 10:00 in Toronto on 10 March 2026.
    private let now = try! Date("2026-03-10T14:00:00Z", strategy: .iso8601)
    private var today: LoggedDay { LoggedDay(year: 2026, month: 3, day: 10) }
    private var yesterday: LoggedDay { LoggedDay(year: 2026, month: 3, day: 9) }

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func food(_ name: String, serving: String = "1 serving", grams: Double? = nil, kcal: Double) -> Food {
        let food = Food(name: name, labelBasis: .serving(ServingSize(name: serving, grams: grams)), nutrients: NutrientValues([.energy: kcal]))
        context.insert(food)
        return food
    }

    /// A meal at a Toronto local time on `day`, with one entry per food.
    @discardableResult
    private func meal(_ type: MealType, on day: LoggedDay, hour: Int, _ items: [(Food, EntryAmount)]) throws -> Meal {
        let meal = Meal(timestamp: day.start(in: toronto).addingTimeInterval(Double(hour) * 3600), timeZone: toronto, mealType: type)
        context.insert(meal)
        for (offset, (food, amount)) in items.enumerated() {
            let entry = try FoodEntry.make(food: food, amount: amount)
            context.insert(entry)
            entry.meal = meal
            entry.createdAt = meal.timestamp.addingTimeInterval(Double(offset))
        }
        return meal
    }

    private func meals(on day: LoggedDay) throws -> [Meal] {
        try Meal.on(day, in: context)
    }

    /// Runs `body` through `ModelContext.edit`, as the app does, in one undo
    /// group. Tests have no run loop to close event groups, so the group is
    /// opened and closed by hand.
    private func undoably(_ body: () throws -> Void) throws -> UndoManager {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        try context.edit(undoManager: undoManager, body)
        return undoManager
    }

    /// Counts in the store, read through a new context.
    private func stored<M: PersistentModel>(_ type: M.Type) throws -> Int {
        try ModelContext(context.container).fetchCount(FetchDescriptor<M>())
    }

    @Test func recentsAndFavourites() throws {
        let oats = food("Rolled oats", serving: "½ cup (40 g)", grams: 40, kcal: 150)
        let yogurt = food("Greek yogurt", kcal: 146)
        let bread = food("Whole wheat bread", serving: "1 slice", kcal: 90)
        let gone = food("Old cereal", kcal: 120)
        try meal(.breakfast, on: yesterday, hour: 8, [(oats, .servings(1, servingName: "½ cup (40 g)")), (gone, .servings(1, servingName: "1 serving"))])
        try meal(.lunch, on: yesterday, hour: 12, [(bread, .servings(2, servingName: "1 slice"))])
        try meal(.snack, on: yesterday, hour: 15, [(oats, .grams(60))])
        context.delete(gone)
        yogurt.isFavorite = true
        try context.save()

        let recents = try Food.recents(in: context)
        #expect(recents.map(\.food.name) == ["Rolled oats", "Whole wheat bread"])
        #expect(recents.map(\.lastAmount) == [.grams(60), .servings(2, servingName: "1 slice")])
        #expect(try Food.recents(in: context, limit: 1).map(\.food.name) == ["Rolled oats"])
        #expect(try context.fetch(Food.favorites).map(\.name) == ["Greek yogurt"])

        #expect(oats.lastLoggedAmount == .grams(60))
        #expect(oats.suggestedAmount == .grams(60))
        #expect(yogurt.lastLoggedAmount == nil)
        // The serving was renamed, so the last amount no longer prefills.
        bread.labelBasis = .serving(ServingSize(name: "1 thin slice"))
        #expect(bread.lastLoggedAmount == .servings(2, servingName: "1 slice"))
        #expect(bread.suggestedAmount == nil)
    }

    @Test func relogUsesTheCurrentLabelOrFallsBackToTheSnapshot() throws {
        let bread = food("Whole wheat bread", serving: "1 slice", grams: 35, kcal: 90)
        let oldMeal = try meal(.lunch, on: yesterday, hour: 12, [(bread, .servings(2, servingName: "1 slice"))])
        let source = try #require(oldMeal.entries?.first)

        // The label was corrected: the re-logged entry picks it up.
        bread.nutrients = NutrientValues([.energy: 100])
        let fresh = FoodEntry.relog(source, createdAt: now)
        #expect(fresh.nutrients[.energy] == 200)
        #expect(fresh.food === bread)
        #expect(fresh.syncID != source.syncID)
        #expect(fresh.healthSyncVersion == 1)
        #expect(fresh.createdAt == now)
        #expect(fresh.meal == nil)

        // The serving no longer exists: the old snapshot is used, still
        // linked to the food.
        bread.labelBasis = .per100Grams
        let fallback = FoodEntry.relog(source)
        #expect(fallback.nutrients[.energy] == 180)
        #expect(fallback.amount == .servings(2, servingName: "1 slice"))
        #expect(fallback.food === bread)

        // The food was deleted: the old snapshot, unlinked.
        context.delete(bread)
        try context.save()
        let orphan = FoodEntry.relog(source)
        #expect(orphan.food == nil)
        #expect(orphan.name == "Whole wheat bread")
        #expect(orphan.nutrients[.energy] == 180)
    }

    @Test func logMealAgainCreatesTodaysMealThenReusesIt() throws {
        let oats = food("Rolled oats", kcal: 150)
        let banana = food("Banana", kcal: 105)
        let breakfast = try meal(.breakfast, on: yesterday, hour: 8, [(oats, .servings(1, servingName: "1 serving")), (banana, .servings(1, servingName: "1 serving"))])
        try context.save()

        let created = try #require(try breakfast.logAgain(now: now, timeZone: toronto, in: context))
        #expect(created.mealType == .breakfast)
        #expect(created.timestamp == now)
        #expect(created.loggedDay == today)
        #expect(created.sortedEntries.map(\.name) == ["Rolled oats", "Banana"])
        #expect(created.nutrients == breakfast.nutrients)

        // A second time goes into the same breakfast.
        let reused = try breakfast.logAgain(now: now.addingTimeInterval(60), timeZone: toronto, in: context)
        #expect(reused === created)
        #expect(try meals(on: today).count == 1)
        #expect(created.entries?.count == 4)

        // Today's meals can't be logged again as a whole.
        #expect(!created.canLogAgain(now: now, timeZone: toronto))
        #expect(try created.logAgain(now: now, timeZone: toronto, in: context) == nil)
        #expect(breakfast.entries?.count == 2)
    }

    @Test func todaysMealOfATypeIsTheLatestOrNone() throws {
        try meal(.lunch, on: yesterday, hour: 15, [])
        try meal(.lunch, on: today, hour: 11, [])
        let lateLunch = try meal(.lunch, on: today, hour: 13, [])
        try meal(.dinner, on: today, hour: 14, [])
        try context.save()

        #expect(try Meal.todaysMeal(ofType: .lunch, now: now, timeZone: toronto, in: context) === lateLunch)
        #expect(try Meal.todaysMeal(ofType: .breakfast, now: now, timeZone: toronto, in: context) == nil)
    }

    @Test func logEntriesAgainUsesTodaysMealOrTheEntrysOwnOnToday() throws {
        let coffee = food("Coffee with milk", kcal: 40)
        let bread = food("Whole wheat bread", kcal: 90)
        let lunch = try meal(.lunch, on: yesterday, hour: 12, [(bread, .servings(2, servingName: "1 serving"))])
        let snack = try meal(.snack, on: yesterday, hour: 15, [(coffee, .servings(1, servingName: "1 serving"))])
        let todaysEarlyLunch = try meal(.lunch, on: today, hour: 11, [])
        let todaysLateLunch = try meal(.lunch, on: today, hour: 13, [])
        try context.save()

        let entries = (lunch.sortedEntries + snack.sortedEntries)
        let targets = try FoodEntry.logAgain(entries, now: now, timeZone: toronto, in: context)
        #expect(targets.count == 2)
        #expect(targets.first === todaysLateLunch)
        #expect(todaysEarlyLunch.entries?.isEmpty == true)
        #expect(todaysLateLunch.sortedEntries.map(\.name) == ["Whole wheat bread"])
        let newSnack = try #require(targets.last)
        #expect(newSnack.mealType == .snack && newSnack.loggedDay == today)

        // Logging one of today's entries again adds a second copy to its
        // own meal (a second coffee).
        let todaysCoffee = try #require(newSnack.entries?.first)
        let again = try FoodEntry.logAgain([todaysCoffee], now: now, timeZone: toronto, in: context)
        #expect(again.first === newSnack)
        #expect(newSnack.sortedEntries.map(\.name) == ["Coffee with milk", "Coffee with milk"])
    }

    @Test func pasteCopiesAMealOntoAnotherDayAndOntoToday() throws {
        let oats = food("Rolled oats", kcal: 150)
        let yogurt = food("Greek yogurt", kcal: 146)
        let source = try meal(.dinner, on: yesterday, hour: 19, [(oats, .servings(1, servingName: "1 serving")), (yogurt, .servings(1, servingName: "1 serving"))])
        source.note = "At home"
        try context.save()

        let earlier = LoggedDay(year: 2026, month: 3, day: 2)
        let pasted = source.paste(onto: earlier, timeZone: toronto, now: now, in: context)
        #expect(pasted.loggedDay == earlier)
        #expect(pasted.mealType == .dinner)
        #expect(pasted.note == "At home")
        #expect(pasted.timestamp == earlier.start(in: toronto).addingTimeInterval(19 * 3600))
        #expect(pasted.sortedEntries.map(\.name) == ["Rolled oats", "Greek yogurt"])
        #expect(Set(pasted.sortedEntries.map(\.syncID)).isDisjoint(with: source.sortedEntries.map(\.syncID)))

        // Onto today, a 19:00 dinner stays at 19:00 although it's 10:00.
        let ontoToday = source.paste(onto: today, timeZone: toronto, now: now, in: context)
        #expect(ontoToday.loggedDay == today)
        #expect(ontoToday.timestamp == today.start(in: toronto).addingTimeInterval(19 * 3600))
        #expect(source.entries?.count == 2)
    }

    @Test func aCopiedMealResolvesInAnotherContextUntilDeleted() throws {
        let source = try meal(.lunch, on: yesterday, hour: 12, [(food("Banana", kcal: 105), .servings(1, servingName: "1 serving"))])
        try context.save()
        let id = source.persistentModelID

        let otherWindow = ModelContext(context.container)
        let resolved = try #require(Meal.withID(id, in: otherWindow))
        resolved.paste(onto: today, timeZone: toronto, now: now, in: otherWindow)
        try otherWindow.save()
        #expect(try meals(on: today).first?.sortedEntries.map(\.name) == ["Banana"])

        context.delete(source)
        try context.save()
        #expect(Meal.withID(id, in: ModelContext(context.container)) == nil)
    }

    enum UndoableAction: CaseIterable {
        case logMealAgain, logEntriesAgain, paste
    }

    /// One undo removes everything an action added, including a meal made
    /// for it, from the store; redo brings it back.
    @Test(arguments: UndoableAction.allCases)
    func anActionUndoesInOneStep(_ action: UndoableAction) throws {
        let oats = food("Rolled oats", kcal: 150)
        let breakfast = try meal(.breakfast, on: yesterday, hour: 8, [(oats, .servings(1, servingName: "1 serving")), (oats, .servings(2, servingName: "1 serving"))])
        try context.save()
        let (meals, entries) = (try stored(Meal.self), try stored(FoodEntry.self))

        let undoManager = try undoably {
            switch action {
            case .logMealAgain: _ = try breakfast.logAgain(now: now, timeZone: toronto, in: context)
            case .logEntriesAgain: _ = try FoodEntry.logAgain(breakfast.sortedEntries, now: now, timeZone: toronto, in: context)
            case .paste: _ = breakfast.paste(onto: today, timeZone: toronto, now: now, in: context)
            }
        }
        #expect(try stored(Meal.self) == meals + 1)
        #expect(try stored(FoodEntry.self) == entries + 2)

        undoManager.undo()
        #expect(try stored(Meal.self) == meals)
        #expect(try stored(FoodEntry.self) == entries)

        undoManager.redo()
        #expect(try stored(Meal.self) == meals + 1)
        #expect(try stored(FoodEntry.self) == entries + 2)
    }

    @Test func favouritingUndoes() throws {
        let yogurt = food("Greek yogurt", kcal: 146)
        try context.save()
        let undoManager = try undoably { yogurt.isFavorite = true }
        #expect(try ModelContext(context.container).fetch(Food.favorites).map(\.name) == ["Greek yogurt"])
        undoManager.undo()
        #expect(try ModelContext(context.container).fetch(Food.favorites).isEmpty)
    }
}

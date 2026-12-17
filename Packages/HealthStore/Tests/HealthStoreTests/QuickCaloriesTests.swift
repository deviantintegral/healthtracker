import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Quick calories entries: logged, edited and re-logged only through
/// HealthStore's helpers, with no Food behind them.
@MainActor
struct QuickCaloriesTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let undoManager = UndoManager()
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
        context = ModelContext(container)
        // Tests have no run loop to close event groups, so group by hand.
        undoManager.groupsByEvent = false
    }

    private func edit(_ body: () throws -> Void) rethrows {
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        try context.edit(undoManager: undoManager, body)
    }

    /// The store's contents, read through a new context.
    private func stored<M: PersistentModel>(_ type: M.Type) throws -> [M] {
        try ModelContext(container).fetch(FetchDescriptor<M>())
    }

    private let pizza = QuickCalories(name: "Pizza", energyKilocalories: 260, servings: 2, servingName: "slice", proteinGrams: 11, carbohydrateGrams: 30, fatGrams: 10)

    private func meal(_ type: MealType = .lunch) -> Meal {
        let meal = Meal(timestamp: now, timeZone: toronto, mealType: type)
        context.insert(meal)
        return meal
    }

    @Test func loggingAddsTheTotalToTheDayAndHealthGetsTheScaledSnapshot() throws {
        let lunch = meal()
        let bar = Food(name: "Bar", labelBasis: .serving(ServingSize(name: "1 bar")), nutrients: NutrientValues([.energy: 200]))
        context.insert(bar)
        let barEntry = try FoodEntry.log(bar, amount: .servings(1, servingName: "1 bar"), into: lunch, orNewMealOf: .lunch, at: now, in: context)
        let before = try DaySummary.load(day: lunch.loggedDay, in: context).eatenKilocalories

        let entry = try FoodEntry.logQuickCalories(pizza, into: lunch, createdAt: now, in: context)
        try context.save()

        #expect(entry.isQuickCalories)
        #expect(entry.food == nil)
        #expect(entry.brand == nil)
        #expect(entry.name == "Pizza")
        #expect(entry.meal === lunch)
        #expect(entry.createdAt == now)
        #expect(entry.amount == .servings(2, servingName: "slice"))
        #expect(entry.quickCalories == pizza)
        #expect(barEntry.quickCalories == nil)
        #expect(try DaySummary.load(day: lunch.loggedDay, in: context).eatenKilocalories == before + 520)

        let snapshot = entry.syncSnapshot(writtenVersion: nil)
        #expect(snapshot.name == "Pizza")
        #expect(snapshot.mealTime == now)
        #expect(snapshot.version == 1)
        #expect(snapshot.nutrients[.energy] == 520)
        #expect(snapshot.nutrients[.protein] == 22)
        #expect(snapshot.nutrients[.totalCarbohydrate] == 60)
        #expect(snapshot.nutrients[.totalFat] == 20)

        // No name: the default name, which reads back as none.
        let unnamed = try FoodEntry.logQuickCalories(QuickCalories(energyKilocalories: 300), into: lunch, in: context)
        #expect(unnamed.name == QuickCalories.defaultName)
        #expect(unnamed.quickCalories?.name == nil)
        #expect(unnamed.nutrients[.protein] == nil)

        // An invalid value inserts nothing.
        let count = try context.fetchCount(FetchDescriptor<FoodEntry>())
        #expect(throws: QuickCaloriesError.invalid) {
            try FoodEntry.logQuickCalories(QuickCalories(energyKilocalories: 0), into: lunch, in: context)
        }
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == count)
    }

    @Test func editingRewritesTheEntryAndBumpsTheVersionOnceOnlyWhenChanged() throws {
        let lunch = meal()
        let entry = try FoodEntry.logQuickCalories(pizza, into: lunch, in: context)
        try context.save()

        var changed = pizza
        changed.name = "Pepperoni pizza"
        changed.energyKilocalories = 300
        changed.servings = 3
        changed.fatGrams = nil
        try entry.setQuickCalories(changed)
        #expect(entry.healthSyncVersion == 2)
        #expect(entry.name == "Pepperoni pizza")
        #expect(entry.amount == .servings(3, servingName: "slice"))
        #expect(entry.nutrients[.energy] == 900)
        #expect(entry.nutrients[.totalFat] == nil)
        #expect(entry.quickCalories == changed)

        // Unchanged: no bump.
        try entry.setQuickCalories(changed)
        #expect(entry.healthSyncVersion == 2)

        // Invalid: refused, nothing changes.
        var invalid = changed
        invalid.servings = 0
        #expect(throws: QuickCaloriesError.invalid) { try entry.setQuickCalories(invalid) }
        #expect(entry.quickCalories == changed)
        #expect(entry.healthSyncVersion == 2)
    }

    @Test func editingRefusesAFoodsEntryAndADeletedFoodsEntry() throws {
        let lunch = meal()
        let bar = Food(name: "Bar", labelBasis: .serving(ServingSize(name: "1 bar")), nutrients: NutrientValues([.energy: 200]))
        context.insert(bar)
        let foodEntry = try FoodEntry.log(bar, amount: .servings(1, servingName: "1 bar"), into: lunch, orNewMealOf: .lunch, at: now, in: context)
        let orphan = try FoodEntry.log(bar, amount: .servings(2, servingName: "1 bar"), into: lunch, orNewMealOf: .lunch, at: now, in: context)
        try context.save()

        #expect(throws: QuickCaloriesError.notQuickCalories) { try foodEntry.setQuickCalories(pizza) }
        context.delete(bar)
        try context.save()
        #expect(orphan.food == nil)
        #expect(orphan.quickCalories == nil)
        #expect(throws: QuickCaloriesError.notQuickCalories) { try orphan.setQuickCalories(pizza) }
        #expect(orphan.name == "Bar")
        #expect(orphan.healthSyncVersion == 1)

        // A food's label never reaches a quick entry.
        let quick = try FoodEntry.logQuickCalories(pizza, into: lunch, in: context)
        let other = Food(name: "Other", labelBasis: .serving(ServingSize(name: "slice")), nutrients: NutrientValues([.energy: 1]))
        context.insert(other)
        try quick.refreshSnapshot(from: other)
        #expect(quick.food == nil)
        #expect(quick.name == "Pizza")
        #expect(quick.healthSyncVersion == 1)
    }

    @Test func relogPasteAndMoveKeepTheFlag() throws {
        let lunch = meal(.lunch)
        let dinner = meal(.dinner)
        let entry = try FoodEntry.logQuickCalories(pizza, into: lunch, createdAt: now, in: context)
        try context.save()

        let again = FoodEntry.relog(entry, createdAt: now.addingTimeInterval(60))
        #expect(again.isQuickCalories)
        #expect(again.food == nil)
        #expect(again.quickCalories == pizza)

        let pasted = dinner.paste([entry], now: now, in: context)
        #expect(pasted.map(\.isQuickCalories) == [true])
        #expect(pasted.first?.quickCalories == pizza)

        dinner.moveIn([entry], in: context)
        #expect(entry.meal === dinner)
        #expect(entry.isQuickCalories)
        #expect(entry.healthSyncVersion == 2)
        try context.save()
        #expect(try stored(FoodEntry.self).filter(\.isQuickCalories).count == 2)
    }

    @Test func recipeDraftsLeaveQuickEntriesOut() throws {
        let lunch = meal()
        let bar = Food(name: "Bar", labelBasis: .serving(ServingSize(name: "1 bar")), nutrients: NutrientValues([.energy: 200]))
        context.insert(bar)
        let quick = try FoodEntry.logQuickCalories(pizza, into: lunch, createdAt: now, in: context)
        let barEntry = try FoodEntry.log(bar, amount: .servings(1, servingName: "1 bar"), into: lunch, orNewMealOf: .lunch, at: now, in: context)
        barEntry.createdAt = now.addingTimeInterval(1)

        #expect(RecipeIngredientDraft.drafts(from: [quick, barEntry]).map(\.snapshot.name) == ["Bar"])
        #expect(RecipeIngredientDraft.drafts(from: [quick]).isEmpty)
    }

    @Test func spokenItemsLogQuickEntriesBesideFoods() throws {
        let apple = Food(name: "Apple", labelBasis: .serving(ServingSize(name: "1 serving")), nutrients: NutrientValues([.energy: 95]))
        context.insert(apple)
        let target = try Meal.spokenTarget(meal: .lunch, day: nil, now: now, timeZone: toronto, in: context)
        let items = [SpokenLogItem(food: apple, amount: .servings(1, servingName: "1 serving")), SpokenLogItem(quickCalories: pizza)]
        #expect(items.map(\.name) == ["Apple", "Pizza"])

        let logged = try FoodEntry.log(items, into: target, timeZone: toronto, now: now, in: context)
        #expect(logged.entries.map(\.isQuickCalories) == [false, true])
        #expect(logged.entries[1].food == nil)
        #expect(logged.entries[1].quickCalories == pizza)
        #expect(logged.entries.allSatisfy { $0.meal === logged.meal })

        // An invalid quick item inserts nothing, not even the food before it.
        try context.save()
        let entries = try context.fetchCount(FetchDescriptor<FoodEntry>())
        let meals = try context.fetchCount(FetchDescriptor<Meal>())
        let dinner = try Meal.spokenTarget(meal: .dinner, day: nil, now: now, timeZone: toronto, in: context)
        #expect(throws: QuickCaloriesError.invalid) {
            try FoodEntry.log([
                SpokenLogItem(food: apple, amount: .servings(1, servingName: "1 serving")),
                SpokenLogItem(quickCalories: QuickCalories(energyKilocalories: -5)),
            ], into: dinner, timeZone: toronto, now: now, in: context)
        }
        #expect(try context.fetchCount(FetchDescriptor<FoodEntry>()) == entries)
        #expect(try context.fetchCount(FetchDescriptor<Meal>()) == meals)
    }

    @Test func undoReversesALogAndAnEdit() throws {
        let lunch = meal()
        try context.save()
        var entry: FoodEntry?
        try edit { entry = try FoodEntry.logQuickCalories(pizza, into: lunch, in: context) }
        let logged = try #require(entry)
        var changed = pizza
        changed.energyKilocalories = 300
        try edit { try logged.setQuickCalories(changed) }
        #expect(try stored(FoodEntry.self).map(\.nutrients[.energy]) == [600])

        undoManager.undo()
        let restored = try stored(FoodEntry.self)
        #expect(restored.map(\.quickCalories) == [pizza])
        #expect(restored.map(\.healthSyncVersion) == [1])
        #expect(restored.map(\.isQuickCalories) == [true])

        undoManager.undo()
        #expect(try stored(FoodEntry.self).isEmpty)

        undoManager.redo()
        #expect(try stored(FoodEntry.self).map(\.quickCalories) == [pizza])
    }
}

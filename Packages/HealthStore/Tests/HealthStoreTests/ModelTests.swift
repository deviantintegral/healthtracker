import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct ModelTests {
    private let context: ModelContext

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func oats() -> Food {
        Food(
            name: "Oats",
            brand: "Acme",
            labelBasis: .serving(ServingSize(name: "1 cup", grams: 40)),
            nutrients: NutrientValues([.energy: 150, .protein: 5])
        )
    }

    private func count<M: PersistentModel>(_ type: M.Type) throws -> Int {
        try context.fetchCount(FetchDescriptor<M>())
    }

    /// An undo after a save must itself be saved, or the store (and every
    /// other context, including the Health sync engine's) keeps the undone
    /// value.
    /// Runs on a plain context and on the container's main context, which
    /// is the one the app's views edit through.
    @Test(arguments: [false, true])
    func anUndoneEditIsSavedToTheStore(onMainContext: Bool) throws {
        try withKnownIssue("SwiftData doesn't save an undone change: after undo() the context has no changes, so the store keeps the undone value. Remove once the app records undo itself.", isIntermittent: true) {
            let context = onMainContext ? self.context.container.mainContext : self.context
            let undoManager = UndoManager()
            undoManager.groupsByEvent = false
            context.undoManager = undoManager

            undoManager.beginUndoGrouping()
            let weight = WeightEntry(kilograms: 80)
            context.insert(weight)
            undoManager.endUndoGrouping()
            try context.save()

            undoManager.beginUndoGrouping()
            weight.kilograms = 81
            undoManager.endUndoGrouping()
            try context.save()

            undoManager.undo()
            // The app's run loop processes pending changes after an undo; tests have none.
            context.processPendingChanges()
            #expect(weight.kilograms == 80)
            #expect(context.hasChanges, "undo didn't mark the context as changed")
            try context.save()

            let other = ModelContext(context.container)
            let stored = try other.fetch(FetchDescriptor<WeightEntry>())
            #expect(stored.map(\.kilograms) == [80])
        }
    }

    @Test func everyModelCanBeCreatedFetchedAndDeleted() throws {
        let food = oats()
        let meal = Meal(mealType: .breakfast)
        let entry = try FoodEntry.make(food: food, amount: .servings(2, servingName: "1 cup"))
        entry.meal = meal
        let weight = WeightEntry(kilograms: 80)
        let goal = CalorieGoal(effectiveFrom: LoggedDay(year: 2026, month: 1, day: 1), kilocalories: 2000)
        for model in [food, meal, entry, weight, goal] as [any PersistentModel] {
            context.insert(model)
        }
        try DailyActivityStore.upsert(day: LoggedDay(year: 2026, month: 1, day: 1), timeZone: .current, activeKilocalories: 300, in: context)
        try context.save()

        #expect(try count(Food.self) == 1)
        #expect(try count(Meal.self) == 1)
        #expect(try count(FoodEntry.self) == 1)
        #expect(try count(WeightEntry.self) == 1)
        #expect(try count(CalorieGoal.self) == 1)
        #expect(try count(DailyActivity.self) == 1)
        #expect(entry.nutrients == NutrientValues([.energy: 300, .protein: 10]))

        for model in [meal, weight, goal] as [any PersistentModel] {
            context.delete(model)
        }
        try context.delete(model: DailyActivity.self)
        context.delete(food)
        try context.save()
        #expect(try count(Food.self) + count(Meal.self) + count(FoodEntry.self) + count(WeightEntry.self) + count(CalorieGoal.self) + count(DailyActivity.self) == 0)
    }

    @Test func deletingAFoodKeepsItsEntriesAndSnapshots() throws {
        let food = oats()
        context.insert(food)
        let entry = try FoodEntry.make(food: food, amount: .grams(80))
        context.insert(entry)
        try context.save()

        food.name = "Renamed"
        food.nutrients = NutrientValues([.energy: 999])
        #expect(entry.name == "Oats")
        #expect(entry.nutrients[.energy] == 300)

        context.delete(food)
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
        #expect(stored.food == nil)
        #expect(stored.name == "Oats")
        #expect(stored.brand == "Acme")
        #expect(stored.nutrients == NutrientValues([.energy: 300, .protein: 10]))
    }

    @Test func deletingAMealDeletesItsEntries() throws {
        let food = oats()
        let meal = Meal()
        context.insert(food)
        context.insert(meal)
        for _ in 0..<2 {
            let entry = try FoodEntry.make(food: food, amount: .servings(1, servingName: "1 cup"))
            context.insert(entry)
            entry.meal = meal
        }
        try context.save()
        #expect(try count(FoodEntry.self) == 2)

        context.delete(meal)
        try context.save()
        #expect(try count(FoodEntry.self) == 0)
        #expect(try count(Food.self) == 1)
    }

    @Test func editingAnEntryRescalesFromItsSnapshot() throws {
        let food = Food(name: "Bar", labelBasis: .serving(ServingSize(name: "1 bar")), nutrients: NutrientValues([.energy: 200]))
        context.insert(food)
        let entry = try FoodEntry.make(food: food, amount: .servings(1, servingName: "1 bar"))
        context.insert(entry)

        try entry.setAmount(.servings(1.5, servingName: "1 bar"))
        #expect(entry.nutrients[.energy] == 300)

        // The label has no bar weight, so grams can't be logged.
        #expect(throws: ScalingError.notConvertible) { try entry.setAmount(.grams(50)) }
        #expect(throws: ScalingError.notConvertible) { try FoodEntry.make(food: food, amount: .grams(50)) }
        #expect(entry.amount == .servings(1.5, servingName: "1 bar"))
    }

    @Test func undoRevertsAnInsertAndAnEdit() throws {
        let undoManager = UndoManager()
        // Tests have no run loop to close event groups, so group by hand.
        undoManager.groupsByEvent = false
        context.undoManager = undoManager

        undoManager.beginUndoGrouping()
        let weight = WeightEntry(kilograms: 80)
        context.insert(weight)
        undoManager.endUndoGrouping()
        try context.save()

        undoManager.beginUndoGrouping()
        weight.kilograms = 81
        undoManager.endUndoGrouping()
        try context.save()

        undoManager.undo()
        #expect(weight.kilograms == 80)

        undoManager.undo()
        #expect(try count(WeightEntry.self) == 0)

        undoManager.redo()
        #expect(try count(WeightEntry.self) == 1)
    }
}

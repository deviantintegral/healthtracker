import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Undo and redo through `ModelContext.edit(undoManager:_:)`. Every check
/// reads the store through a second context: SwiftData's own undo restored
/// values in memory without saving them, which is what this replaces.
@MainActor
struct ModelUndoTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let undoManager = UndoManager()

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

    private func bar() -> Food {
        Food(name: "Bar", labelBasis: .serving(ServingSize(name: "1 bar")), nutrients: NutrientValues([.energy: 200]))
    }

    @Test func anUndoneEditAndItsRedoAreSaved() throws {
        let weight = WeightEntry(kilograms: 80)
        edit { context.insert(weight) }
        try edit { try weight.update(kilograms: 81) }
        #expect(try stored(WeightEntry.self).map(\.kilograms) == [81])

        undoManager.undo()
        #expect(try stored(WeightEntry.self).map(\.kilograms) == [80])
        #expect(try stored(WeightEntry.self).map(\.healthSyncVersion) == [1])

        undoManager.redo()
        #expect(try stored(WeightEntry.self).map(\.kilograms) == [81])
        #expect(try stored(WeightEntry.self).map(\.healthSyncVersion) == [2])
    }

    @Test func undoingAnInsertDeletesItFromHealthToo() throws {
        let weight = WeightEntry(kilograms: 80)
        edit { context.insert(weight) }
        let identifier = weight.healthSyncIdentifier

        undoManager.undo()
        #expect(try stored(WeightEntry.self).isEmpty)
        #expect(try stored(PendingHealthDeletion.self).map(\.syncIdentifier) == [identifier])

        // Redo brings it back with its identity, and drops the tombstone.
        undoManager.redo()
        #expect(try stored(WeightEntry.self).map(\.healthSyncIdentifier) == [identifier])
        #expect(try stored(PendingHealthDeletion.self).isEmpty)
    }

    @Test func undoingAWeightDeletionRestoresItAndRemovesItsTombstone() throws {
        let weight = WeightEntry(kilograms: 80, note: "Morning")
        edit { context.insert(weight) }
        try edit { try weight.update(kilograms: 81) }
        let identifier = weight.healthSyncIdentifier
        try edit { try HealthRecords.delete(weight, in: context) }
        #expect(try stored(WeightEntry.self).isEmpty)
        #expect(try stored(PendingHealthDeletion.self).count == 1)

        undoManager.undo()
        let restored = try stored(WeightEntry.self)
        #expect(restored.map(\.healthSyncIdentifier) == [identifier])
        #expect(restored.map(\.kilograms) == [81])
        #expect(restored.map(\.healthSyncVersion) == [2])
        #expect(restored.map(\.note) == ["Morning"])
        #expect(try stored(PendingHealthDeletion.self).isEmpty)

        // Redo deletes it again with exactly one tombstone.
        undoManager.redo()
        #expect(try stored(WeightEntry.self).isEmpty)
        #expect(try stored(PendingHealthDeletion.self).map(\.syncIdentifier) == [identifier])
    }

    @Test func undoReachesEditsMadeBeforeADeletionThatWasUndone() throws {
        let weight = WeightEntry(kilograms: 80)
        edit { context.insert(weight) }
        try edit { try weight.update(kilograms: 81) }
        try edit { try HealthRecords.delete(weight, in: context) }

        undoManager.undo() // The deletion: re-creates the weight.
        undoManager.undo() // The edit: applies to the re-created weight.
        #expect(try stored(WeightEntry.self).map(\.kilograms) == [80])
        undoManager.undo() // The insert.
        #expect(try stored(WeightEntry.self).isEmpty)

        undoManager.redo()
        undoManager.redo()
        undoManager.redo()
        #expect(try stored(WeightEntry.self).isEmpty)
        undoManager.undo()
        #expect(try stored(WeightEntry.self).map(\.kilograms) == [81])
    }

    @Test func undoingAMealDeletionRestoresItsEntries() throws {
        let food = bar()
        let meal = Meal(mealType: .lunch, note: "Desk")
        try edit {
            context.insert(food)
            context.insert(meal)
            for servings in [1.0, 2.0] {
                let entry = try FoodEntry.make(food: food, amount: .servings(servings, servingName: "1 bar"))
                context.insert(entry)
                entry.meal = meal
            }
        }
        let identifiers = Set((meal.entries ?? []).map(\.healthSyncIdentifier))

        edit { HealthRecords.delete(meal, in: context) }
        #expect(try stored(Meal.self).isEmpty)
        #expect(try stored(FoodEntry.self).isEmpty)
        #expect(Set(try stored(PendingHealthDeletion.self).map(\.syncIdentifier)) == identifiers)

        undoManager.undo()
        let meals = try stored(Meal.self)
        #expect(meals.map(\.note) == ["Desk"])
        #expect(meals.map(\.mealType) == [.lunch])
        let entries = meals.first?.entries ?? []
        #expect(Set(entries.map(\.healthSyncIdentifier)) == identifiers)
        #expect(Set(entries.map(\.amount)) == [.servings(1, servingName: "1 bar"), .servings(2, servingName: "1 bar")])
        #expect(entries.allSatisfy { $0.food?.name == "Bar" })
        #expect(try stored(PendingHealthDeletion.self).isEmpty)
    }

    @Test func undoingAFoodDeletionLinksItsEntriesAgain() throws {
        let food = bar()
        food.thumbnailData = Data([1, 2])
        food.panelPhotoData = Data([3, 4])
        try edit {
            context.insert(food)
            let entry = try FoodEntry.make(food: food, amount: .servings(1, servingName: "1 bar"))
            context.insert(entry)
        }
        edit { context.delete(food) }
        #expect(try stored(FoodEntry.self).map { $0.food == nil } == [true])

        undoManager.undo()
        #expect(try stored(Food.self).map(\.name) == ["Bar"])
        #expect(try stored(FoodEntry.self).map { $0.food?.name } == ["Bar"])
        // Both photos come back with the food.
        #expect(try stored(Food.self).map(\.thumbnailData) == [Data([1, 2])])
        #expect(try stored(Food.self).map(\.panelPhotoData) == [Data([3, 4])])
    }

    @Test func undoingAGoalChangeRestoresTheDaysGoal() throws {
        let day = LoggedDay(year: 2026, month: 6, day: 1)
        try edit { _ = try CalorieGoal.set(kilocalories: 2000, from: day, in: context) }
        try edit { _ = try CalorieGoal.set(kilocalories: 2500, from: day, in: context) }
        #expect(try stored(CalorieGoal.self).map(\.kilocalories) == [2500])

        undoManager.undo()
        #expect(try stored(CalorieGoal.self).map(\.kilocalories) == [2000])
        undoManager.undo()
        #expect(try stored(CalorieGoal.self).isEmpty)
    }

    @Test func undoingUseThisGoalRestoresTheGoalsSource() throws {
        let day = LoggedDay(year: 2026, month: 6, day: 1)
        try edit { _ = try CalorieGoal.set(kilocalories: 2000, from: day, in: context) }
        try edit { _ = try CalorieGoal.set(kilocalories: 1820, from: day, source: .weightGoal, in: context) }
        #expect(try stored(CalorieGoal.self).map(\.source) == [.weightGoal])

        undoManager.undo()
        #expect(try stored(CalorieGoal.self).map(\.source) == [.entered])
        #expect(try stored(CalorieGoal.self).map(\.kilocalories) == [2000])
        undoManager.redo()
        #expect(try stored(CalorieGoal.self).map(\.source) == [.weightGoal])
        #expect(try stored(CalorieGoal.self).map(\.kilocalories) == [1820])
    }

    @Test func undoingWeightGoalAndProfileEditsRestoresThem() throws {
        let day = LoggedDay(year: 2027, month: 3, day: 1)
        try edit { _ = try WeightGoal.set(goalKilograms: 75, trendKilograms: 82, targetDay: day, in: context) }
        try edit { _ = try WeightGoal.set(goalKilograms: 72, trendKilograms: 80, targetDay: nil, in: context) }
        #expect(try stored(WeightGoal.self).map(\.goalKilograms) == [72])

        undoManager.undo()
        let restored = try #require(try stored(WeightGoal.self).first)
        #expect(restored.goalKilograms == 75)
        #expect(restored.startKilograms == 82)
        #expect(restored.targetLoggedDay == day)

        // Undoing a clear brings the goal back; undoing the first set removes it.
        try edit { try WeightGoal.clear(in: context) }
        #expect(try stored(WeightGoal.self).isEmpty)
        undoManager.undo()
        #expect(try stored(WeightGoal.self).map(\.startKilograms) == [82])
        undoManager.undo()
        #expect(try stored(WeightGoal.self).isEmpty)

        try edit { try UserProfile.update(in: context) { $0.sex = .female; $0.heightCentimetres = 165 } }
        try edit { try UserProfile.update(in: context) { $0.heightCentimetres = nil } }
        undoManager.undo()
        #expect(try stored(UserProfile.self).map(\.profile) == [BodyProfile(sex: .female, heightCentimetres: 165)])
    }

    @Test func anEditWithoutAnUndoManagerIsSaved() throws {
        context.edit(undoManager: nil) { context.insert(WeightEntry(kilograms: 70)) }
        #expect(try stored(WeightEntry.self).map(\.kilograms) == [70])
        #expect(!undoManager.canUndo)
    }

    /// Every user-edited model is undoable, and its `UndoValues` cover every
    /// stored property. When this fails after a schema change, add the new
    /// property to the model's extension in UndoableModels.swift.
    @Test(arguments: ["Food", "RecipeIngredient", "Meal", "FoodEntry", "WeightEntry", "CalorieGoal", "PendingHealthDeletion", "PendingScan", "WeightGoal", "UserProfile", "RestaurantMenu"])
    func undoCoversEveryStoredProperty(entityName: String) throws {
        let covered: [String: Set<String>] = [
            "Food": Food.undoPropertyNames,
            "RecipeIngredient": RecipeIngredient.undoPropertyNames,
            "Meal": Meal.undoPropertyNames,
            "FoodEntry": FoodEntry.undoPropertyNames,
            "WeightEntry": WeightEntry.undoPropertyNames,
            "CalorieGoal": CalorieGoal.undoPropertyNames,
            "PendingHealthDeletion": PendingHealthDeletion.undoPropertyNames,
            "PendingScan": PendingScan.undoPropertyNames,
            "WeightGoal": WeightGoal.undoPropertyNames,
            "UserProfile": UserProfile.undoPropertyNames,
            "RestaurantMenu": RestaurantMenu.undoPropertyNames,
        ]
        let entity = try #require(HealthStoreContainer.schema.entities.first { $0.name == entityName })
        let stored = Set(entity.attributes.map(\.name)).union(entity.relationships.map(\.name))
        #expect(stored == covered[entityName])
    }

    @Test func onlySyncEngineModelsAreNotUndoable() {
        let notUndoable = HealthStoreContainer.schema.entities.map(\.name).filter {
            !["Food", "RecipeIngredient", "Meal", "FoodEntry", "WeightEntry", "CalorieGoal", "PendingHealthDeletion", "PendingScan", "WeightGoal", "UserProfile", "RestaurantMenu"].contains($0)
        }
        #expect(Set(notUndoable) == ["DailyActivity", "HealthSyncState"])
    }
}

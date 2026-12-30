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

    @Test func undoingNutrientGoalEditsRestoresTheDaysRecords() throws {
        let day = LoggedDay(year: 2026, month: 6, day: 1)
        try edit { _ = try NutrientGoal.set(.protein, amount: 100, from: day, in: context) }
        let set = try stored(NutrientGoal.self).map(\.record)
        #expect(set.map(\.amount) == [100])

        // The whole record comes back, `updatedAt` included.
        try edit { _ = try NutrientGoal.set(.protein, amount: nil, from: day, in: context) }
        #expect(try stored(NutrientGoal.self).map(\.amount) == [nil])
        undoManager.undo()
        #expect(try stored(NutrientGoal.self).map(\.record) == set)
        undoManager.redo()
        #expect(try stored(NutrientGoal.self).map(\.amount) == [nil])
        undoManager.undo()

        // So does a duplicate from another device that the edit deleted.
        let duplicate = NutrientGoal(
            nutrientRaw: Nutrient.protein.rawValue, amount: 90, effectiveFrom: day, timeZone: .current)
        duplicate.updatedAt = Date(timeIntervalSince1970: 1_700_000_000)
        context.insert(duplicate)
        try context.save()
        try edit { _ = try NutrientGoal.set(.protein, amount: 130, from: day, in: context) }
        #expect(try stored(NutrientGoal.self).map(\.amount) == [130])
        undoManager.undo()
        #expect(try Set(stored(NutrientGoal.self).map(\.amount)) == [90, 100])
        undoManager.redo()
        #expect(try stored(NutrientGoal.self).map(\.amount) == [130])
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

    /// What an editor's Save checks (issue #426): the model it was opened on
    /// is gone once deleted, in its context or another, and undoing the
    /// deletion gives Save the re-created one to write to.
    @Test func anEditorFindsItsModelUntilDeletedAndAgainAfterUndo() throws {
        let food = bar()
        let meal = Meal(timestamp: .now, mealType: .lunch)
        let weight = WeightEntry(kilograms: 80)
        var logged: FoodEntry?
        try edit {
            context.insert(food)
            context.insert(meal)
            context.insert(weight)
            logged = try FoodEntry.log(food, amount: .servings(1, servingName: "1 bar"), into: meal, orNewMealOf: .lunch, at: .now, in: context)
        }
        let entry = try #require(logged)
        #expect(context.liveModel(of: food) === food)
        #expect(context.liveModel(of: entry) === entry)
        #expect(context.liveModel(of: meal) === meal)
        #expect(context.liveModel(of: weight) === weight)

        try edit {
            RecipeStore.delete([food], in: context)
            HealthRecords.delete(meal, in: context)
            try HealthRecords.delete(weight, in: context)
        }
        #expect(context.liveModel(of: food) == nil)
        #expect(context.liveModel(of: entry) == nil)
        #expect(context.liveModel(of: meal) == nil)
        #expect(context.liveModel(of: weight) == nil)

        undoManager.undo()
        let restoredFood = try #require(context.liveModel(of: food))
        let restoredEntry = try #require(context.liveModel(of: entry))
        let restoredMeal = try #require(context.liveModel(of: meal))
        let restoredWeight = try #require(context.liveModel(of: weight))
        try edit {
            restoredFood.name = "Granola bar"
            try restoredEntry.setAmount(.servings(2, servingName: "1 bar"))
            restoredMeal.note = "Late"
            try restoredWeight.update(kilograms: 81)
        }
        #expect(try stored(Food.self).map(\.name) == ["Granola bar"])
        #expect(try stored(FoodEntry.self).map(\.amount) == [.servings(2, servingName: "1 bar")])
        #expect(try stored(Meal.self).map(\.note) == ["Late"])
        #expect(try stored(WeightEntry.self).map(\.kilograms) == [81])
    }

    /// Sync deletes through another context. The model's own `isDeleted` and
    /// `modelContext` don't show that, so Save can't go by them.
    @Test func anEditorNoticesADeletionInAnotherContext() throws {
        let weight = WeightEntry(kilograms: 80)
        edit { context.insert(weight) }

        let other = ModelContext(container)
        other.delete(try #require(other.liveModel(of: weight)))
        try other.save()

        #expect(!weight.isDeleted && weight.modelContext != nil)
        #expect(context.liveModel(of: weight) == nil)
    }

    /// Every user-edited model is undoable, and its `UndoValues` cover every
    /// stored property. When this fails after a schema change, add the new
    /// property to the model's extension in UndoableModels.swift.
    @Test(arguments: ["Food", "RecipeIngredient", "Meal", "FoodEntry", "WeightEntry", "CalorieGoal", "PendingHealthDeletion", "PendingScan", "WeightGoal", "UserProfile", "RestaurantMenu", "NutrientGoal"])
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
            "NutrientGoal": NutrientGoal.undoPropertyNames,
        ]
        let entity = try #require(HealthStoreContainer.schema.entities.first { $0.name == entityName })
        let stored = Set(entity.attributes.map(\.name)).union(entity.relationships.map(\.name))
        #expect(stored == covered[entityName])
    }

    @Test func onlySyncEngineModelsAreNotUndoable() {
        let notUndoable = HealthStoreContainer.schema.entities.map(\.name).filter {
            !["Food", "RecipeIngredient", "Meal", "FoodEntry", "WeightEntry", "CalorieGoal", "PendingHealthDeletion", "PendingScan", "WeightGoal", "UserProfile", "RestaurantMenu", "NutrientGoal"].contains($0)
        }
        #expect(Set(notUndoable) == ["DailyActivity", "HealthSyncState"])
    }
}

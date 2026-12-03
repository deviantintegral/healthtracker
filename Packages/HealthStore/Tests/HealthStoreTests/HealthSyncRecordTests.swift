import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct HealthSyncRecordTests {
    private let context: ModelContext

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func count<M: PersistentModel>(_ type: M.Type) throws -> Int {
        try context.fetchCount(FetchDescriptor<M>())
    }

    private func bar() -> Food {
        Food(name: "Bar", labelBasis: .serving(ServingSize(name: "1 bar")), nutrients: NutrientValues([.energy: 200]))
    }

    @Test func healthUpsertInsertsUpdatesAndMergesDuplicates() throws {
        let sample = UUID()
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        try WeightEntry.upsertFromHealth(sampleUUID: sample, date: date, kilograms: 80, sourceName: "Scale", in: context)
        try WeightEntry.upsertFromHealth(sampleUUID: sample, date: date, kilograms: 80.5, sourceName: "Scale", in: context)
        try context.save()
        #expect(try count(WeightEntry.self) == 1)

        // Simulate a second device's import of the same sample arriving via sync.
        let duplicate = WeightEntry(timestamp: date, kilograms: 79)
        duplicate.origin = .health
        duplicate.healthSampleUUID = sample
        context.insert(duplicate)
        try context.save()
        let expectedWinner = try context.fetch(FetchDescriptor<WeightEntry>()).map(\.syncID).min { $0.uuidString < $1.uuidString }

        let kept = try WeightEntry.upsertFromHealth(sampleUUID: sample, date: date, kilograms: 81, sourceName: "Scale", in: context)
        try context.save()
        let entries = try context.fetch(FetchDescriptor<WeightEntry>())
        #expect(entries.count == 1)
        #expect(kept.syncID == expectedWinner)
        #expect(kept.kilograms == 81)
        #expect(kept.origin == .health)
        #expect(kept.syncSnapshot.origin == .health(sampleUUID: sample, sourceName: "Scale"))

        try WeightEntry.deleteImported(sampleUUID: sample, in: context)
        try context.save()
        #expect(try count(WeightEntry.self) == 0)
        #expect(try count(PendingHealthDeletion.self) == 0)
    }

    @Test func editsBumpTheHealthSyncVersion() throws {
        let weight = WeightEntry(kilograms: 80)
        let food = bar()
        let meal = Meal(mealType: .lunch)
        let entry = try FoodEntry.make(food: food, amount: .servings(1, servingName: "1 bar"))
        entry.meal = meal
        for model in [weight, food, meal, entry] as [any PersistentModel] { context.insert(model) }
        try context.save()

        try weight.update(kilograms: 81)
        try weight.update(note: "after run")
        try weight.update(kilograms: 81)  // unchanged: no bump
        #expect(weight.healthSyncVersion == 3)
        #expect(weight.syncSnapshot.version == 3)

        try entry.setAmount(.servings(2, servingName: "1 bar"))
        #expect(entry.healthSyncVersion == 2)
        food.nutrients = NutrientValues([.energy: 250])
        try entry.refreshSnapshot(from: food)
        #expect(entry.healthSyncVersion == 3)
        #expect(entry.nutrients[.energy] == 500)

        let later = meal.timestamp.addingTimeInterval(3600)
        meal.setTimestamp(later)
        #expect(entry.healthSyncVersion == 4)
        #expect(entry.syncSnapshot.mealTime == later)
        #expect(entry.syncSnapshot.version == 4)
    }

    @Test func healthOriginWeightsAreReadOnly() throws {
        let weight = try WeightEntry.upsertFromHealth(sampleUUID: UUID(), date: .now, kilograms: 80, sourceName: "Scale", in: context)
        try context.save()

        #expect(throws: HealthRecordError.readOnly) { try weight.update(kilograms: 70) }
        #expect(throws: HealthRecordError.readOnly) { try HealthRecords.delete(weight, in: context) }
        try context.save()
        #expect(weight.kilograms == 80)
        #expect(try count(WeightEntry.self) == 1)
        #expect(try count(PendingHealthDeletion.self) == 0)
    }

    @Test func deletingAMealLeavesATombstonePerEntry() throws {
        let food = bar()
        let meal = Meal(mealType: .dinner)
        let entries = try (1...2).map { _ in try FoodEntry.make(food: food, amount: .servings(1, servingName: "1 bar")) }
        context.insert(food)
        context.insert(meal)
        for entry in entries {
            context.insert(entry)
            entry.meal = meal
        }
        try context.save()
        // Read the identifiers before the entries are deleted.
        let expected = Set(entries.map { HealthTombstone(syncIdentifier: $0.healthSyncIdentifier, kind: .food) })
        #expect(expected.count == 2)

        HealthRecords.delete(meal, in: context)
        try context.save()

        #expect(try count(Meal.self) == 0)
        #expect(try count(FoodEntry.self) == 0)
        let tombstones = try PendingHealthDeletion.tombstones(in: context)
        #expect(Set(tombstones) == expected)
        #expect(try count(PendingHealthDeletion.self) == 2)

        for tombstone in tombstones {
            try PendingHealthDeletion.remove(tombstone, in: context)
        }
        try context.save()
        #expect(try count(PendingHealthDeletion.self) == 0)
    }

    @Test func undoingAWeightDeletionAlsoRemovesItsTombstone() throws {
        // Same sequence as ModelTests.undoRevertsAnInsertAndAnEdit: attach the
        // undo manager first and don't fetch between saving and undoing.
        // Saving first and fetching before undo() crashed on CI with
        // "endUndoGrouping called with no matching begin".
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
        try HealthRecords.delete(weight, in: context)
        undoManager.endUndoGrouping()
        try context.save()

        undoManager.undo()
        #expect(try count(WeightEntry.self) == 1)
        #expect(try count(PendingHealthDeletion.self) == 0)
    }
}

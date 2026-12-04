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
        #expect(kept.syncSnapshot(writtenVersion: nil).origin == .health(sampleUUID: sample, sourceName: "Scale"))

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
        #expect(weight.syncSnapshot(writtenVersion: nil).version == 3)

        try entry.setAmount(.servings(2, servingName: "1 bar"))
        #expect(entry.healthSyncVersion == 2)
        food.nutrients = NutrientValues([.energy: 250])
        try entry.refreshSnapshot(from: food)
        #expect(entry.healthSyncVersion == 3)
        #expect(entry.nutrients[.energy] == 500)

        let later = meal.timestamp.addingTimeInterval(3600)
        meal.setTimestamp(later)
        #expect(entry.healthSyncVersion == 4)
        #expect(entry.syncSnapshot(writtenVersion: nil).mealTime == later)
        #expect(entry.syncSnapshot(writtenVersion: nil).version == 4)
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

    @Test func aWeightDeletedInHealthIsDeletedWithoutATombstone() throws {
        let app = WeightEntry(kilograms: 80)
        context.insert(app)
        let imported = try WeightEntry.upsertFromHealth(sampleUUID: UUID(), date: .now, kilograms: 81, sourceName: "Scale", in: context)
        try context.save()

        try WeightEntry.deleteAfterHealthDeletion(syncID: app.syncID, in: context)
        // Health-origin entries are left to `deleteImported`.
        try WeightEntry.deleteAfterHealthDeletion(syncID: imported.syncID, in: context)
        try context.save()

        let remaining = try context.fetch(FetchDescriptor<WeightEntry>())
        #expect(remaining.map(\.origin) == [.health])
        #expect(try count(PendingHealthDeletion.self) == 0)
    }

    // The undo tests below follow ModelTests.undoRevertsAnInsertAndAnEdit:
    // attach the undo manager first, group by hand, and don't fetch between
    // saving and undoing. What an undo means for Health (a rewrite above the
    // written version) is covered by HealthSyncEngineTests.

    /// A manually grouped undo manager attached to the test's context.
    private func attachUndoManager() -> UndoManager {
        let undoManager = UndoManager()
        // Tests have no run loop to close event groups, so group by hand.
        undoManager.groupsByEvent = false
        context.undoManager = undoManager
        return undoManager
    }

    @Test func undoingAWeightEditRestoresItsValueAndVersion() throws {
        let undoManager = attachUndoManager()

        undoManager.beginUndoGrouping()
        let weight = WeightEntry(kilograms: 80)
        context.insert(weight)
        undoManager.endUndoGrouping()
        try context.save()

        undoManager.beginUndoGrouping()
        try weight.update(kilograms: 81)
        undoManager.endUndoGrouping()
        try context.save()
        #expect(weight.healthSyncVersion == 2)

        undoManager.undo()
        #expect(weight.kilograms == 80)
        #expect(weight.healthSyncVersion == 1)
    }

    @Test func undoingAFoodEntryDeletionRestoresItWithItsIdentity() throws {
        let undoManager = attachUndoManager()

        undoManager.beginUndoGrouping()
        let food = bar()
        let entry = try FoodEntry.make(food: food, amount: .servings(1, servingName: "1 bar"))
        context.insert(food)
        context.insert(entry)
        try entry.setAmount(.servings(2, servingName: "1 bar"))
        undoManager.endUndoGrouping()
        try context.save()
        let syncID = entry.syncID

        undoManager.beginUndoGrouping()
        HealthRecords.delete(entry, in: context)
        undoManager.endUndoGrouping()
        try context.save()

        undoManager.undo()
        let restored = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
        #expect(restored.syncID == syncID)
        #expect(restored.healthSyncVersion == 2)
        #expect(try count(PendingHealthDeletion.self) == 0)
    }

    @Test func writtenVersionsPersistInTheSyncState() throws {
        let state = try HealthSyncState.current(in: context)
        #expect(state.writtenVersion(for: "weight:a") == nil)
        state.setWrittenVersion(1, for: "weight:a")
        state.setWrittenVersion(3, for: "food:b")
        state.setWrittenVersion(2, for: "weight:a")
        state.setAnchor(Data([1, 2]), for: "anchor")
        try context.save()

        // Read it back in another context, kept alive while its model is used.
        let other = ModelContext(context.container)
        try withExtendedLifetime(other) {
            let reread = try HealthSyncState.current(in: other)
            #expect(reread.writtenVersion(for: "weight:a") == 2)
            #expect(reread.writtenVersion(for: "food:b") == 3)
            #expect(reread.writtenVersions == ["weight:a": 2, "food:b": 3])
            // The map is independent of the anchors stored beside it.
            #expect(reread.anchor(for: "anchor") == Data([1, 2]))

            reread.removeWrittenVersion(for: "weight:a")
            reread.removeWrittenVersion(for: "missing")
            #expect(reread.writtenVersion(for: "weight:a") == nil)
            #expect(reread.writtenVersions == ["food:b": 3])
        }
    }
}

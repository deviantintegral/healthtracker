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
    // saving and undoing.

    /// A manually grouped undo manager attached to the test's context.
    private func attachUndoManager() -> UndoManager {
        let undoManager = UndoManager()
        // Tests have no run loop to close event groups, so group by hand.
        undoManager.groupsByEvent = false
        context.undoManager = undoManager
        return undoManager
    }

    /// Records a Health write the way the sync engine does: outside the
    /// user's undo stack.
    private func markWritten(_ weight: WeightEntry, undoManager: UndoManager) throws {
        undoManager.disableUndoRegistration()
        weight.lastWrittenHealthVersion = weight.healthSyncVersion
        try context.save()
        undoManager.enableUndoRegistration()
    }

    @Test func undoingAWrittenEditLeavesTheWeightNeedingARewrite() throws {
        let undoManager = attachUndoManager()

        undoManager.beginUndoGrouping()
        let weight = WeightEntry(kilograms: 80)
        context.insert(weight)
        undoManager.endUndoGrouping()
        try context.save()
        try markWritten(weight, undoManager: undoManager)

        undoManager.beginUndoGrouping()
        try weight.update(kilograms: 81)
        undoManager.endUndoGrouping()
        try context.save()
        try markWritten(weight, undoManager: undoManager)
        #expect(weight.lastWrittenHealthVersion == 2)
        #expect(WeightReconciler.reconcileOutgoing(appEntries: [weight.syncSnapshot], tombstones: []).isEmpty)

        // Undo restores version 1 while Health holds version 2. The undo
        // leaves the engine's bookkeeping alone, so the entry is written
        // again above version 2 and Health takes the restored value.
        undoManager.undo()
        #expect(weight.kilograms == 80)
        #expect(weight.healthSyncVersion == 1)
        #expect(weight.lastWrittenHealthVersion == 2)
        let actions = WeightReconciler.reconcileOutgoing(appEntries: [weight.syncSnapshot], tombstones: [])
        guard case .writeToHealth(let write) = actions.first, actions.count == 1 else {
            Issue.record("expected one write, got \(actions)")
            return
        }
        #expect(write.version == 3)
        #expect(write.kilograms == 80)
    }

    @Test func undoingADeletionMarksTheRestoredWeightForARewrite() throws {
        let undoManager = attachUndoManager()

        undoManager.beginUndoGrouping()
        let weight = WeightEntry(kilograms: 80)
        context.insert(weight)
        undoManager.endUndoGrouping()
        try context.save()
        try markWritten(weight, undoManager: undoManager)
        let syncID = weight.syncID

        undoManager.beginUndoGrouping()
        try HealthRecords.delete(weight, in: context)
        undoManager.endUndoGrouping()
        try context.save()

        // A sync pass may already have deleted the sample, so the restored
        // entry must not still look written.
        undoManager.undo()
        let restored = try #require(try context.fetch(FetchDescriptor<WeightEntry>()).first)
        #expect(restored.syncID == syncID)
        #expect(restored.lastWrittenHealthVersion == nil)
        #expect(restored.healthSyncVersion == 2)
        #expect(try count(PendingHealthDeletion.self) == 0)
        let actions = WeightReconciler.reconcileOutgoing(appEntries: [restored.syncSnapshot], tombstones: [])
        #expect(actions == [.writeToHealth(restored.syncSnapshot)])
    }

    @Test func undoingAFoodEntryDeletionMarksItForARewrite() throws {
        let undoManager = attachUndoManager()

        undoManager.beginUndoGrouping()
        let food = bar()
        let entry = try FoodEntry.make(food: food, amount: .servings(1, servingName: "1 bar"))
        context.insert(food)
        context.insert(entry)
        undoManager.endUndoGrouping()
        try context.save()
        undoManager.disableUndoRegistration()
        entry.lastWrittenHealthVersion = entry.healthSyncVersion
        try context.save()
        undoManager.enableUndoRegistration()

        undoManager.beginUndoGrouping()
        HealthRecords.delete(entry, in: context)
        undoManager.endUndoGrouping()
        try context.save()

        undoManager.undo()
        let restored = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
        #expect(restored.lastWrittenHealthVersion == nil)
        #expect(restored.healthSyncVersion == 2)
        #expect(FoodReconciler.reconcileOutgoing(entries: [restored.syncSnapshot], tombstones: []).count == 1)
    }
}

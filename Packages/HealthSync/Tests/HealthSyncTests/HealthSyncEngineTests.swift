import Foundation
import HealthCore
import HealthStore
import SwiftData
import Synchronization
import Testing
import HealthSync

private let toronto = TimeZone(identifier: "America/Toronto")!
/// 2027-01-15 08:00 UTC, 03:00 in Toronto.
private let day = Date(timeIntervalSince1970: 1_800_000_000)
private let clock = day.addingTimeInterval(3600)

private func startOfDay(_ offset: Int) -> Date {
    LoggedDay(date: day, timeZone: toronto).adding(days: offset).start(in: toronto)
}

private func dietary(_ nutrient: Nutrient) -> HealthDataType {
    .dietary(nutrient.healthKitIdentifier!)
}

/// Collects progress callbacks, which arrive on the engine's executor.
private final class ProgressRecorder: Sendable {
    private let events = Mutex<[SyncProgress]>([])

    func record(_ progress: SyncProgress) {
        events.withLock { $0.append(progress) }
    }

    var phases: [SyncProgress.Phase] {
        events.withLock { events in
            var phases: [SyncProgress.Phase] = []
            for event in events where phases.last != event.phase {
                phases.append(event.phase)
            }
            return phases
        }
    }
}

/// Keeps the test's contexts alive while their models are in use.
@MainActor
private final class ContextKeeper {
    var contexts: [ModelContext] = []
}

/// End-to-end sync passes against `FakeHealthGateway` and an in-memory store.
/// Each read uses a fresh context, so it sees what the engine saved.
@MainActor
struct HealthSyncEngineTests {
    private let container: ModelContainer
    private let keeper = ContextKeeper()

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
    }

    private func makeEngine(_ health: FakeHealthGateway) -> HealthSyncEngine {
        HealthSyncEngine(modelContainer: container, gateway: health, timeZone: { toronto }, now: { clock })
    }

    private func fresh() -> ModelContext {
        let context = ModelContext(container)
        keeper.contexts.append(context)
        return context
    }

    private func weights() throws -> [WeightEntry] {
        try fresh().fetch(FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.timestamp)]))
    }

    /// The version this device last wrote to Health for a sync identifier,
    /// from the device-local sync state.
    private func writtenVersion(_ syncIdentifier: String) throws -> Int? {
        try HealthSyncState.current(in: fresh()).writtenVersion(for: syncIdentifier)
    }

    /// Inserts app-origin weights and saves them.
    @discardableResult
    private func logWeights(_ kilograms: [Double]) throws -> [UUID] {
        let context = fresh()
        let entries = kilograms.enumerated().map { index, value in
            WeightEntry(timestamp: day.addingTimeInterval(Double(index) * 60), kilograms: value)
        }
        for entry in entries { context.insert(entry) }
        try context.save()
        return entries.map(\.syncID)
    }

    /// Logs one food entry in a meal at `mealTime` and saves it.
    @discardableResult
    private func logFood(
        name: String = "Oat Bar",
        nutrients: [Nutrient: Double] = [.energy: 250, .protein: 10],
        servings: Double = 1,
        mealTime: Date = day
    ) throws -> UUID {
        let context = fresh()
        let food = Food(name: name, labelBasis: .serving(ServingSize(name: "1 bar")), nutrients: NutrientValues(nutrients))
        let meal = Meal(timestamp: mealTime, timeZone: toronto, mealType: .breakfast)
        let entry = try FoodEntry.make(food: food, amount: .servings(servings, servingName: "1 bar"))
        entry.meal = meal
        for model in [food, meal, entry] as [any PersistentModel] { context.insert(model) }
        try context.save()
        return entry.syncID
    }

    // MARK: Scenarios

    @Test func firstRunBackfillsWeightsAndActiveEnergy() async throws {
        let health = FakeHealthGateway(authorized: true)
        let older = await health.addExternalWeight(kilograms: 81, date: day.addingTimeInterval(-2 * 86_400), sourceName: "Smart Scale")
        let newer = await health.addExternalWeight(kilograms: 80.5, date: day.addingTimeInterval(-86_400), sourceName: "Smart Scale")
        await health.setActiveEnergy([
            DailyEnergy(date: startOfDay(-2), kilocalories: 300),
            DailyEnergy(date: startOfDay(-1), kilocalories: 450),
            DailyEnergy(date: startOfDay(0), kilocalories: 120),
        ])
        let appWeight = try #require(try logWeights([80]).first)
        let engine = makeEngine(health)

        let recorder = ProgressRecorder()
        let result = await engine.run { recorder.record($0) }
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsImported == 2)
        #expect(result.weightsWritten == 1)
        #expect(result.activityDaysUpdated == 3)
        #expect(result.skippedTypes.isEmpty)
        #expect(recorder.phases == SyncProgress.Phase.allCases)

        // Health weights are imported with their source; the app weight is written.
        let stored = try weights()
        #expect(stored.count == 3)
        let imported = stored.filter { $0.origin == .health }
        #expect(imported.compactMap(\.healthSampleUUID) == [older, newer])
        #expect(imported.map(\.kilograms) == [81, 80.5])
        #expect(imported.allSatisfy { $0.healthSourceName == "Smart Scale" })
        let app = try #require(stored.first { $0.syncID == appWeight })
        #expect(try writtenVersion(app.healthSyncIdentifier) == 1)

        let written = await health.weights.filter { $0.sourceName == FakeHealthGateway.appSourceName }
        #expect(written.compactMap(\.syncIdentifier) == [app.healthSyncIdentifier])
        #expect(written.compactMap(\.syncVersion) == [1])
        #expect(written.map(\.value) == [80])

        // Active Energy is stored per Toronto day.
        let activity = try fresh().fetch(FetchDescriptor<DailyActivity>(sortBy: [SortDescriptor(\.day)]))
        let expectedDays = [-2, -1, 0].map { LoggedDay(date: day, timeZone: toronto).adding(days: $0) }
        #expect(activity.map(\.loggedDay) == expectedDays)
        #expect(activity.map(\.activeKilocalories) == [300, 450, 120])
        #expect(activity.allSatisfy { $0.timeZoneIdentifier == toronto.identifier })

        let state = try HealthSyncState.current(in: fresh())
        #expect(state.lastSyncDate == clock)
        #expect(state.anchor(for: HealthAnchoredType.bodyMass.rawValue) != nil)

        // A second pass finds nothing new. The app's own sample, returned by
        // the anchored query, is not imported as a duplicate.
        let again = await engine.run()
        #expect(again.succeeded, "\(String(describing: again.error))")
        #expect(again.weightsImported == 0)
        #expect(again.weightsWritten == 0)
        #expect(again.activityDaysUpdated == 0)
        #expect(try weights().count == 3)
        #expect(try fresh().fetchCount(FetchDescriptor<DailyActivity>()) == 3)
    }

    @Test func incrementalRunImportsOnlyNewSamplesAndAppliesHealthDeletions() async throws {
        let health = FakeHealthGateway(authorized: true)
        let removed = await health.addExternalWeight(kilograms: 82, date: day.addingTimeInterval(-86_400), sourceName: "Smart Scale")
        let kept = await health.addExternalWeight(kilograms: 81.5, date: day.addingTimeInterval(-3600), sourceName: "Smart Scale")
        await health.setActiveEnergy([DailyEnergy(date: startOfDay(0), kilocalories: 100)])
        let engine = makeEngine(health)
        #expect(await engine.run().weightsImported == 2)

        let added = await health.addExternalWeight(kilograms: 81, date: day, sourceName: "Smart Scale")
        await health.deleteSample(removed)
        await health.setActiveEnergy([DailyEnergy(date: startOfDay(0), kilocalories: 350)])

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsImported == 1)
        #expect(result.weightsRemoved == 1)
        #expect(result.activityDaysUpdated == 1)
        #expect(try weights().compactMap(\.healthSampleUUID) == [kept, added])
        let today = try DailyActivityStore.activity(for: LoggedDay(date: day, timeZone: toronto), in: fresh())
        #expect(today?.activeKilocalories == 350)
        #expect(try fresh().fetchCount(FetchDescriptor<DailyActivity>()) == 1)
    }

    @Test func appEditsRewriteAtAHigherVersionAndDeletionsReachHealth() async throws {
        let health = FakeHealthGateway(authorized: true)
        let ids = try logWeights([80, 79])
        let foodID = try logFood()
        let engine = makeEngine(health)
        #expect(await engine.run().weightsWritten == 2)
        #expect(await health.foods.count == 1)

        // Edit one weight, delete the other and the food entry.
        let context = fresh()
        let entries = try context.fetch(FetchDescriptor<WeightEntry>())
        let edited = try #require(entries.first { $0.syncID == ids[0] })
        try edited.update(kilograms: 78.5)
        try HealthRecords.delete(try #require(entries.first { $0.syncID == ids[1] }), in: context)
        let entry = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first { $0.syncID == foodID })
        HealthRecords.delete(entry, in: context)
        try context.save()

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsWritten == 1)
        #expect(result.healthDeletions == 2)
        #expect(result.weightsImported == 0)

        let samples = await health.weights
        #expect(samples.count == 1)
        #expect(samples.first?.syncIdentifier == HealthSyncIdentifier.make(kind: .weight, id: ids[0]))
        #expect(samples.first?.syncVersion == 2)
        #expect(samples.first?.value == 78.5)
        #expect(await health.foods.isEmpty)

        let stored = try weights()
        #expect(stored.map(\.syncID) == [ids[0]])
        #expect(try writtenVersion(HealthSyncIdentifier.make(kind: .weight, id: ids[0])) == 2)
        // Deleted records' written versions are forgotten with their samples.
        #expect(try writtenVersion(HealthSyncIdentifier.make(kind: .weight, id: ids[1])) == nil)
        #expect(try writtenVersion(HealthSyncIdentifier.make(kind: .food, id: foodID)) == nil)
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 0)
    }

    @Test func anAppWeightDeletedInHealthIsDeletedInTheApp() async throws {
        let health = FakeHealthGateway(authorized: true)
        let ids = try logWeights([80, 79])
        let engine = makeEngine(health)
        #expect(await engine.run().weightsWritten == 2)

        // The user deletes the first weight's sample in the Health app.
        let identifier = HealthSyncIdentifier.make(kind: .weight, id: ids[0])
        let written = await health.weights
        let sample = try #require(written.first(where: { $0.syncIdentifier == identifier }))
        await health.deleteSample(sample.uuid)

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsRemoved == 1)
        #expect(result.weightsWritten == 0)
        #expect(try weights().map(\.syncID) == [ids[1]])
        // The sample is already gone: no tombstone, nothing else deleted.
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 0)
        #expect(await health.weights.count == 1)
        #expect(try writtenVersion(identifier) == nil)
    }

    // The undo scenarios below edit like the app's UI: through
    // `ModelContext.edit(undoManager:_:)`, which saves and records the undo.
    // Tests have no run loop to close event groups, so they group by hand.

    /// A UI-like context and a manually grouped undo manager.
    private func uiContext() -> (context: ModelContext, undoManager: UndoManager) {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        return (fresh(), undoManager)
    }

    private func edit(_ context: ModelContext, _ undoManager: UndoManager, _ body: () throws -> Void) rethrows {
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        try context.edit(undoManager: undoManager, body)
    }

    @Test func undoingAnEditThatReachedHealthWritesTheRestoredValueAboveIt() async throws {
        let health = FakeHealthGateway(authorized: true)
        let engine = makeEngine(health)
        let (ui, undoManager) = uiContext()

        let weight = WeightEntry(timestamp: day, kilograms: 80)
        edit(ui, undoManager) { ui.insert(weight) }
        let identifier = weight.healthSyncIdentifier
        #expect(await engine.run().weightsWritten == 1)

        try edit(ui, undoManager) { try weight.update(kilograms: 81) }
        #expect(await engine.run().weightsWritten == 1)
        let edited = await health.weights
        #expect(edited.map(\.value) == [81])
        #expect(edited.compactMap(\.syncVersion) == [2])

        // The undo restores 80 at version 1. The written version is
        // device-local, so the undo leaves it at 2.
        undoManager.undo()
        let undone = try weights()
        #expect(undone.map(\.kilograms) == [80])
        #expect(undone.map(\.healthSyncVersion) == [1])
        #expect(try writtenVersion(identifier) == 2)

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsWritten == 1)
        // The replaced version-2 sample comes back as a deletion below the
        // written version, which must not delete the entry.
        #expect(result.weightsRemoved == 0)
        let samples = await health.weights
        #expect(samples.count == 1)
        #expect(samples.first?.syncIdentifier == identifier)
        #expect(samples.first?.syncVersion == 3)
        #expect(samples.first?.value == 80)
        let stored = try weights()
        #expect(stored.count == 1)
        #expect(stored.first?.kilograms == 80)
        #expect(stored.first?.healthSyncVersion == 3)
        #expect(try writtenVersion(identifier) == 3)

        // Health is current again: the next pass writes nothing.
        #expect(await engine.run().weightsWritten == 0)
    }

    @Test func undoingADeletionThatReachedHealthWritesTheWeightAgain() async throws {
        let health = FakeHealthGateway(authorized: true)
        let engine = makeEngine(health)
        let (ui, undoManager) = uiContext()

        let weight = WeightEntry(timestamp: day, kilograms: 80)
        edit(ui, undoManager) { ui.insert(weight) }
        let identifier = weight.healthSyncIdentifier
        #expect(await engine.run().weightsWritten == 1)

        try edit(ui, undoManager) { try HealthRecords.delete(weight, in: ui) }
        let deletion = await engine.run()
        #expect(deletion.succeeded, "\(String(describing: deletion.error))")
        #expect(deletion.healthDeletions == 1)
        #expect(await health.weights.isEmpty)
        #expect(try writtenVersion(identifier) == nil)

        // The undo restores the weight. The pass already applied and removed
        // its tombstone, so there's nothing left to remove. With no written
        // version the weight reads as never written.
        undoManager.undo()

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsWritten == 1)
        #expect(result.healthDeletions == 0)
        #expect(result.weightsRemoved == 0)
        let samples = await health.weights
        #expect(samples.count == 1)
        #expect(samples.first?.syncIdentifier == identifier)
        #expect(samples.first?.value == 80)
        let stored = try weights()
        #expect(stored.map(\.healthSyncIdentifier) == [identifier])
        #expect(try writtenVersion(identifier) == stored.first?.healthSyncVersion)
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 0)

        // Redo deletes it again, from Health too.
        undoManager.redo()
        let redone = await engine.run()
        #expect(redone.healthDeletions == 1)
        #expect(await health.weights.isEmpty)
        #expect(try weights().isEmpty)
    }

    /// A `BackupService` with its own temporary safety backup folder.
    private func backupService() -> (BackupService, URL) {
        let directory = FileManager.default.temporaryDirectory.appending(path: "FreshStartSyncTests-\(UUID().uuidString)")
        return (BackupService(modelContainer: container, safetyBackups: SafetyBackupStore(directory: directory), appVersion: nil), directory)
    }

    /// Fresh Start that removes Health samples deletes what the app wrote,
    /// and Restore Previous Data writes it back, whether or not a pass
    /// applied the tombstones in between.
    @Test(arguments: [true, false])
    func freshStartRemovingHealthSamplesAndRestorePreviousDataWritesThemBack(syncInBetween: Bool) async throws {
        let health = FakeHealthGateway(authorized: true)
        await health.setActiveEnergy([
            DailyEnergy(date: startOfDay(-1), kilocalories: 450),
            DailyEnergy(date: startOfDay(0), kilocalories: 120),
        ])
        let engine = makeEngine(health)
        try logWeights([80])
        try logFood()
        let first = await engine.run()
        #expect(first.weightsWritten == 1)
        #expect(first.foodsWritten == 1)
        let weightID = try #require(try weights().first?.healthSyncIdentifier)
        let foodID = try #require(try fresh().fetch(FetchDescriptor<FoodEntry>()).first?.healthSyncIdentifier)

        let (service, directory) = backupService()
        defer { try? FileManager.default.removeItem(at: directory) }
        try await service.freshStart(removingHealthSamples: true)
        #expect(try fresh().fetchCount(FetchDescriptor<DailyActivity>()) == 0)

        if syncInBetween {
            let erased = await engine.run()
            #expect(erased.succeeded, "\(String(describing: erased.error))")
            #expect(erased.healthDeletions == 2)
            #expect(await health.weights.isEmpty)
            #expect(await health.foods.isEmpty)
            // The cleared last sync date makes the pass re-read Active Energy.
            #expect(try fresh().fetchCount(FetchDescriptor<DailyActivity>()) == 2)
        }

        try await service.restorePrevious()
        let restored = await engine.run()
        #expect(restored.succeeded, "\(String(describing: restored.error))")
        #expect(restored.weightsWritten == 1)
        #expect(restored.foodsWritten == 1)
        #expect(await health.weights.map(\.syncIdentifier) == [weightID])
        #expect(await health.foods.map(\.syncIdentifier) == [foodID])
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 0)
        #expect(try fresh().fetchCount(FetchDescriptor<DailyActivity>()) == 2)
    }

    /// Fresh Start that keeps Health (the default) leaves every sample the
    /// app wrote. Later passes delete, write and import nothing, even when a
    /// full re-read returns the app's own samples, and Restore Previous Data
    /// leaves Health with each sample once.
    @Test func freshStartKeepingHealthLeavesItUntouched() async throws {
        let health = FakeHealthGateway(authorized: true)
        await health.setActiveEnergy([DailyEnergy(date: startOfDay(0), kilocalories: 120)])
        let engine = makeEngine(health)
        try logWeights([80, 79.5])
        try logFood()
        #expect(await engine.run().weightsWritten == 2)
        let weightSamples = await health.weights
        let foodSamples = await health.foods
        #expect(weightSamples.count == 2)
        #expect(foodSamples.count == 1)

        let (service, directory) = backupService()
        defer { try? FileManager.default.removeItem(at: directory) }
        try await service.freshStart(removingHealthSamples: false)
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 0)

        func expectNothingChanged(_ result: SyncResult, _ comment: Comment) async {
            #expect(result.succeeded, "\(String(describing: result.error))")
            #expect(result.healthDeletions == 0, comment)
            #expect(result.weightsWritten == 0, comment)
            #expect(result.foodsWritten == 0, comment)
            #expect(result.weightsImported == 0, comment)
            #expect(result.weightsRemoved == 0, comment)
            #expect(await health.weights == weightSamples, comment)
            #expect(await health.foods == foodSamples, comment)
        }
        await expectNothingChanged(await engine.run(), "first pass")
        #expect(try weights().isEmpty)
        // Active Energy is Health's data: the cleared last sync date makes
        // the pass read it again.
        #expect(try fresh().fetchCount(FetchDescriptor<DailyActivity>()) == 1)

        // A full re-read returns the app's own samples; none is imported.
        let context = fresh()
        try HealthSyncState.current(in: context).setAnchor(nil, for: HealthAnchoredType.bodyMass.rawValue)
        try context.save()
        await expectNothingChanged(await engine.run(), "full re-read")
        #expect(try weights().isEmpty)

        // Everything comes back. The written versions were kept and Health
        // still holds those samples, so the pass writes nothing.
        try await service.restorePrevious()
        await expectNothingChanged(await engine.run(), "after Restore Previous Data")
        #expect(Set(try weights().map(\.healthSyncIdentifier)) == Set(weightSamples.compactMap(\.syncIdentifier)))
    }

    /// With Health kept, deleting one of the app's left-behind samples in
    /// Health changes nothing in the app.
    @Test func deletingALeftBehindSampleInHealthChangesNothing() async throws {
        let health = FakeHealthGateway(authorized: true)
        let engine = makeEngine(health)
        try logWeights([80])
        #expect(await engine.run().weightsWritten == 1)
        let (service, directory) = backupService()
        defer { try? FileManager.default.removeItem(at: directory) }
        try await service.freshStart(removingHealthSamples: false)
        #expect(await engine.run().succeeded)

        let sample = try #require(await health.weights.first)
        await health.deleteSample(sample.uuid)
        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsRemoved == 0)
        #expect(result.weightsImported == 0)
        #expect(try weights().isEmpty)
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 0)
    }

    @Test func aFailingDeletionKeepsItsTombstoneAndTheRestOfThePassRuns() async throws {
        let health = FakeHealthGateway(authorized: true)
        let weightIDs = try logWeights([80])
        let foodID = try logFood()
        let engine = makeEngine(health)
        #expect(await engine.run().succeeded)

        // Delete the app weight and the food entry; Health refuses the food deletion.
        let context = fresh()
        try HealthRecords.delete(try #require(try context.fetch(FetchDescriptor<WeightEntry>()).first), in: context)
        HealthRecords.delete(try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first), in: context)
        try context.save()
        let foodIdentifier = HealthSyncIdentifier.make(kind: .food, id: foodID)
        await health.failDeletions(of: [foodIdentifier])
        let scale = await health.addExternalWeight(kilograms: 81, date: day, sourceName: "Smart Scale")

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.healthDeletions == 1)
        #expect(result.failedHealthDeletions.count == 1)
        #expect(result.failedHealthDeletions.first is FakeHealthGateway.SimulatedFailure)
        // Later sections still ran: the new Health weight is imported.
        #expect(result.weightsImported == 1)
        #expect(try weights().compactMap(\.healthSampleUUID) == [scale])
        let deletedIdentifier = HealthSyncIdentifier.make(kind: .weight, id: weightIDs[0])
        let samples = await health.weights
        #expect(!samples.contains(where: { $0.syncIdentifier == deletedIdentifier }))
        // The food tombstone stays for the next pass, which applies it.
        let pending = try PendingHealthDeletion.tombstones(in: fresh())
        #expect(pending == [HealthTombstone(syncIdentifier: foodIdentifier, kind: .food)])

        await health.failDeletions(of: [])
        let retried = await engine.run()
        #expect(retried.healthDeletions == 1)
        #expect(retried.failedHealthDeletions.isEmpty)
        #expect(await health.foods.isEmpty)
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 0)
    }

    @Test func lateActiveEnergyWithinThirtyDaysIsImported() async throws {
        let health = FakeHealthGateway(authorized: true)
        await health.setActiveEnergy([DailyEnergy(date: startOfDay(0), kilocalories: 100)])
        let engine = makeEngine(health)
        #expect(await engine.run().activityDaysUpdated == 1)

        // A watch syncs late: days 10 and 30 back gain data, and so does a
        // day beyond the 30-day window, which stays unread.
        await health.setActiveEnergy([
            DailyEnergy(date: startOfDay(-31), kilocalories: 500),
            DailyEnergy(date: startOfDay(-30), kilocalories: 400),
            DailyEnergy(date: startOfDay(-10), kilocalories: 300),
            DailyEnergy(date: startOfDay(0), kilocalories: 100),
        ])
        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.activityDaysUpdated == 2)
        let activity = try fresh().fetch(FetchDescriptor<DailyActivity>(sortBy: [SortDescriptor(\.day)]))
        let expectedDays = [-30, -10, 0].map { LoggedDay(date: day, timeZone: toronto).adding(days: $0) }
        #expect(activity.map(\.loggedDay) == expectedDays)
        #expect(activity.map(\.activeKilocalories) == [400, 300, 100])
    }

    @Test func aPassInterruptedAfterHealthWritesIsSafeToRerun() async throws {
        let health = FakeHealthGateway(authorized: true)
        try logWeights([80, 79.5, 79])
        try logFood()
        let engine = makeEngine(health)

        // Two weights reach Health, then the pass fails before saving.
        await health.failAfter(writes: 2)
        let interrupted = await engine.run()
        #expect(interrupted.error is FakeHealthGateway.SimulatedFailure)
        #expect(await health.weights.count == 2)
        let state = try HealthSyncState.current(in: fresh())
        #expect(state.writtenVersions.isEmpty)
        #expect(state.lastSyncDate == nil)
        #expect(state.anchor(for: HealthAnchoredType.bodyMass.rawValue) == nil)

        // The user edits a weight before the next pass.
        let context = fresh()
        try #require(try context.fetch(FetchDescriptor<WeightEntry>()).first).update(kilograms: 78)
        try context.save()

        await health.failAfter(writes: nil)
        let retried = await engine.run()
        #expect(retried.succeeded, "\(String(describing: retried.error))")

        // One sample per sync identifier, each at the entry's latest version.
        let stored = try weights()
        #expect(stored.count == 3)
        let samples = await health.weights
        #expect(samples.count == 3)
        let byIdentifier = Dictionary(grouping: samples) { $0.syncIdentifier ?? "" }
        for entry in stored {
            let matching = byIdentifier[entry.healthSyncIdentifier] ?? []
            #expect(matching.count == 1)
            #expect(matching.first?.syncVersion == entry.healthSyncVersion)
            #expect(matching.first?.value == entry.kilograms)
            #expect(try writtenVersion(entry.healthSyncIdentifier) == entry.healthSyncVersion)
        }
        #expect(await health.foods.count == 1)
        let food = try #require(try fresh().fetch(FetchDescriptor<FoodEntry>()).first)
        #expect(try writtenVersion(food.healthSyncIdentifier) == 1)
    }

    @Test func unauthorizedTypesAreSkippedWithoutFailingThePass() async throws {
        let health = FakeHealthGateway()
        await health.setDeniedShareTypes([.bodyMass, dietary(.protein)])
        try await health.requestAuthorization(toShare: HealthDataType.shareTypes, read: HealthDataType.readTypes)
        let scale = await health.addExternalWeight(kilograms: 81, date: day, sourceName: "Smart Scale")
        let ids = try logWeights([80, 79])
        let foodID = try logFood(nutrients: [.energy: 250, .protein: 10])

        // A deleted app weight leaves a tombstone the app can't apply yet.
        let context = fresh()
        let deleted = try #require(try context.fetch(FetchDescriptor<WeightEntry>()).first { $0.syncID == ids[1] })
        try HealthRecords.delete(deleted, in: context)
        try context.save()

        let result = await makeEngine(health).run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.skippedTypes.contains(.bodyMass))
        #expect(result.skippedTypes.contains(dietary(.protein)))
        #expect(!result.skippedTypes.contains(dietary(.energy)))
        #expect(result.weightsWritten == 0)
        #expect(result.healthDeletions == 0)

        // Reading still works: the scale weight is imported.
        #expect(try weights().compactMap(\.healthSampleUUID) == [scale])
        #expect(await health.weights.map(\.uuid) == [scale])
        let app = try #require(try weights().first { $0.syncID == ids[0] })
        #expect(try writtenVersion(app.healthSyncIdentifier) == nil)
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 1)

        // Food is written with the allowed nutrients only.
        let foods = await health.foods
        let food = try #require(foods.first?.food)
        #expect(food.samples.map(\.healthKitIdentifier) == ["HKQuantityTypeIdentifierDietaryEnergyConsumed"])
        let entry = try #require(try fresh().fetch(FetchDescriptor<FoodEntry>()).first { $0.syncID == foodID })
        #expect(try writtenVersion(entry.healthSyncIdentifier) == 1)
    }

    @Test func aWrittenFoodCorrelationCarriesItsNutrientsAndMetadata() async throws {
        let health = FakeHealthGateway(authorized: true)
        let mealTime = day.addingTimeInterval(4 * 3600)
        let id = try logFood(
            name: "Oat Bar",
            nutrients: [.energy: 250, .protein: 10, .sodium: 120, .totalSugars: 0, .transFat: 0.5],
            servings: 2,
            mealTime: mealTime
        )

        let result = await makeEngine(health).run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.foodsWritten == 1)

        let foods = await health.foods
        #expect(foods.count == 1)
        let written = try #require(foods.first?.food)
        let identifier = HealthSyncIdentifier.make(kind: .food, id: id)
        #expect(written.syncIdentifier == identifier)
        #expect(written.version == 1)
        #expect(written.foodName == "Oat Bar")
        #expect(written.date == mealTime)
        // Scaled to two servings, in catalogue order. Trans fat has no
        // HealthKit type and is left out; a known zero is still written.
        #expect(written.samples == [
            FoodNutrientSample(healthKitIdentifier: "HKQuantityTypeIdentifierDietaryEnergyConsumed", unit: .kilocalories, amount: 500),
            FoodNutrientSample(healthKitIdentifier: "HKQuantityTypeIdentifierDietarySodium", unit: .milligrams, amount: 240),
            FoodNutrientSample(healthKitIdentifier: "HKQuantityTypeIdentifierDietarySugar", unit: .grams, amount: 0),
            FoodNutrientSample(healthKitIdentifier: "HKQuantityTypeIdentifierDietaryProtein", unit: .grams, amount: 20),
        ])
        #expect(foods.first?.syncIdentifier == identifier)
        #expect(foods.first?.syncVersion == 1)
        #expect(foods.first?.date == mealTime)
        #expect(foods.first?.sourceName == FakeHealthGateway.appSourceName)
    }

    // MARK: Write access turned off and back on (#45)

    private func foodEntry(_ id: UUID, in context: ModelContext? = nil) throws -> FoodEntry {
        try #require(try (context ?? fresh()).fetch(FetchDescriptor<FoodEntry>()).first { $0.syncID == id })
    }

    private func leftovers() throws -> [String: Set<String>] {
        try HealthSyncState.current(in: fresh()).foodLeftovers.types
    }

    @Test func aFoodDeletedWhileANutrientIsOffLosesThatSampleWhenAccessReturns() async throws {
        let health = FakeHealthGateway(authorized: true)
        let engine = makeEngine(health)
        let id = try logFood(nutrients: [.energy: 250, .protein: 10])
        let identifier = HealthSyncIdentifier.make(kind: .food, id: id)
        let protein = try #require(Nutrient.protein.healthKitIdentifier)
        #expect(await engine.run().foodsWritten == 1)
        #expect(await health.nutrientSamples.count == 2)

        // The user turns off protein, then deletes the food. Its protein
        // sample can't be deleted yet.
        await health.setWriteAccess(.denied, for: dietary(.protein))
        let context = fresh()
        HealthRecords.delete(try foodEntry(id, in: context), in: context)
        try context.save()
        let deleted = await engine.run()
        #expect(deleted.succeeded, "\(String(describing: deleted.error))")
        #expect(deleted.healthDeletions == 1)
        #expect(await health.foods.isEmpty)
        #expect(await health.nutrientSamples.map(\.healthKitIdentifier) == [protein])
        #expect(try leftovers() == [identifier: [protein]])

        // Still off: nothing changes.
        #expect(await engine.run().healthDeletions == 0)
        #expect(await health.nutrientSamples.count == 1)

        // Back on, but HealthKit refuses the deletion once: the leftover
        // stays and the failure is reported.
        await health.setWriteAccess(.authorized, for: dietary(.protein))
        let sampleIdentifier = FoodSampleSyncIdentifier.make(correlation: identifier, healthKitIdentifier: protein)
        await health.failDeletions(of: [sampleIdentifier])
        let refused = await engine.run()
        #expect(refused.succeeded, "\(String(describing: refused.error))")
        #expect(refused.failedHealthDeletions.count == 1)
        #expect(try leftovers() == [identifier: [protein]])

        // The next pass deletes the stale sample and forgets it.
        await health.failDeletions(of: [])
        let cleaned = await engine.run()
        #expect(cleaned.healthDeletions == 1)
        #expect(cleaned.failedHealthDeletions.isEmpty)
        #expect(cleaned.foodsWritten == 0)
        #expect(await health.nutrientSamples.isEmpty)
        #expect(try leftovers().isEmpty)
    }

    @Test func aFoodEditedWhileANutrientIsOffIsRewrittenWhenAccessReturns() async throws {
        let health = FakeHealthGateway(authorized: true)
        let engine = makeEngine(health)
        let id = try logFood(nutrients: [.energy: 250, .protein: 10])
        let identifier = HealthSyncIdentifier.make(kind: .food, id: id)
        let protein = try #require(Nutrient.protein.healthKitIdentifier)
        #expect(await engine.run().foodsWritten == 1)

        // Protein is turned off and the amount doubled: Health gets the new
        // energy, and keeps the old protein value.
        await health.setWriteAccess(.denied, for: dietary(.protein))
        let entry = try foodEntry(id)
        try entry.setAmount(.servings(2, servingName: "1 bar"))
        try entry.modelContext?.save()
        #expect(await engine.run().foodsWritten == 1)
        #expect(await health.nutrientSamples.map(\.amount).sorted() == [10, 500])
        #expect(try leftovers() == [identifier: [protein]])

        // Protein is back: the stale sample is deleted and the entry is
        // rewritten above the version Health holds, with the current value.
        await health.setWriteAccess(.authorized, for: dietary(.protein))
        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.healthDeletions == 1)
        #expect(result.foodsWritten == 1)
        let samples = await health.nutrientSamples
        #expect(samples.map(\.healthKitIdentifier).sorted() == [Nutrient.energy.healthKitIdentifier!, protein].sorted())
        #expect(samples.first { $0.healthKitIdentifier == protein }?.amount == 20)
        #expect(samples.allSatisfy { $0.syncVersion == 3 })
        #expect(await health.foods.map(\.syncVersion) == [3])
        #expect(try foodEntry(id).healthSyncVersion == 3)
        #expect(try writtenVersion(identifier) == 3)
        #expect(try leftovers().isEmpty)

        // Nothing more to do.
        let next = await engine.run()
        #expect(next.foodsWritten == 0)
        #expect(next.healthDeletions == 0)
    }

    @Test func aTypeNeverAllowedLeavesNoLeftovers() async throws {
        let health = FakeHealthGateway(authorized: true, deniedShareTypes: [dietary(.protein)])
        let engine = makeEngine(health)
        let id = try logFood(nutrients: [.energy: 250, .protein: 10])
        #expect(await engine.run().foodsWritten == 1)

        let context = fresh()
        HealthRecords.delete(try foodEntry(id, in: context), in: context)
        try context.save()
        #expect(await engine.run().healthDeletions == 1)
        #expect(try leftovers().isEmpty)
        #expect(await health.nutrientSamples.isEmpty)

        // Allowing it later finds nothing to clean up.
        await health.setWriteAccess(.authorized, for: dietary(.protein))
        #expect(await engine.run().healthDeletions == 0)
    }

    // MARK: Pruning after an invalid anchor (#47)

    /// Replaces the stored weight anchor, as a restored device or an
    /// invalidated anchor leaves it.
    private func setWeightAnchor(_ anchor: Data?) throws {
        let context = fresh()
        try HealthSyncState.current(in: context).setAnchor(anchor, for: HealthAnchoredType.bodyMass.rawValue)
        try context.save()
    }

    @Test func afterAnInvalidAnchorWeightsGoneFromHealthAreRemoved() async throws {
        let health = FakeHealthGateway(authorized: true)
        let engine = makeEngine(health)
        let kept = await health.addExternalWeight(kilograms: 81, date: day.addingTimeInterval(-86_400), sourceName: "Smart Scale")
        let gone = await health.addExternalWeight(kilograms: 80.5, date: day, sourceName: "Smart Scale")
        let appWeight = try #require(try logWeights([80]).first)
        #expect(await engine.run().weightsImported == 2)

        // The anchor becomes unusable, and a weight is deleted in Health
        // meanwhile: no deletion will ever arrive for it.
        try setWeightAnchor(Data("garbage".utf8))
        await health.deleteSample(gone)

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsRemoved == 1)
        let stored = try weights()
        #expect(stored.compactMap(\.healthSampleUUID) == [kept])
        #expect(stored.contains { $0.syncID == appWeight })
        #expect(stored.count == 2)
    }

    @Test func afterAnInvalidAnchorUnreadableWeightsAreNotRemoved() async throws {
        let health = FakeHealthGateway(authorized: true)
        let engine = makeEngine(health)
        let first = await health.addExternalWeight(kilograms: 81, date: day.addingTimeInterval(-86_400), sourceName: "Smart Scale")
        let second = await health.addExternalWeight(kilograms: 80.5, date: day, sourceName: "Smart Scale")
        try logWeights([80])
        #expect(await engine.run().weightsImported == 2)

        // Weight reading is turned off: Health returns only the app's own
        // sample, which can't be told apart from every other one deleted.
        await health.setUnreadableTypes([.bodyMass])
        try setWeightAnchor(Data("garbage".utf8))
        await health.deleteSample(second)

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsRemoved == 0)
        #expect(Set(try weights().compactMap(\.healthSampleUUID)) == [first, second])
    }

    /// Two devices with iCloud on and Health's own iCloud sync off: each
    /// Health store holds only its own scale's weights. Device A imports a
    /// weight, which reaches device B through iCloud. After B's anchor
    /// becomes invalid, B prunes the weight it imported whose sample is
    /// gone, but keeps A's import, which B's Health never had.
    @Test func afterAnInvalidAnchorWeightsAnotherDeviceImportedAreKept() async throws {
        let healthA = FakeHealthGateway(authorized: true)
        let fromA = await healthA.addExternalWeight(kilograms: 82, date: day.addingTimeInterval(-172_800), sourceName: "Scale A")
        #expect(await makeEngine(healthA).run().weightsImported == 1)

        let deviceB = try HealthStoreContainer.make(.inMemory)
        let healthB = FakeHealthGateway(authorized: true)
        let engineB = HealthSyncEngine(modelContainer: deviceB, gateway: healthB, timeZone: { toronto }, now: { clock })
        let keptOnB = await healthB.addExternalWeight(kilograms: 81, date: day.addingTimeInterval(-86_400), sourceName: "Scale B")
        let goneOnB = await healthB.addExternalWeight(kilograms: 80.5, date: day, sourceName: "Scale B")
        #expect(await engineB.run().weightsImported == 2)

        // iCloud brings A's import to B, as the same row.
        let source = try #require(try weights().first { $0.healthSampleUUID == fromA })
        let contextB = ModelContext(deviceB)
        keeper.contexts.append(contextB)
        let mirrored = WeightEntry(timestamp: source.timestamp, kilograms: source.kilograms)
        mirrored.syncID = source.syncID
        mirrored.origin = .health
        mirrored.healthSampleUUID = fromA
        mirrored.healthSourceName = source.healthSourceName
        contextB.insert(mirrored)
        try contextB.save()
        #expect(await engineB.run().weightsRemoved == 0)

        // B's anchor becomes unusable, and one of B's own weights is deleted
        // in Health meanwhile.
        let stateContext = ModelContext(deviceB)
        keeper.contexts.append(stateContext)
        try HealthSyncState.current(in: stateContext).setAnchor(Data("garbage".utf8), for: HealthAnchoredType.bodyMass.rawValue)
        try stateContext.save()
        await healthB.deleteSample(goneOnB)

        let result = await engineB.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsRemoved == 1)
        let readB = ModelContext(deviceB)
        keeper.contexts.append(readB)
        let onB = try readB.fetch(FetchDescriptor<WeightEntry>())
        #expect(Set(onB.compactMap(\.healthSampleUUID)) == [fromA, keptOnB])
        #expect(try HealthSyncState.current(in: readB).importedWeightSamples == [keptOnB])
        // A keeps its import and recorded only its own.
        #expect(try weights().compactMap(\.healthSampleUUID) == [fromA])
        #expect(try HealthSyncState.current(in: fresh()).importedWeightSamples == [fromA])
    }

    /// Weights imported before the device recorded its imports have no
    /// record, so an invalid anchor never prunes them.
    @Test func afterAnInvalidAnchorWeightsWithNoImportRecordAreKept() async throws {
        let health = FakeHealthGateway(authorized: true)
        let engine = makeEngine(health)
        let kept = await health.addExternalWeight(kilograms: 81, date: day.addingTimeInterval(-86_400), sourceName: "Smart Scale")
        let gone = await health.addExternalWeight(kilograms: 80.5, date: day, sourceName: "Smart Scale")
        #expect(await engine.run().weightsImported == 2)

        // As an upgraded device's state: an anchor but no import record.
        let context = fresh()
        let state = try HealthSyncState.current(in: context)
        #expect(state.importedWeightSamples == [kept, gone])
        state.importedWeightSamples = []
        state.setAnchor(Data("garbage".utf8), for: HealthAnchoredType.bodyMass.rawValue)
        try context.save()
        await health.deleteSample(gone)

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsRemoved == 0)
        #expect(Set(try weights().compactMap(\.healthSampleUUID)) == [kept, gone])
        // The full re-read records what this device's Health holds now.
        #expect(try HealthSyncState.current(in: fresh()).importedWeightSamples == [kept])
    }

    @Test func aFirstPassWithNoAnchorRemovesNothing() async throws {
        let health = FakeHealthGateway(authorized: true)
        let engine = makeEngine(health)
        let first = await health.addExternalWeight(kilograms: 81, date: day, sourceName: "Smart Scale")
        let second = await health.addExternalWeight(kilograms: 80.5, date: day.addingTimeInterval(60), sourceName: "Smart Scale")
        #expect(await engine.run().weightsImported == 2)

        // A fresh device-local store (or another device that imported the
        // weight): no anchor, and Health lacks one of the samples.
        try setWeightAnchor(nil)
        await health.deleteSample(second)

        let result = await engine.run()
        #expect(result.succeeded, "\(String(describing: result.error))")
        #expect(result.weightsRemoved == 0)
        #expect(Set(try weights().compactMap(\.healthSampleUUID)) == [first, second])
    }
}

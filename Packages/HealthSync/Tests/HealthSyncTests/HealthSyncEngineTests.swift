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
        #expect(app.lastWrittenHealthVersion == 1)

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
        #expect(stored.first?.lastWrittenHealthVersion == 2)
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 0)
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
        #expect(try weights().allSatisfy { $0.lastWrittenHealthVersion == nil })
        let state = try HealthSyncState.current(in: fresh())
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
            #expect(entry.lastWrittenHealthVersion == entry.healthSyncVersion)
        }
        #expect(await health.foods.count == 1)
        #expect(try fresh().fetch(FetchDescriptor<FoodEntry>()).first?.lastWrittenHealthVersion == 1)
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
        #expect(app.lastWrittenHealthVersion == nil)
        #expect(try fresh().fetchCount(FetchDescriptor<PendingHealthDeletion>()) == 1)

        // Food is written with the allowed nutrients only.
        let foods = await health.foods
        let food = try #require(foods.first?.food)
        #expect(food.samples.map(\.healthKitIdentifier) == ["HKQuantityTypeIdentifierDietaryEnergyConsumed"])
        let entry = try #require(try fresh().fetch(FetchDescriptor<FoodEntry>()).first { $0.syncID == foodID })
        #expect(entry.lastWrittenHealthVersion == 1)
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
}

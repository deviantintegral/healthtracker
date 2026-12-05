import Foundation
import Testing
import HealthCore

private let mealTime = Date(timeIntervalSince1970: 1_800_000_000)

private func uuid(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

private func food(_ n: Int, version: Int = 1, lastWritten: Int? = nil, nutrients: NutrientValues = NutrientValues([.energy: 250])) -> AppFoodEntrySnapshot {
    AppFoodEntrySnapshot(id: uuid(n), version: version, lastWrittenVersion: lastWritten, name: "Toast \(n)", mealTime: mealTime, nutrients: nutrients)
}

struct FoodReconciliationTests {
    @Test func unmappedNutrientsAreExactlyTransFatAndAddedSugars() {
        #expect(Nutrient.allCases.filter { $0.healthKitIdentifier == nil } == [.transFat, .addedSugars])
    }

    @Test func newOrEditedEntriesWriteACorrelationWithMappedNutrientsOnly() {
        let nutrients = NutrientValues([
            .energy: 250, .totalFat: 0, .transFat: 0.5, .addedSugars: 4, .sodium: 310, .vitaminD: 2.5,
        ])
        let entry = food(1, version: 3, lastWritten: 2, nutrients: nutrients)

        let actions = FoodReconciler.reconcileOutgoing(
            entries: [food(2, version: 1, lastWritten: 1), entry, food(3, version: 2, lastWritten: 1)],
            tombstones: []
        )

        #expect(actions.count == 2)
        guard case .write(let correlation) = actions.first else {
            Issue.record("expected a write, got \(actions)")
            return
        }
        #expect(correlation.syncIdentifier == "ca.furrypaws.healthtracker.food.00000000-0000-0000-0000-000000000001")
        #expect(correlation.version == 3)
        #expect(correlation.date == mealTime)
        #expect(correlation.foodName == "Toast 1")
        // Label order; a known zero is still written; trans fat and added sugars are left out.
        #expect(correlation.samples == [
            FoodNutrientSample(healthKitIdentifier: "HKQuantityTypeIdentifierDietaryEnergyConsumed", unit: .kilocalories, amount: 250),
            FoodNutrientSample(healthKitIdentifier: "HKQuantityTypeIdentifierDietaryFatTotal", unit: .grams, amount: 0),
            FoodNutrientSample(healthKitIdentifier: "HKQuantityTypeIdentifierDietarySodium", unit: .milligrams, amount: 310),
            FoodNutrientSample(healthKitIdentifier: "HKQuantityTypeIdentifierDietaryVitaminD", unit: .micrograms, amount: 2.5),
        ])
        guard case .write(let never) = actions.last else {
            Issue.record("expected a write, got \(actions)")
            return
        }
        #expect(never.syncIdentifier == HealthSyncIdentifier.make(kind: .food, id: uuid(3)))
    }

    @Test func anEntryBehindItsWrittenVersionRewritesAboveIt() {
        // An undo restored version 1 after version 3 was written.
        let actions = FoodReconciler.reconcileOutgoing(entries: [food(1, version: 1, lastWritten: 3)], tombstones: [])
        guard case .write(let correlation) = actions.first, actions.count == 1 else {
            Issue.record("expected one write, got \(actions)")
            return
        }
        #expect(correlation.version == 4)
        #expect(correlation.syncIdentifier == HealthSyncIdentifier.make(kind: .food, id: uuid(1)))
    }

    @Test func theVersionToWriteRule() {
        #expect(HealthSyncVersion.toWrite(version: 1, lastWritten: nil) == 1)
        #expect(HealthSyncVersion.toWrite(version: 4, lastWritten: nil) == 4)
        #expect(HealthSyncVersion.toWrite(version: 3, lastWritten: 2) == 3)
        #expect(HealthSyncVersion.toWrite(version: 2, lastWritten: 2) == nil)
        #expect(HealthSyncVersion.toWrite(version: 1, lastWritten: 2) == 3)
    }

    @Test func neverWrittenEntryWritesAndTombstonesDeleteFoodOnly() {
        let removedWithMeal = HealthTombstone(syncIdentifier: HealthSyncIdentifier.make(kind: .food, id: uuid(8)), kind: .food)
        let weight = HealthTombstone(syncIdentifier: HealthSyncIdentifier.make(kind: .weight, id: uuid(9)), kind: .weight)

        let actions = FoodReconciler.reconcileOutgoing(entries: [food(1)], tombstones: [weight, removedWithMeal])

        #expect(actions.count == 2)
        if case .write(let correlation) = actions.first {
            #expect(correlation.syncIdentifier == HealthSyncIdentifier.make(kind: .food, id: uuid(1)))
        } else {
            Issue.record("expected a write first, got \(actions)")
        }
        #expect(actions.last == .deleteFromHealth(syncIdentifier: removedWithMeal.syncIdentifier))
    }
}

struct FoodLeftoverTests {
    private let energy = "HKQuantityTypeIdentifierDietaryEnergyConsumed"
    private let protein = "HKQuantityTypeIdentifierDietaryProtein"
    private let sodium = "HKQuantityTypeIdentifierDietarySodium"

    @Test func onlyTypesAllowedBeforeAndDeniedNowAreRevoked() {
        // Sodium was never allowed: it has no samples to leave behind.
        let remembered = FoodReconciler.rememberedTypes(remembered: [], allowed: [energy, protein])
        #expect(FoodReconciler.revokedTypes(remembered: remembered, allowed: [energy]) == [protein])
        #expect(FoodReconciler.revokedTypes(remembered: remembered, allowed: [energy, protein, sodium]).isEmpty)
        // A type turned off stays remembered, so it is still revoked next pass.
        let next = FoodReconciler.rememberedTypes(remembered: remembered, allowed: [energy])
        #expect(next == [energy, protein])
        #expect(FoodReconciler.revokedTypes(remembered: next, allowed: [energy]) == [protein])
    }

    @Test func leftoversMergeAndAreDueOnlyOnceTheirTypeIsAllowedAgain() throws {
        let toast = HealthSyncIdentifier.make(kind: .food, id: uuid(1))
        let soup = HealthSyncIdentifier.make(kind: .food, id: uuid(2))
        var leftovers = FoodLeftovers()
        leftovers.record(syncIdentifier: soup, revoked: [sodium])
        leftovers.record(syncIdentifier: toast, revoked: [protein])
        leftovers.record(syncIdentifier: toast, revoked: [sodium])
        leftovers.record(syncIdentifier: toast, revoked: [])
        #expect(leftovers.types == [toast: [protein, sodium], soup: [sodium]])

        // Nothing is due while every recorded type is still off.
        #expect(leftovers.due(allowed: [energy]).isEmpty)

        // Sodium is back: its samples are due, by sync identifier then type.
        let due = leftovers.due(allowed: [energy, sodium])
        #expect(due == [
            FoodSampleDeletion(syncIdentifier: toast, healthKitIdentifier: sodium),
            FoodSampleDeletion(syncIdentifier: soup, healthKitIdentifier: sodium),
        ])
        #expect(due.first?.sampleSyncIdentifier == toast + "/" + sodium)

        // Applied deletions are forgotten; the rest stay for a later pass.
        for deletion in due { leftovers.remove(deletion) }
        #expect(leftovers.types == [toast: [protein]])
        leftovers.remove(FoodSampleDeletion(syncIdentifier: toast, healthKitIdentifier: protein))
        #expect(leftovers.isEmpty)

        // They survive the JSON they are stored as.
        leftovers.record(syncIdentifier: toast, revoked: [protein, sodium])
        let decoded = try JSONDecoder().decode(FoodLeftovers.self, from: JSONEncoder().encode(leftovers))
        #expect(decoded == leftovers)
    }

    @Test func aRewriteAfterADeletedLeftoverGoesAboveHealthsVersion() {
        // Health holds version 2: write 3.
        #expect(HealthSyncVersion.forcingRewrite(version: 2, lastWritten: 2) == 3)
        // Already due to be written (edited, never written, or undone): unchanged.
        #expect(HealthSyncVersion.forcingRewrite(version: 3, lastWritten: 2) == 3)
        #expect(HealthSyncVersion.forcingRewrite(version: 1, lastWritten: nil) == 1)
        #expect(HealthSyncVersion.forcingRewrite(version: 1, lastWritten: 2) == 1)
    }
}

struct ActivityReconciliationTests {
    @Test func dailyStatisticsUpsertOnePerDayAcrossDSTTransitions() throws {
        let toronto = try #require(TimeZone(identifier: "America/Toronto"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = toronto
        func start(_ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day))!
        }
        // Buckets start at local midnight; spring-forward and fall-back days are 23 and 25 hours long.
        #expect(start(3, 9).timeIntervalSince(start(3, 8)) == 23 * 3600)
        #expect(start(11, 2).timeIntervalSince(start(11, 1)) == 25 * 3600)

        let upserts = ActivityReconciler.upserts(
            statistics: [
                (date: start(3, 7), kilocalories: 400),
                (date: start(3, 8), kilocalories: 410),
                (date: start(3, 9), kilocalories: 420),
                (date: start(11, 1), kilocalories: 500),
                (date: start(11, 2), kilocalories: 510),
            ],
            timeZone: toronto
        )

        #expect(upserts == [
            ActivityUpsert(day: LoggedDay(year: 2026, month: 3, day: 7), timeZoneIdentifier: "America/Toronto", kilocalories: 400),
            ActivityUpsert(day: LoggedDay(year: 2026, month: 3, day: 8), timeZoneIdentifier: "America/Toronto", kilocalories: 410),
            ActivityUpsert(day: LoggedDay(year: 2026, month: 3, day: 9), timeZoneIdentifier: "America/Toronto", kilocalories: 420),
            ActivityUpsert(day: LoggedDay(year: 2026, month: 11, day: 1), timeZoneIdentifier: "America/Toronto", kilocalories: 500),
            ActivityUpsert(day: LoggedDay(year: 2026, month: 11, day: 2), timeZoneIdentifier: "America/Toronto", kilocalories: 510),
        ])
    }
}

import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct BackupTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    private let nov2 = LoggedDay(year: 2026, month: 11, day: 2)
    private let exportedAt = Date(timeIntervalSince1970: 1_796_000_000)

    private func newContext() throws -> ModelContext {
        ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    private func count<M: PersistentModel>(_ type: M.Type, in context: ModelContext) throws -> Int {
        try context.fetchCount(FetchDescriptor<M>())
    }

    /// A few days of varied data, including a food deleted after logging,
    /// a Health-origin weight, two time zones and per-day records.
    private func seed(_ context: ModelContext) throws {
        let oats = Food(
            name: "Large Flake Oats", brand: "Quaker", notes: "Cook with water",
            labelBasis: .serving(ServingSize(name: "1/2 cup", grams: 40)),
            servingSizes: [ServingSize(name: "1 cup", grams: 80)],
            nutrients: NutrientValues([.energy: 150, .protein: 5, .sodium: 0])
        )
        let milk = Food(name: "Milk, 2%", labelBasis: .per100Milliliters, nutrients: NutrientValues([.energy: 50, .calcium: 120]))
        let gone = Food(name: "Seasonal Muffin", labelBasis: .serving(ServingSize(name: "1 muffin")), nutrients: NutrientValues([.energy: 380]))
        oats.thumbnailData = Data((0..<2_000).map { UInt8($0 % 251) })
        for food in [oats, milk, gone] { context.insert(food) }

        let breakfast = Meal(timestamp: date("2026-11-02T12:30:00Z"), timeZone: toronto, mealType: .breakfast, note: "Before the run")
        let lateSnack = Meal(timestamp: date("2026-11-02T14:30:00Z"), timeZone: tokyo)
        context.insert(breakfast)
        context.insert(lateSnack)
        let logged: [(Food, EntryAmount, Meal)] = [
            (oats, .servings(1.5, servingName: "1/2 cup"), breakfast),
            (milk, .milliliters(250), breakfast),
            (gone, .servings(1, servingName: "1 muffin"), lateSnack),
        ]
        for (index, (food, amount, meal)) in logged.enumerated() {
            let entry = try FoodEntry.make(food: food, amount: amount)
            entry.createdAt = meal.timestamp.addingTimeInterval(Double(index) + 0.123)
            context.insert(entry)
            entry.meal = meal
        }
        try breakfast.sortedEntries[0].setAmount(.servings(2, servingName: "1/2 cup"))
        context.delete(gone)

        let morning = WeightEntry(timestamp: date("2026-11-02T11:45:00Z"), kilograms: 72.4, note: "Morning")
        context.insert(morning)
        try morning.update(kilograms: 72.3)
        try WeightEntry.upsertFromHealth(sampleUUID: UUID(), date: date("2026-11-03T11:40:00Z"), kilograms: 72.1, sourceName: "Smart Scale", in: context)

        try CalorieGoal.set(kilocalories: 2100, from: nov2.adding(days: -30), timeZone: toronto, in: context)
        try CalorieGoal.set(kilocalories: 1950, from: nov2.adding(days: -1), timeZone: toronto, in: context)
        try DailyActivityStore.upsert(day: nov2, timeZone: toronto, activeKilocalories: 412.5, in: context)
        try DailyActivityStore.upsert(day: nov2.adding(days: 1), timeZone: toronto, activeKilocalories: 230, in: context)

        let state = try HealthSyncState.current(in: context)
        state.setAnchor(Data([1, 2, 3]), for: "HKQuantityTypeIdentifierBodyMass")
        state.setWrittenVersion(1, for: morning.healthSyncIdentifier)
        try context.save()
    }

    private func summaries(_ context: ModelContext) throws -> [DaySummary] {
        try (-1...2).map { try DaySummary.load(day: nov2.adding(days: $0), in: context) }
    }

    @Test func exportRestoreAndExportAgainGiveIdenticalDataAndDays() throws {
        let original = try newContext()
        try seed(original)
        let backup = try BackupExporter.backup(from: original, exportedAt: exportedAt, appVersion: "0.1.0")
        #expect(backup.summary == HealthBackup.Summary(
            exportedAt: exportedAt, appVersion: "0.1.0", foods: 2, meals: 2, foodEntries: 3, weights: 2, calorieGoals: 2, activityDays: 2
        ))
        // The deleted food's entry keeps its snapshot but links to nothing.
        let entries = backup.meals.flatMap { $0.entries ?? [] }
        #expect(entries.map(\.foodID) == ["food-1", "food-2", nil])
        #expect(entries.first?.healthSyncVersion == 2)
        #expect(backup.foods.first?.thumbnail?.count == 2_000)

        // Through the file format, as a real restore is.
        let decoded = try HealthBackupCodec.decode(try HealthBackupCodec.encode(backup)).backup
        let restored = try newContext()
        try BackupRestorer.replaceAll(with: decoded, in: restored)

        #expect(try BackupExporter.backup(from: restored, exportedAt: exportedAt, appVersion: "0.1.0") == decoded)
        #expect(try summaries(restored) == summaries(original))
        // Health identity survives, so Health replaces rather than duplicates.
        let originalWeights = try original.fetch(WeightEntry.newestFirst)
        let restoredWeights = try restored.fetch(WeightEntry.newestFirst)
        #expect(restoredWeights.map(\.healthSyncIdentifier) == originalWeights.map(\.healthSyncIdentifier))
        #expect(restoredWeights.map(\.origin) == [.health, .app])
        #expect(restoredWeights.first?.healthSampleUUID == originalWeights.first?.healthSampleUUID)
        // Nothing was removed from an empty store, so nothing is tombstoned.
        #expect(try count(PendingHealthDeletion.self, in: restored) == 0)
    }

    @Test func restoreReplacesEverythingTombstonesRemovedAppRecordsAndResetsAnchors() throws {
        let context = try newContext()
        try seed(context)
        let keptWeight = try context.fetch(WeightEntry.newestFirst).first { $0.origin == .app }!
        let removedEntryIDs = try context.fetch(FetchDescriptor<FoodEntry>()).map(\.healthSyncIdentifier)

        // A backup that holds only the app weight, at an older version.
        var weight = try BackupExporter.backup(from: context).weights.first { $0.origin == "app" }!
        weight.healthSyncVersion = 1
        weight.kilograms = 74
        let backup = HealthBackup(
            foods: [HealthBackup.Food(id: "a", name: "Apple", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 52]))],
            weights: [weight]
        )
        let summary = try BackupRestorer.replaceAll(with: backup, in: context)

        #expect(summary.foods == 1)
        #expect(try context.fetch(FetchDescriptor<Food>()).map(\.name) == ["Apple"])
        #expect(try count(Meal.self, in: context) == 0)
        #expect(try count(FoodEntry.self, in: context) == 0)
        #expect(try count(CalorieGoal.self, in: context) == 0)
        #expect(try count(DailyActivity.self, in: context) == 0)
        let weights = try context.fetch(WeightEntry.newestFirst)
        #expect(weights.map(\.kilograms) == [74])
        #expect(weights.first?.syncID == keptWeight.syncID)

        // Removed food entries leave tombstones; the restored weight and the
        // Health-origin weight (not the app's sample) don't.
        let tombstones = try PendingHealthDeletion.all(in: context).map(\.syncIdentifier)
        #expect(Set(tombstones) == Set(removedEntryIDs))

        // Anchors reset; written versions kept, so the older restored
        // version is rewritten above what Health holds.
        let state = try HealthSyncState.current(in: context)
        #expect(state.anchor(for: "HKQuantityTypeIdentifierBodyMass") == nil)
        #expect(state.writtenVersion(for: weights[0].healthSyncIdentifier) == 1)
    }

    @Test func aFailedRestoreLeavesTheStoreUntouched() throws {
        struct SaveFailed: Error {}
        let context = try newContext()
        try seed(context)
        let before = try BackupExporter.backup(from: context, exportedAt: exportedAt)

        #expect(throws: SaveFailed.self) {
            try BackupRestorer.replaceAll(with: HealthBackup(), in: context, beforeSave: { throw SaveFailed() })
        }
        #expect(try BackupExporter.backup(from: context, exportedAt: exportedAt) == before)
        #expect(try count(PendingHealthDeletion.self, in: context) == 0)
        #expect(try HealthSyncState.current(in: context).anchor(for: "HKQuantityTypeIdentifierBodyMass") != nil)
    }

    @Test func everyRestoreTakesASafetyBackupThatRestorePreviousDataBringsBack() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let context = ModelContext(container)
        try seed(context)
        // At the file's millisecond precision, as the safety backup stores it.
        let seeded = try HealthBackupCodec.decode(HealthBackupCodec.encode(BackupExporter.backup(from: context, exportedAt: exportedAt))).backup

        let directory = FileManager.default.temporaryDirectory.appending(path: "SafetyBackupTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let safety = SafetyBackupStore(directory: directory)
        #expect(safety.latest() == nil)
        let service = BackupService(modelContainer: container, safetyBackups: safety, appVersion: "0.1.0")
        await #expect(throws: BackupServiceError.noSafetyBackup) { try await service.restorePrevious() }

        let replacement = HealthBackup(weights: [HealthBackup.Weight(timestamp: date("2026-11-04T12:00:00Z"), kilograms: 70)])
        try await service.restore(replacement)
        #expect(try count(WeightEntry.self, in: ModelContext(container)) == 1)

        // The safety backup holds the data from before the restore.
        let latest = try #require(safety.latest())
        var saved = latest.backup
        saved.exportedAt = exportedAt
        saved.appVersion = nil
        #expect(saved == seeded)

        // Restore Previous Data brings it back, after taking its own safety
        // backup (of the replacement), so it can be reversed too.
        try await service.restorePrevious()
        #expect(try BackupExporter.backup(from: ModelContext(container), exportedAt: exportedAt) == seeded)
        #expect(safety.latest()?.backup.weights.map(\.kilograms) == [70])
    }

    @Test func restoreRefusesToRunWithoutASafetyBackup() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        try seed(ModelContext(container))
        // A file where the directory should be, so the write fails.
        let blocker = FileManager.default.temporaryDirectory.appending(path: "SafetyBackupBlocker-\(UUID().uuidString)")
        try Data().write(to: blocker)
        defer { try? FileManager.default.removeItem(at: blocker) }
        let service = BackupService(modelContainer: container, safetyBackups: SafetyBackupStore(directory: blocker), appVersion: nil)

        await #expect(throws: BackupServiceError.safetyBackupFailed) { try await service.restore(HealthBackup()) }
        #expect(try count(Meal.self, in: ModelContext(container)) == 2)
    }

    /// Every stored attribute and relationship of every model must be in
    /// the backup, or listed here as deliberately left out. When this fails
    /// after a schema change, map the new field in `BackupExporter`,
    /// `BackupRestorer` and `HealthBackup` (as an optional field; see
    /// docs/backup-format.md), then add it here.
    @Test func theBackupCoversEveryStoredProperty() {
        let mapped: [String: Set<String>] = [
            "Food": ["name", "brand", "notes", "labelBasisData", "servingSizesData", "nutrientsData", "createdAt", "modifiedAt", "thumbnailData", "entries"],
            "Meal": ["timestamp", "timeZoneIdentifier", "mealTypeRaw", "note", "entries"],
            "FoodEntry": [
                "amountData", "name", "brand", "basisData", "servingSizesData", "labelNutrientsData", "createdAt",
                "syncID", "healthSyncVersion", "food", "meal",
            ],
            "WeightEntry": ["timestamp", "kilograms", "note", "syncID", "healthSyncVersion", "originRaw", "healthSourceName", "healthSampleUUID"],
            "CalorieGoal": ["effectiveFrom", "timeZoneIdentifier", "kilocalories", "createdAt"],
            "DailyActivity": ["day", "timeZoneIdentifier", "activeKilocalories", "updatedAt"],
        ]
        // Health sync bookkeeping, not user data: tombstones are consumed by
        // the next sync, and sync state is device-local.
        let excluded: Set<String> = ["PendingHealthDeletion", "HealthSyncState"]

        let entities = HealthStoreContainer.schema.entities
        #expect(Set(entities.map(\.name)) == Set(mapped.keys).union(excluded))
        for entity in entities where !excluded.contains(entity.name) {
            let stored = Set(entity.attributes.map(\.name)).union(entity.relationships.map(\.name))
            #expect(stored == mapped[entity.name], "\(entity.name): unmapped \(stored.subtracting(mapped[entity.name] ?? []).sorted())")
        }
    }
}

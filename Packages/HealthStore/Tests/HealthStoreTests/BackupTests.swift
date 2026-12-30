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
        oats.panelPhotoData = Data((0..<3_000).map { UInt8($0 % 241) })
        oats.isFavorite = true
        // A copy of a bundled reference food.
        milk.referenceID = "cnf:61"
        // Saved from a barcode scan.
        oats.barcode = "00055577102145"
        for food in [oats, milk, gone] { context.insert(food) }

        // A correction waiting for review, and a draft still waiting to be
        // read on another device.
        let correction = PendingScan.queue(
            deviceID: "iphone", barcode: GTIN("055577102145"), food: oats, frontPhotoData: nil, panelPhotoData: Data([1, 2, 3]), in: context
        )
        correction.createdAt = date("2026-11-02T12:00:00Z")
        correction.finish(with: .draft(LabelDraft(
            label: NormalizedLabel(name: "Large Flake Oats", basis: .serving(ServingSize(name: "1/2 cup", grams: 40)), nutrients: NutrientValues([.energy: 160])),
            flags: [LabelFlag(field: .brand, reason: .modelUncertain)]
        )))
        correction.modifiedAt = date("2026-11-02T12:01:00Z")
        let draft = PendingScan.queue(deviceID: "iphone", barcode: nil, frontPhotoData: Data([4]), panelPhotoData: Data([5, 6]), in: context)
        draft.createdAt = date("2026-11-02T13:00:00Z")
        draft.modifiedAt = draft.createdAt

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
        // Backups keep milliseconds, and the summaries now carry the update time.
        for record in try context.fetch(FetchDescriptor<DailyActivity>()) {
            record.updatedAt = date("2026-11-03T12:00:00Z")
        }

        let state = try HealthSyncState.current(in: context)
        state.setAnchor(Data([1, 2, 3]), for: "HKQuantityTypeIdentifierBodyMass")
        state.setWrittenVersion(1, for: morning.healthSyncIdentifier)
        state.lastSyncDate = date("2026-11-03T12:00:00Z")
        try context.save()
    }

    private func summaries(_ context: ModelContext) throws -> [DaySummary] {
        try (-1...2).map { try DaySummary.load(day: nov2.adding(days: $0), in: context) }
    }

    /// `backup` without Health's weights, which a restore leaves to Health.
    private func appRecords(_ backup: HealthBackup) -> HealthBackup {
        backup.restorePlan.records
    }

    @Test func exportRestoreAndExportAgainGiveIdenticalDataAndDays() throws {
        let original = try newContext()
        try seed(original)
        let backup = try BackupExporter.backup(from: original, exportedAt: exportedAt, appVersion: "0.1.0")
        #expect(backup.summary == HealthBackup.Summary(
            exportedAt: exportedAt, appVersion: "0.1.0", foods: 2, meals: 2, foodEntries: 3, weights: 2, calorieGoals: 2, activityDays: 2,
            pendingScans: 2
        ))
        #expect(backup.foods.map(\.barcode) == ["00055577102145", nil])
        #expect(backup.pendingScans?.map(\.foodID) == ["food-1", nil])
        #expect(backup.pendingScans?.map(\.state) == ["ready", "waiting"])
        // The deleted food's entry keeps its snapshot but links to nothing.
        let entries = backup.meals.flatMap { $0.entries ?? [] }
        #expect(entries.map(\.foodID) == ["food-1", "food-2", nil])
        #expect(entries.first?.healthSyncVersion == 2)
        #expect(backup.foods.first?.thumbnail?.count == 2_000)
        #expect(backup.foods.map { $0.panelPhoto?.count } == [3_000, nil])
        #expect(backup.foods.map(\.isFavorite) == [true, false])
        #expect(backup.foods.map(\.referenceID) == [nil, "cnf:61"])

        // Through the file format, as a real restore is, into a new store.
        let archive = try HealthBackupCodec.encode(backup)
        // The panel is its own photo in the archive, named after the food.
        #expect(try ZipArchive.read(archive)["photos/food-1-panel.jpg"] == backup.foods.first?.panelPhoto)
        let decoded = try HealthBackupCodec.decode(archive).backup
        let restored = try newContext()
        let summary = try BackupRestorer.replaceAll(with: decoded, in: restored)
        #expect(try restored.fetch(Food.byName).map { $0.panelPhotoData?.count } == [3_000, nil])

        // Everything but Health's weight, which Health sync brings back.
        #expect(summary.weights == 1)
        #expect(try BackupExporter.backup(from: restored, exportedAt: exportedAt, appVersion: "0.1.0") == appRecords(decoded))
        #expect(try summaries(restored) == summaries(original))
        // The reference copy is still one, so using that reference food
        // again reuses it.
        #expect(try restored.fetch(Food.byName).map(\.referenceID) == [nil, "cnf:61"])
        // The correction checks the restored food, with its photo and result.
        let scans = try restored.fetch(PendingScan.newestFirst)
        #expect(scans.map(\.isCorrection) == [false, true])
        #expect(scans.last?.food?.name == "Large Flake Oats")
        #expect(scans.last?.panelPhotoData == Data([1, 2, 3]))
        #expect(scans.last?.draft?.label.nutrients == NutrientValues([.energy: 160]))
        // Health identity survives, so Health replaces rather than duplicates.
        let originalWeight = try #require(try original.fetch(WeightEntry.newestFirst).first { $0.origin == .app })
        let restoredWeights = try restored.fetch(WeightEntry.newestFirst)
        #expect(restoredWeights.map(\.healthSyncIdentifier) == [originalWeight.healthSyncIdentifier])
        #expect(restoredWeights.map(\.origin) == [.app])
        // Nothing was removed from an empty store, so nothing is tombstoned.
        #expect(try count(PendingHealthDeletion.self, in: restored) == 0)
    }

    @Test func restoringADevicesOwnBackupChangesNothing() throws {
        let context = try newContext()
        try seed(context)
        let backup = try BackupExporter.backup(from: context, exportedAt: exportedAt)
        let days = try summaries(context)

        try BackupRestorer.replaceAll(with: backup, in: context)

        #expect(try BackupExporter.backup(from: context, exportedAt: exportedAt) == backup)
        #expect(try summaries(context) == days)
        #expect(try count(PendingHealthDeletion.self, in: context) == 0)
    }

    @Test func restoreReplacesTheAppsRecordsAndTombstonesRemovedOnes() throws {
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
        let weights = try context.fetch(WeightEntry.newestFirst)
        #expect(weights.map(\.kilograms) == [72.1, 74])
        #expect(weights.last?.syncID == keptWeight.syncID)

        // Removed food entries leave tombstones; the restored weight and the
        // Health-origin weight (not the app's sample) don't.
        let tombstones = try PendingHealthDeletion.all(in: context).map(\.syncIdentifier)
        #expect(Set(tombstones) == Set(removedEntryIDs))

        // Written versions are kept, so the older restored version is
        // rewritten above what Health holds.
        let state = try HealthSyncState.current(in: context)
        #expect(state.writtenVersion(for: weights[1].healthSyncIdentifier) == 1)
    }

    @Test func healthDataSurvivesARestoreOnAnyDevice() throws {
        // A restore on a Mac, which doesn't sync with Health, reaches the
        // iPhone through iCloud. The iPhone's anchor is already past these
        // samples, so anything deleted here would never come back.
        let context = try newContext()
        try seed(context)
        let healthWeight = try context.fetch(WeightEntry.newestFirst).first { $0.origin == .health }!
        let sampleUUID = healthWeight.healthSampleUUID
        let anchor = try HealthSyncState.current(in: context).anchor(for: "HKQuantityTypeIdentifierBodyMass")

        // An older backup: no activity, and a Health weight since deleted in
        // Health, which must not come back as a ghost the app can't delete.
        let ghost = HealthBackup.Weight(
            syncID: UUID(), timestamp: date("2026-10-01T11:00:00Z"), kilograms: 75, origin: "health",
            healthSourceName: "Smart Scale", healthSampleUUID: UUID()
        )
        try BackupRestorer.replaceAll(with: HealthBackup(weights: [ghost]), in: context)

        let weights = try context.fetch(WeightEntry.newestFirst)
        #expect(weights.map(\.healthSampleUUID) == [sampleUUID])
        #expect(weights.map(\.origin) == [.health])
        #expect(try count(DailyActivity.self, in: context) == 2)
        // Anchors are kept, so deletions Health reports later still apply.
        let state = try HealthSyncState.current(in: context)
        #expect(state.anchor(for: "HKQuantityTypeIdentifierBodyMass") == anchor)
        // The next sync re-reads all Active Energy, not just recent days.
        #expect(state.lastSyncDate == nil)
    }

    @Test func activityFromTheBackupFillsOnlyDaysTheDeviceLacks() throws {
        let context = try newContext()
        try seed(context)
        let backup = HealthBackup(dailyActivity: [
            // Health already gave this day a value on this device; it stays.
            HealthBackup.DailyActivity(day: nov2.start(in: toronto), timeZone: toronto.identifier, activeKilocalories: 999),
            // An older day Health no longer has here comes back.
            HealthBackup.DailyActivity(day: nov2.adding(days: -60).start(in: toronto), timeZone: toronto.identifier, activeKilocalories: 321),
        ])
        try BackupRestorer.replaceAll(with: backup, in: context)

        #expect(try DailyActivityStore.activity(for: nov2, in: context)?.activeKilocalories == 412.5)
        #expect(try DailyActivityStore.activity(for: nov2.adding(days: -60), in: context)?.activeKilocalories == 321)
        #expect(try count(DailyActivity.self, in: context) == 3)
    }

    @Test func goalsAndActivityOnTheSameDaysSurviveRepeatedRestores() throws {
        // The store already has goals and activity on the backup's days, so
        // the per-day helpers find existing records while restoring.
        let context = try newContext()
        try seed(context)
        var backup = try BackupExporter.backup(from: context, exportedAt: exportedAt)
        for index in backup.calorieGoals.indices { backup.calorieGoals[index].kilocalories! += 100 }

        for _ in 0..<2 {
            try BackupRestorer.replaceAll(with: backup, in: context)
            let goals = try context.fetch(CalorieGoal.history)
            #expect(goals.map(\.kilocalories).sorted() == [2050, 2200])
            #expect(try CalorieGoal.inEffect(on: nov2, in: context)?.kilocalories == 2050)
            #expect(try count(DailyActivity.self, in: context) == 2)
            #expect(try DailyActivityStore.activity(for: nov2, in: context)?.activeKilocalories == 412.5)
        }
        // And in a fresh context, so it's what was saved.
        let reread = ModelContext(context.container)
        #expect(try reread.fetch(CalorieGoal.history).map(\.kilocalories).sorted() == [2050, 2200])
        #expect(try count(DailyActivity.self, in: reread) == 2)
    }

    @Test func unreadableRecordsAreSkippedRatherThanRestoredWithDefaults() throws {
        let context = try newContext()
        let backup = try HealthBackupCodec.decode(Data("""
        {"format": "healthtracker-backup", "formatVersion": 1, "foods": [], "meals": [],
         "weights": [
           {"timestamp": "2026-11-02T11:45:00Z", "kilograms": "heavy", "origin": "app"},
           {"timestamp": "2026-11-02T11:45:00Z", "kilograms": 72, "origin": "watch"},
           {"timestamp": "2026-11-02T11:45:00Z", "kilograms": 72},
           {"timestamp": "2026-11-03T11:45:00Z", "kilograms": 71.5, "origin": "app"}
         ],
         "calorieGoals": [{"effectiveFrom": "someday", "kilocalories": 1800}],
         "dailyActivity": [{"activeKilocalories": 100}]}
        """.utf8)).backup

        let summary = try BackupRestorer.replaceAll(with: backup, in: context)

        #expect(summary.weights == 1)
        let weights = try context.fetch(WeightEntry.newestFirst)
        #expect(weights.map(\.kilograms) == [71.5])
        #expect(weights.map(\.origin) == [.app])
        #expect(try count(CalorieGoal.self, in: context) == 0)
        #expect(try count(DailyActivity.self, in: context) == 0)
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
        #expect(try HealthSyncState.current(in: context).lastSyncDate != nil)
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

        let replacement = HealthBackup(weights: [HealthBackup.Weight(timestamp: date("2026-11-04T12:00:00Z"), kilograms: 70, origin: "app")])
        try await service.restore(replacement)
        // The app weight is replaced; Health's stays.
        #expect(try count(WeightEntry.self, in: ModelContext(container)) == 2)

        // The safety backup holds the data from before the restore.
        let latest = try #require(safety.latest())
        var saved = latest.backup
        saved.exportedAt = exportedAt
        saved.appVersion = nil
        #expect(saved == seeded)

        // Restore Previous Data brings it back, after taking its own safety
        // backup (of the replacement), so it can be reversed too.
        try await service.restorePrevious()
        // Days of Active Energy aren't replaced, so they keep their
        // full-precision dates; compare them at the file's precision.
        var restored = try BackupExporter.backup(from: ModelContext(container), exportedAt: exportedAt)
        restored.dailyActivity = try HealthBackupCodec.decode(HealthBackupCodec.encode(restored)).backup.dailyActivity
        #expect(restored == seeded)
        #expect(safety.latest()?.backup.weights.filter { $0.origin == "app" }.map(\.kilograms) == [70])
    }

    @Test func safetyCopiesFromEarlierRestoresAreKept() async throws {
        // Restoring A and then B mustn't lose the data from before A.
        let container = try HealthStoreContainer.make(.inMemory)
        try seed(ModelContext(container))
        let directory = FileManager.default.temporaryDirectory.appending(path: "SafetyBackupTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let safety = SafetyBackupStore(directory: directory, limit: 3)
        let service = BackupService(modelContainer: container, safetyBackups: safety, appVersion: nil)

        func weight(_ kilograms: Double) -> HealthBackup {
            HealthBackup(weights: [HealthBackup.Weight(timestamp: date("2026-11-04T12:00:00Z"), kilograms: kilograms, origin: "app")])
        }
        func appWeights(_ copy: DecodedHealthBackup) -> [Double] {
            copy.backup.weights.filter { $0.origin == "app" }.compactMap(\.kilograms)
        }
        try await service.restore(weight(80))
        try await service.restore(weight(81))
        // Newest first: the data before B, then the original from before A.
        #expect(safety.copies().map(appWeights) == [[80], [72.3]])

        // Only the newest `limit` copies are kept.
        try await service.restore(weight(82))
        try await service.restore(weight(83))
        #expect(safety.copies().map(appWeights) == [[82], [81], [80]])
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)).count == 3)
    }

    @Test func safetyCopiesAreArchivesAndLegacyJSONCopiesStillListRestoreAndPrune() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let context = ModelContext(container)
        try seed(context)
        let directory = FileManager.default.temporaryDirectory.appending(path: "SafetyBackupTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.path(percentEncoded: false)

        // Version 1 safety copies as earlier builds wrote them: plain JSON,
        // base64 photos.
        let food = try #require(BackupExporter.backup(from: context).foods.first)
        func legacy(_ stamp: String, kilograms: Double) throws {
            var backup = HealthBackup(weights: [HealthBackup.Weight(timestamp: date("2026-11-04T12:00:00Z"), kilograms: kilograms, origin: "app")])
            backup.formatVersion = 1
            backup.foods = [food]
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .custom { date, encoder in
                var container = encoder.singleValueContainer()
                try container.encode(date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
            }
            try encoder.encode(backup).write(to: directory.appending(path: "Safety Backup \(stamp).json"))
        }
        try legacy("2001-01-01T00-00-00.000Z", kilograms: 60)
        try legacy("2001-01-02T00-00-00.000Z", kilograms: 61)

        func appWeights(_ copy: DecodedHealthBackup) -> [Double] {
            copy.backup.weights.filter { $0.origin == "app" }.compactMap(\.kilograms)
        }
        let safety = SafetyBackupStore(directory: directory, limit: 5)
        #expect(safety.copies().map(appWeights) == [[61], [60]])
        #expect(safety.copies().map(\.formatVersion) == [1, 1])
        #expect(safety.latest()?.backup.foods.first?.thumbnail?.count == 2_000)

        // Restore Previous Data reads a legacy copy; the safety copy it
        // takes first is an archive that sorts after the legacy ones.
        let service = BackupService(modelContainer: container, safetyBackups: safety, appVersion: nil)
        try await service.restorePrevious()
        #expect(try ModelContext(container).fetch(WeightEntry.newestFirst).filter { $0.origin == .app }.map(\.kilograms) == [61])
        #expect(try FileManager.default.contentsOfDirectory(atPath: path).filter { $0.hasSuffix(".htbackup") }.count == 1)
        let newest = try #require(safety.latest())
        #expect(newest.formatVersion == HealthBackup.currentFormatVersion)
        // Photos survive the archive.
        #expect(newest.backup.foods.first?.thumbnail?.count == 2_000)
        #expect(newest.backup.pendingScans?.contains { $0.panelPhoto == Data([1, 2, 3]) } == true)

        // Mixed, they prune together to the newest `limit`.
        let small = SafetyBackupStore(directory: directory, limit: 2)
        try await BackupService(modelContainer: container, safetyBackups: small, appVersion: nil).restore(HealthBackup())
        let kept = try FileManager.default.contentsOfDirectory(atPath: path)
        #expect(kept.count == 2)
        #expect(kept.allSatisfy { $0.hasSuffix(".htbackup") })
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

    // MARK: Fresh Start

    /// Both modes: `removingHealthSamples` true (tombstones) and false (keep
    /// Health, the default the UI offers).
    @Test(arguments: [true, false])
    func freshStartErasesTheAppsDataAndKeepsHealths(removingHealthSamples: Bool) throws {
        let context = try newContext()
        try seed(context)
        // A tombstone from an earlier delete, not yet applied, and dietary
        // samples left in Health while their type was turned off.
        context.insert(PendingHealthDeletion(syncIdentifier: "earlier-delete", kind: .food))
        let leftovers = FoodLeftovers(types: ["earlier-food": ["HKQuantityTypeIdentifierDietaryProtein"]])
        let allowed: Set<String> = ["HKQuantityTypeIdentifierDietaryEnergyConsumed", "HKQuantityTypeIdentifierDietaryProtein"]
        try HealthSyncState.current(in: context).foodLeftovers = leftovers
        try HealthSyncState.current(in: context).allowedDietaryTypes = allowed
        try context.save()
        let healthWeight = try #require(try context.fetch(WeightEntry.newestFirst).first { $0.origin == .health })
        let sampleUUID = healthWeight.healthSampleUUID
        let removedIDs = try context.fetch(FetchDescriptor<WeightEntry>()).filter { $0.origin == .app }.map(\.healthSyncIdentifier)
            + context.fetch(FetchDescriptor<FoodEntry>()).map(\.healthSyncIdentifier)
        let state = try HealthSyncState.current(in: context)
        let anchor = state.anchor(for: "HKQuantityTypeIdentifierBodyMass")
        let writtenID = removedIDs[0]
        let writtenVersion = try #require(state.writtenVersion(for: writtenID))

        try BackupRestorer.eraseAll(removingHealthSamples: removingHealthSamples, in: context)

        // Read back in a new context, so it's what was saved.
        let reread = ModelContext(context.container)
        #expect(try count(Food.self, in: reread) == 0)
        #expect(try count(RecipeIngredient.self, in: reread) == 0)
        #expect(try count(Meal.self, in: reread) == 0)
        #expect(try count(FoodEntry.self, in: reread) == 0)
        #expect(try count(CalorieGoal.self, in: reread) == 0)
        #expect(try count(DailyActivity.self, in: reread) == 0)
        // Health's weight stays; it leaves only when Health deletes it.
        let weights = try reread.fetch(WeightEntry.newestFirst)
        #expect(weights.map(\.healthSampleUUID) == [sampleUUID])
        // Removing Health samples tombstones each removed app weight and
        // food entry; keeping them adds none. The earlier tombstone stays.
        let tombstones = Set(try PendingHealthDeletion.all(in: reread).map(\.syncIdentifier))
        #expect(tombstones == Set(["earlier-delete"] + (removingHealthSamples ? removedIDs : [])))
        // Anchors and written versions stay; the next sync re-reads Active
        // Energy from the start.
        let after = try HealthSyncState.current(in: reread)
        #expect(after.anchor(for: "HKQuantityTypeIdentifierBodyMass") == anchor)
        #expect(after.writtenVersion(for: writtenID) == writtenVersion)
        #expect(after.lastSyncDate == nil)
        // Leftovers point at samples still in Health, so they stay for the
        // engine to clean up, as do the types this device may write.
        #expect(after.foodLeftovers == leftovers)
        #expect(after.allowedDietaryTypes == allowed)
    }

    @Test func aFailedFreshStartLeavesTheStoreUntouched() throws {
        struct SaveFailed: Error {}
        let context = try newContext()
        try seed(context)
        let before = try BackupExporter.backup(from: context, exportedAt: exportedAt)

        #expect(throws: SaveFailed.self) {
            try BackupRestorer.eraseAll(removingHealthSamples: true, in: context, beforeSave: { throw SaveFailed() })
        }
        #expect(try BackupExporter.backup(from: context, exportedAt: exportedAt) == before)
        #expect(try count(PendingHealthDeletion.self, in: context) == 0)
        #expect(try HealthSyncState.current(in: context).lastSyncDate != nil)
    }

    @Test(arguments: [true, false])
    func freshStartTakesASafetyBackupThatRestorePreviousDataBringsBack(removingHealthSamples: Bool) async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        try seed(ModelContext(container))
        // At the file's millisecond precision, as the safety backup stores it.
        let seeded = try HealthBackupCodec.decode(HealthBackupCodec.encode(
            BackupExporter.backup(from: ModelContext(container), exportedAt: exportedAt)
        )).backup
        let directory = FileManager.default.temporaryDirectory.appending(path: "SafetyBackupTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let safety = SafetyBackupStore(directory: directory)
        let service = BackupService(modelContainer: container, safetyBackups: safety, appVersion: "0.1.0")

        try await service.freshStart(removingHealthSamples: removingHealthSamples)
        #expect(try count(Meal.self, in: ModelContext(container)) == 0)
        #expect(try count(DailyActivity.self, in: ModelContext(container)) == 0)
        var saved = try #require(safety.latest()).backup
        saved.exportedAt = exportedAt
        saved.appVersion = nil
        #expect(saved == seeded)

        // Everything comes back, Active Energy included: the store has none
        // after Fresh Start, so every day in the copy is missing.
        try await service.restorePrevious()
        #expect(try BackupExporter.backup(from: ModelContext(container), exportedAt: exportedAt) == seeded)
    }

    @Test func freshStartRefusesToRunWithoutASafetyBackup() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        try seed(ModelContext(container))
        let blocker = FileManager.default.temporaryDirectory.appending(path: "SafetyBackupBlocker-\(UUID().uuidString)")
        try Data().write(to: blocker)
        defer { try? FileManager.default.removeItem(at: blocker) }
        let service = BackupService(modelContainer: container, safetyBackups: SafetyBackupStore(directory: blocker), appVersion: nil)

        await #expect(throws: BackupServiceError.safetyBackupFailed) { try await service.freshStart(removingHealthSamples: true) }
        let context = ModelContext(container)
        #expect(try count(Meal.self, in: context) == 2)
        #expect(try count(DailyActivity.self, in: context) == 2)
        #expect(try count(PendingHealthDeletion.self, in: context) == 0)
    }

    @Test func recipesRoundTripWithIngredientsLinkedToTheRestoredFoods() throws {
        let original = try newContext()
        let oats = Food(name: "Oats", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 380, .sodium: 5]))
        let honey = Food(name: "Honey", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 300]))
        original.insert(oats)
        original.insert(honey)
        // Porridge: 80 g oats (304 kcal) and 20 g honey (60 kcal, no
        // sodium), in two servings. The bowl nests a serving of it.
        let porridge = try RecipeStore.save(
            nil, name: "Porridge", servings: 2, cookedWeightGrams: 600,
            photo: Data([0xFF, 0xD8, 0xFF, 0xD9]), rating: 4, ingredients: [RecipeIngredientDraft(food: oats, amount: .grams(80)), RecipeIngredientDraft(food: honey, amount: .grams(20))],
            method: "Simmer the oats.\n\nStir in the honey.", sourceURL: "https://example.com/porridge",
            in: original
        )
        try RecipeStore.save(
            nil, name: "Breakfast bowl", servings: 1, cookedWeightGrams: nil,
            photo: nil, rating: nil, ingredients: [RecipeIngredientDraft(food: porridge, amount: .servings(1, servingName: RecipeCalculator.servingName))],
            in: original
        )
        // A deleted ingredient keeps its snapshot and links to nothing.
        RecipeStore.delete([honey], in: original)
        let meal = Meal(timestamp: date("2026-11-02T12:30:00Z"), timeZone: toronto, mealType: .breakfast)
        original.insert(meal)
        let entry = try FoodEntry.make(food: porridge, amount: .servings(1, servingName: RecipeCalculator.servingName))
        original.insert(entry)
        entry.meal = meal
        try original.save()
        #expect(porridge.incompleteNutrients == [.sodium])

        let backup = try BackupExporter.backup(from: original, exportedAt: exportedAt)
        #expect(backup.summary.recipeIngredients == 3)
        let exportedPorridge = try #require(backup.foods.first { $0.name == "Porridge" })
        #expect(exportedPorridge.recipeServings == 2)
        #expect(exportedPorridge.recipeCookedWeightGrams == 600)
        #expect(exportedPorridge.incompleteNutrients == ["sodium"])
        #expect(exportedPorridge.recipeMethod == "Simmer the oats.\n\nStir in the honey.")
        #expect(exportedPorridge.recipeSourceURL == "https://example.com/porridge")
        #expect(exportedPorridge.thumbnail == Data([0xFF, 0xD8, 0xFF, 0xD9]))
        #expect(exportedPorridge.rating == 4)
        #expect(backup.foods.first { $0.name == "Breakfast bowl" }?.rating == nil)
        #expect(exportedPorridge.ingredients?.map(\.name) == ["Oats", "Honey"])
        #expect(exportedPorridge.ingredients?.last?.foodID == nil)
        #expect(backup.foods.first { $0.name == "Oats" }?.ingredients == nil)
        #expect(backup.meals.first?.entries?.first?.incompleteNutrients == ["sodium"])

        let decoded = try HealthBackupCodec.decode(try HealthBackupCodec.encode(backup)).backup
        let restored = try newContext()
        try BackupRestorer.replaceAll(with: decoded, in: restored)
        #expect(try BackupExporter.backup(from: restored, exportedAt: exportedAt) == decoded)
        #expect(try summaries(restored) == summaries(original))

        // The links point at the restored foods, so editing one still
        // recalculates the recipes that use it, through the nesting.
        let foods = try restored.fetch(FetchDescriptor<Food>())
        let restoredOats = try #require(foods.first { $0.name == "Oats" })
        let restoredPorridge = try #require(foods.first { $0.name == "Porridge" })
        let bowl = try #require(foods.first { $0.name == "Breakfast bowl" })
        #expect(restoredPorridge.sortedIngredients.map { $0.food?.name } == ["Oats", nil])
        #expect(restoredPorridge.sortedIngredients.map(\.position) == [0, 1])
        #expect(restoredPorridge.recipeMethod == "Simmer the oats.\n\nStir in the honey.")
        #expect(restoredPorridge.recipeSourceURL == "https://example.com/porridge")
        // The bowl was saved without a method or link and restores with neither.
        #expect(bowl.recipeMethod == nil && bowl.recipeSourceURL == nil)
        #expect(bowl.sortedIngredients.first?.food === restoredPorridge)
        #expect(restoredPorridge.rating == 4)
        #expect(restoredPorridge.thumbnailData == Data([0xFF, 0xD8, 0xFF, 0xD9]))
        #expect(bowl.rating == nil)
        #expect(try restored.fetch(FetchDescriptor<FoodEntry>()).first?.incompleteNutrients == [.sodium])
        restoredOats.nutrients = NutrientValues([.energy: 400, .sodium: 5])
        RecipeStore.foodDidChange(restoredOats, in: restored)
        // (320 + 60) ÷ 2.
        #expect(abs((bowl.nutrients[.energy] ?? 0) - 190) < 0.001)

        // Restoring again over the recipes replaces them, rows included.
        try BackupRestorer.replaceAll(with: decoded, in: restored)
        #expect(try count(RecipeIngredient.self, in: restored) == 3)
        #expect(try count(Food.self, in: restored) == 3)
    }

    /// The file keeps dates to the millisecond, so records created within
    /// one (a recipe saved right after another, a paste) tie after a
    /// restore. The export must order them the same way before and after.
    @Test func recordsWithinOneMillisecondExportInTheSameOrderAfterARestore() throws {
        let original = try newContext()
        let instant = Date(timeIntervalSince1970: 1_793_622_600.123)
        // Created in the opposite order to their names, 0.2 ms apart.
        let porridge = Food(name: "Porridge", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 100]))
        let bowl = Food(name: "Breakfast bowl", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 200]))
        porridge.createdAt = instant
        bowl.createdAt = instant.addingTimeInterval(0.000_2)
        for food in [porridge, bowl] {
            food.modifiedAt = food.createdAt
            original.insert(food)
        }
        let meal = Meal(timestamp: instant, timeZone: toronto, mealType: .breakfast)
        original.insert(meal)
        for (offset, food) in [bowl, porridge].enumerated() {
            let entry = try FoodEntry.make(food: food, amount: .grams(100))
            entry.createdAt = instant.addingTimeInterval(Double(offset) * 0.000_2)
            original.insert(entry)
            entry.meal = meal
        }
        try original.save()

        let decoded = try HealthBackupCodec.decode(try HealthBackupCodec.encode(
            try BackupExporter.backup(from: original, exportedAt: exportedAt)
        )).backup
        let restored = try newContext()
        try BackupRestorer.replaceAll(with: decoded, in: restored)
        #expect(try BackupExporter.backup(from: restored, exportedAt: exportedAt) == decoded)
    }

    @Test func aBackupFromBeforeRecipesRestoresPlainFoods() throws {
        let file = """
        {"format": "healthtracker-backup", "formatVersion": 1,
         "foods": [{"id": "food-1", "name": "Oats", "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 380}}],
         "meals": [{"timestamp": "2026-11-02T12:30:00Z", "entries": [
           {"foodID": "food-1", "name": "Oats", "amount": {"grams": {"_0": 40}}, "labelBasis": {"per100Grams": {}}, "labelNutrients": {"energy": 380}}
         ]}],
         "weights": [], "calorieGoals": [], "dailyActivity": []}
        """
        let context = try newContext()
        try BackupRestorer.replaceAll(with: try HealthBackupCodec.decode(Data(file.utf8)).backup, in: context)
        let food = try #require(try context.fetch(FetchDescriptor<Food>()).first)
        #expect(!food.isRecipe)
        #expect(food.recipeCookedWeightGrams == nil)
        #expect(food.incompleteNutrients.isEmpty)
        #expect(food.sortedIngredients.isEmpty)
        #expect(food.rating == nil)
        #expect(try context.fetch(FetchDescriptor<FoodEntry>()).first?.incompleteNutrients.isEmpty == true)
        #expect(try count(RecipeIngredient.self, in: context) == 0)
    }

    @Test func aRecipeFromBeforeMethodsAndLinksRestoresWithNeither() throws {
        let file = """
        {"format": "healthtracker-backup", "formatVersion": 1,
         "foods": [
           {"id": "food-1", "name": "Oats", "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 380}},
           {"id": "food-2", "name": "Porridge", "recipeServings": 2, "labelBasis": {"serving": {"_0": {"name": "serving"}}}, "nutrients": {"energy": 152},
            "ingredients": [{"foodID": "food-1", "name": "Oats", "amount": {"grams": {"_0": 80}}, "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 380}}]}
         ],
         "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": []}
        """
        let context = try newContext()
        try BackupRestorer.replaceAll(with: try HealthBackupCodec.decode(Data(file.utf8)).backup, in: context)
        let porridge = try #require(try context.fetch(FetchDescriptor<Food>()).first { $0.name == "Porridge" })
        #expect(porridge.isRecipe)
        #expect(porridge.sortedIngredients.map { $0.food?.name } == ["Oats"])
        #expect(porridge.recipeMethod == nil)
        #expect(porridge.recipeSourceURL == nil)
    }

    @Test func theWeightGoalAndProfileRoundTripAndARestoreOrFreshStartReplacesThem() throws {
        let original = try newContext()
        try WeightGoal.set(goalKilograms: 75, trendKilograms: 82.4, targetDay: LoggedDay(year: 2027, month: 6, day: 1), timeZone: toronto, in: original)
        try UserProfile.update(in: original) {
            $0.birthDate = date("1985-04-12T00:00:00Z")
            $0.sex = .female
            $0.heightCentimetres = 170.5
        }
        try original.save()
        let backup = try BackupExporter.backup(from: original, exportedAt: exportedAt)
        #expect(backup.weightGoal?.goalKilograms == 75)
        #expect(backup.weightGoal?.startKilograms == 82.4)
        #expect(backup.weightGoal?.timeZone == toronto.identifier)
        #expect(backup.weightGoal?.targetDay == LoggedDay(year: 2027, month: 6, day: 1).start(in: toronto))
        #expect(backup.userProfile?.sex == "female")
        #expect(backup.userProfile?.heightCentimetres == 170.5)

        // Through the file, into a store that already has another goal and
        // profile (and a sync duplicate): the backup's replace them.
        let decoded = try HealthBackupCodec.decode(HealthBackupCodec.encode(backup)).backup
        let restored = try newContext()
        try WeightGoal.set(goalKilograms: 90, trendKilograms: 95, targetDay: nil, in: restored)
        restored.insert(WeightGoal(goalKilograms: 60, startKilograms: nil, targetDay: nil, timeZone: tokyo))
        try UserProfile.update(in: restored) { $0.sex = .male }
        try restored.save()
        try BackupRestorer.replaceAll(with: decoded, in: restored)
        #expect(try count(WeightGoal.self, in: restored) == 1)
        #expect(try count(UserProfile.self, in: restored) == 1)
        let goal = try #require(try WeightGoal.current(in: restored))
        #expect(goal.goalKilograms == 75)
        #expect(goal.startKilograms == 82.4)
        #expect(goal.targetLoggedDay == LoggedDay(year: 2027, month: 6, day: 1))
        #expect(try UserProfile.bodyProfile(in: restored) == BodyProfile(birthDate: date("1985-04-12T00:00:00Z"), sex: .female, heightCentimetres: 170.5))
        #expect(try BackupExporter.backup(from: restored, exportedAt: exportedAt) == decoded)

        // A backup from before weight goals restores as no goal and no profile.
        try BackupRestorer.replaceAll(with: HealthBackup(), in: restored)
        #expect(try WeightGoal.current(in: restored) == nil)
        #expect(try UserProfile.current(in: restored) == nil)

        // Fresh Start empties them too.
        try BackupRestorer.replaceAll(with: decoded, in: restored)
        try BackupRestorer.eraseAll(removingHealthSamples: false, in: restored)
        let reread = ModelContext(restored.container)
        #expect(try count(WeightGoal.self, in: reread) == 0)
        #expect(try count(UserProfile.self, in: reread) == 0)
    }

    @Test func aQuickCaloriesEntryRoundTripsAndIsNeverLinkedToAFood() throws {
        let original = try newContext()
        let oats = Food(name: "Oats", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 380]))
        original.insert(oats)
        let dinner = Meal(timestamp: date("2026-11-02T23:00:00Z"), timeZone: toronto)
        original.insert(dinner)
        let quick = FoodEntry(
            name: "Pizza", brand: nil, basis: .serving(ServingSize(name: "slice")), servingSizes: [],
            labelNutrients: NutrientValues([.energy: 260, .protein: 11]), amount: .servings(2, servingName: "slice")
        )
        quick.isQuickCalories = true
        let porridge = try FoodEntry.make(food: oats, amount: .grams(40))
        for entry in [quick, porridge] {
            original.insert(entry)
            entry.meal = dinner
        }
        try original.save()

        // Written only when true, never with a food.
        let backup = try BackupExporter.backup(from: original, exportedAt: exportedAt)
        let entries = try #require(backup.meals.first?.entries)
        let quickRecord = try #require(entries.first { $0.name == "Pizza" })
        #expect(quickRecord.isQuickCalories == true)
        #expect(quickRecord.foodID == nil)
        #expect(entries.first { $0.name == "Oats" }?.isQuickCalories == nil)

        let restored = try newContext()
        try BackupRestorer.replaceAll(with: try HealthBackupCodec.decode(HealthBackupCodec.encode(backup)).backup, in: restored)
        let restoredEntries = try restored.fetch(FetchDescriptor<FoodEntry>())
        let pizza = try #require(restoredEntries.first { $0.name == "Pizza" })
        #expect(pizza.isQuickCalories)
        #expect(pizza.food == nil)
        #expect(pizza.nutrients == NutrientValues([.energy: 520, .protein: 22]))
        let oatsEntry = try #require(restoredEntries.first { $0.name == "Oats" })
        #expect(!oatsEntry.isQuickCalories)
        #expect(oatsEntry.food?.name == "Oats")

        // A hand-edited file that gives a quick entry a food: the flag is
        // kept and the food isn't linked.
        var edited = backup
        edited.meals[0].entries = entries.map { entry in
            var entry = entry
            if entry.name == "Pizza" { entry.foodID = backup.foods.first?.id }
            return entry
        }
        let again = try newContext()
        try BackupRestorer.replaceAll(with: edited, in: again)
        let editedPizza = try #require(try again.fetch(FetchDescriptor<FoodEntry>()).first { $0.name == "Pizza" })
        #expect(editedPizza.isQuickCalories)
        #expect(editedPizza.food == nil)
    }

    @Test func aGoalsSourceSurvivesExportAndRestore() throws {
        let context = try newContext()
        try CalorieGoal.set(kilocalories: 2100, from: nov2.adding(days: -30), timeZone: toronto, in: context)
        try CalorieGoal.set(kilocalories: 1820, from: nov2.adding(days: -1), source: .weightGoal, timeZone: toronto, in: context)
        try context.save()

        let backup = try BackupExporter.backup(from: context, exportedAt: exportedAt)
        #expect(backup.calorieGoals.map(\.source) == [nil, "weightGoal"])
        let decoded = try HealthBackupCodec.decode(HealthBackupCodec.encode(backup)).backup

        let restored = try newContext()
        try BackupRestorer.replaceAll(with: decoded, in: restored)
        #expect(try CalorieGoal.inEffect(on: nov2, in: restored)?.source == .weightGoal)
        #expect(try CalorieGoal.inEffect(on: nov2.adding(days: -10), in: restored)?.source == .entered)

        // Restoring over a goal on the same day replaces its source too.
        try CalorieGoal.set(kilocalories: 1900, from: nov2.adding(days: -30), source: .weightGoal, timeZone: toronto, in: restored)
        try restored.save()
        try BackupRestorer.replaceAll(with: decoded, in: restored)
        #expect(try CalorieGoal.inEffect(on: nov2.adding(days: -10), in: restored)?.source == .entered)
    }

    @Test func restaurantMenusRoundTripWithTheFoodLinkAndARestoreOrFreshStartReplacesThem() async throws {
        let sirloin = RestaurantMenuItem(name: "Sirloin", section: "Steaks", servingText: "219 g", servingGrams: 219, nutrients: [.energy: 390, .protein: 45])
        let fries = RestaurantMenuItem(name: "Fries", nutrients: [.energy: 450])
        let original = try newContext()
        let grill = try RestaurantMenuStore.save(name: "Prairie Grill", items: [sirloin, fries], source: .link("https://example.com/menu.pdf"), in: original)
        try RestaurantMenuStore.save(name: "Noodle Bar", items: [fries], source: .file(name: "noodles.pdf"), in: original)
        let copy = Food(name: "Sirloin", brand: "Prairie Grill", labelBasis: .serving(ServingSize(name: "219 g", grams: 219)), nutrients: NutrientValues([.energy: 390]))
        let link = sirloin.itemID(menuIdentifier: grill.identifier)
        copy.menuItemID = link
        original.insert(copy)
        try original.save()
        let backup = try BackupExporter.backup(from: original, exportedAt: exportedAt)
        #expect(backup.summary.restaurantMenus == 2)
        #expect(backup.foods.map(\.menuItemID) == [link])

        // Through the file, into a store with another menu: the backup's
        // menus replace it.
        let decoded = try HealthBackupCodec.decode(HealthBackupCodec.encode(backup)).backup
        let container = try HealthStoreContainer.make(.inMemory)
        let restored = ModelContext(container)
        try RestaurantMenuStore.save(name: "Old Diner", items: [fries], source: .file(name: "old.pdf"), in: restored)
        try restored.save()
        try BackupRestorer.replaceAll(with: decoded, in: restored)
        #expect(try BackupExporter.backup(from: restored, exportedAt: exportedAt) == decoded)
        let menus = try RestaurantMenuStore.menus(in: restored)
        #expect(menus.map(\.name) == ["Noodle Bar", "Prairie Grill"])
        #expect(menus.map(\.sourceFileName) == ["noodles.pdf", nil])
        #expect(menus.map(\.sourceURL) == [nil, "https://example.com/menu.pdf"])
        let restoredGrill = try #require(menus.last)
        #expect(restoredGrill.items == [sirloin, fries])
        // The restored copy still names the item in the restored menu.
        let food = try #require(try restored.fetch(FetchDescriptor<Food>()).first)
        #expect(food.menuItemID == restoredGrill.items[0].itemID(menuIdentifier: restoredGrill.identifier))

        // Fresh Start removes the menus, its safety copy holds them, and
        // Restore Previous Data brings them back.
        let directory = FileManager.default.temporaryDirectory.appending(path: "SafetyBackupTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let service = BackupService(modelContainer: container, safetyBackups: SafetyBackupStore(directory: directory), appVersion: nil)
        try await service.freshStart(removingHealthSamples: false)
        #expect(try count(RestaurantMenu.self, in: ModelContext(container)) == 0)
        try await service.restorePrevious()
        #expect(try BackupExporter.backup(from: ModelContext(container), exportedAt: exportedAt) == decoded)

        // A backup from before menus restores as none, and foods unlinked.
        let older = """
        {"format": "healthtracker-backup", "formatVersion": 2, "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": [],
         "foods": [{"id": "food-1", "name": "Oats", "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 380}}]}
        """
        let last = ModelContext(container)
        try BackupRestorer.replaceAll(with: try HealthBackupCodec.decode(Data(older.utf8)).backup, in: last)
        #expect(try count(RestaurantMenu.self, in: last) == 0)
        #expect(try last.fetch(FetchDescriptor<Food>()).map(\.menuItemID) == [nil])
    }

    @Test func nutrientGoalsRoundTripAndARestoreOrFreshStartReplacesThem() async throws {
        let original = try newContext()
        let start = nov2.adding(days: -30)
        try NutrientGoal.set(.protein, amount: 120, from: start, timeZone: toronto, in: original)
        try NutrientGoal.set(.sodium, amount: 2300, from: start, timeZone: toronto, in: original)
        try NutrientGoal.set(.sodium, amount: nil, from: nov2, timeZone: toronto, in: original)
        try NutrientGoal.set(nutrientRaw: "somethingNewer", amount: 1.5, from: nov2, timeZone: tokyo, in: original)
        for goal in try original.fetch(NutrientGoal.history) {
            goal.createdAt = date("2026-11-01T12:00:00Z")
            goal.updatedAt = date("2026-11-02T12:00:00Z")
        }
        try original.save()
        let backup = try BackupExporter.backup(from: original, exportedAt: exportedAt)
        #expect(backup.nutrientGoals?.count == 4)
        #expect(backup.nutrientGoals?.filter { $0.cleared == true }.map(\.nutrient) == ["sodium"])

        // Through the file, into a store with goals of its own: one on a
        // backup's day written later and in another time zone, with a
        // sync duplicate, and one on a day the backup has none for.
        let decoded = try HealthBackupCodec.decode(HealthBackupCodec.encode(backup)).backup
        let container = try HealthStoreContainer.make(.inMemory)
        let restored = ModelContext(container)
        try NutrientGoal.set(.protein, amount: 90, from: start, timeZone: tokyo, in: restored)
        restored.insert(NutrientGoal(nutrientRaw: Nutrient.protein.rawValue, amount: 80, effectiveFrom: start, timeZone: toronto))
        try NutrientGoal.set(.protein, amount: 60, from: nov2, timeZone: toronto, in: restored)
        try restored.save()
        for _ in 0..<2 {
            try BackupRestorer.replaceAll(with: decoded, in: restored)
            #expect(try BackupExporter.backup(from: restored, exportedAt: exportedAt) == decoded)
        }
        let before = try DaySummary.load(day: nov2.adding(days: -1), in: restored).nutrientGoals
        #expect(before.mapValues(\.amount) == [.protein: 120, .sodium: 2300])
        let after = try DaySummary.load(day: nov2, in: restored).nutrientGoals
        #expect(after.mapValues(\.amount) == [.protein: 120])

        // Fresh Start removes them, and Restore Previous Data brings them back.
        let directory = FileManager.default.temporaryDirectory.appending(path: "SafetyBackupTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let service = BackupService(modelContainer: container, safetyBackups: SafetyBackupStore(directory: directory), appVersion: nil)
        try await service.freshStart(removingHealthSamples: false)
        #expect(try count(NutrientGoal.self, in: ModelContext(container)) == 0)
        try await service.restorePrevious()
        #expect(try BackupExporter.backup(from: ModelContext(container), exportedAt: exportedAt) == decoded)

        // A backup from before nutrient goals restores as none.
        let last = ModelContext(container)
        try BackupRestorer.replaceAll(with: HealthBackup(), in: last)
        #expect(try count(NutrientGoal.self, in: last) == 0)
    }

    /// Sync can leave two records for a day, and the file holds both. The one
    /// written last is in force before and after a restore, whatever order
    /// the file lists them in.
    @Test func aDaysLatestNutrientGoalStaysInForceAfterARestore() throws {
        func goal(_ amount: Double?, updated: String) -> HealthBackup.NutrientGoal {
            HealthBackup.NutrientGoal(
                nutrient: "protein", amount: amount, cleared: amount == nil ? true : nil, effectiveFrom: nov2.start(in: toronto),
                timeZone: toronto.identifier, createdAt: date("2026-11-02T12:00:00Z"), updatedAt: date(updated)
            )
        }
        let older = goal(nil, updated: "2026-11-02T13:00:00Z")
        let latest = goal(110, updated: "2026-11-02T14:00:00Z")
        for goals in [[older, latest], [latest, older]] {
            let context = try newContext()
            try BackupRestorer.replaceAll(with: HealthBackup(nutrientGoals: goals), in: context)
            #expect(try BackupExporter.backup(from: context, exportedAt: exportedAt).nutrientGoals == [latest])
        }
    }

    /// Every stored attribute and relationship of every model must be in
    /// the backup, or listed here as deliberately left out. When this fails
    /// after a schema change, map the new field in `BackupExporter`,
    /// `BackupRestorer` and `HealthBackup` (as an optional field; see
    /// docs/backup-format.md), then add it here.
    @Test func theBackupCoversEveryStoredProperty() {
        let mapped: [String: Set<String>] = [
            "Food": [
                "name", "brand", "notes", "labelBasisData", "servingSizesData", "nutrientsData", "createdAt", "modifiedAt", "thumbnailData", "panelPhotoData", "isFavorite", "entries",
                "recipeServings", "recipeCookedWeightGrams", "incompleteNutrientsData", "ingredients", "usedIn", "referenceID", "barcode",
                "pendingScans", "rating",
                "recipeMethod", "recipeSourceURL", "menuItemID",
            ],
            // `position` is the ingredient's order in its recipe's array.
            "RecipeIngredient": [
                "amountData", "position", "name", "brand", "basisData", "servingSizesData", "nutrientsData", "incompleteNutrientsData", "createdAt",
                "recipe", "food",
            ],
            "Meal": ["timestamp", "timeZoneIdentifier", "mealTypeRaw", "note", "entries"],
            "FoodEntry": [
                "amountData", "name", "brand", "basisData", "servingSizesData", "labelNutrientsData", "incompleteNutrientsData", "createdAt",
                "syncID", "healthSyncVersion", "isQuickCalories", "food", "meal",
            ],
            "WeightEntry": ["timestamp", "kilograms", "note", "syncID", "healthSyncVersion", "originRaw", "healthSourceName", "healthSampleUUID"],
            "CalorieGoal": ["effectiveFrom", "timeZoneIdentifier", "kilocalories", "createdAt", "sourceRaw"],
            // `cleared` in the file is an `amount` of nil here.
            "NutrientGoal": ["nutrientRaw", "amount", "effectiveFrom", "timeZoneIdentifier", "createdAt", "updatedAt"],
            "DailyActivity": ["day", "timeZoneIdentifier", "activeKilocalories", "updatedAt"],
            "PendingScan": [
                "createdAt", "modifiedAt", "deviceID", "barcode", "isCorrection", "food", "frontPhotoData", "panelPhotoData", "stateRaw", "resultData",
            ],
            "WeightGoal": ["goalKilograms", "startKilograms", "targetDay", "timeZoneIdentifier", "createdAt", "updatedAt"],
            "UserProfile": ["birthDate", "sexRaw", "heightCentimetres", "createdAt", "updatedAt"],
            // `syncID` is the menu's `identifier`.
            "RestaurantMenu": ["syncID", "name", "createdAt", "modifiedAt", "importedAt", "sourceURL", "sourceFileName", "itemsData"],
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

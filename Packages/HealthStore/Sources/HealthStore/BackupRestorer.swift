import Foundation
import HealthCore
import SwiftData

/// Replaces every synced record with a backup's, in one save.
///
/// The backup must already be decoded and validated (`HealthBackupCodec`),
/// so a bad file never touches the store. Use `BackupService`, which writes
/// a safety backup of the current data first.
///
/// Apple Health stays consistent:
/// - Restored weights and food entries keep their sync identifiers and
///   versions, so Health replaces its samples instead of gaining copies.
///   This device's written versions (in `HealthSyncState`) are kept, so a
///   record restored at an older version than Health holds is rewritten
///   above it (`HealthSyncVersion.toWrite`).
/// - App-written records the restore removes get a `PendingHealthDeletion`
///   tombstone, as any deletion does, so their samples leave Health too.
/// - Health query anchors are reset, so the next sync reads Health from
///   scratch and re-imports weights the backup doesn't hold.
public enum BackupRestorer {
    /// Replaces all synced data with `backup`'s records and saves. If
    /// anything throws, the context is rolled back and the store is
    /// unchanged.
    @discardableResult
    public static func replaceAll(with backup: HealthBackup, in context: ModelContext) throws -> HealthBackup.Summary {
        try replaceAll(with: backup, in: context, beforeSave: {})
    }

    /// `beforeSave` runs after every change is made and before the save;
    /// tests throw from it to check the rollback.
    static func replaceAll(with backup: HealthBackup, in context: ModelContext, beforeSave: () throws -> Void) throws -> HealthBackup.Summary {
        do {
            try removeEverything(keeping: backup, in: context)
            try insert(backup, in: context)
            for state in try context.fetch(FetchDescriptor<HealthSyncState>()) {
                state.resetAnchors()
            }
            try beforeSave()
            try context.save()
            return backup.summary
        } catch {
            context.rollback()
            throw error
        }
    }

    private static func removeEverything(keeping backup: HealthBackup, in context: ModelContext) throws {
        let restoredWeights = Set(backup.weights.compactMap(\.syncID))
        let restoredEntries = Set(backup.meals.flatMap { $0.entries ?? [] }.compactMap(\.syncID))

        for weight in try context.fetch(FetchDescriptor<WeightEntry>()) {
            // Health-origin weights aren't the app's samples to delete.
            if weight.origin == .app, !restoredWeights.contains(weight.syncID) {
                context.insert(PendingHealthDeletion(syncIdentifier: weight.healthSyncIdentifier, kind: .weight))
            }
            context.delete(weight)
        }
        for entry in try context.fetch(FetchDescriptor<FoodEntry>()) {
            if !restoredEntries.contains(entry.syncID) {
                context.insert(PendingHealthDeletion(syncIdentifier: entry.healthSyncIdentifier, kind: .food))
            }
            context.delete(entry)
        }
        for record in try context.fetch(FetchDescriptor<Meal>()) { context.delete(record) }
        for record in try context.fetch(FetchDescriptor<Food>()) { context.delete(record) }
        for record in try context.fetch(FetchDescriptor<CalorieGoal>()) { context.delete(record) }
        for record in try context.fetch(FetchDescriptor<DailyActivity>()) { context.delete(record) }
    }

    /// Inserts the backup's records. Missing fields take the model's
    /// defaults, as the format promises.
    private static func insert(_ backup: HealthBackup, in context: ModelContext) throws {
        let now = Date.now
        var foodsByID: [String: Food] = [:]
        for record in backup.foods {
            let food = Food(
                name: record.name ?? "",
                brand: record.brand,
                notes: record.notes,
                labelBasis: record.labelBasis ?? .per100Grams,
                servingSizes: record.servingSizes ?? [],
                nutrients: record.nutrients ?? NutrientValues()
            )
            food.createdAt = record.createdAt ?? now
            food.modifiedAt = record.modifiedAt ?? food.createdAt
            food.thumbnailData = record.thumbnail
            context.insert(food)
            if let id = record.id, foodsByID[id] == nil {
                foodsByID[id] = food
            }
        }

        for record in backup.meals {
            let meal = Meal(
                timestamp: record.timestamp ?? now,
                timeZone: zone(record.timeZone),
                mealType: record.mealType.flatMap(MealType.init(rawValue:)),
                note: record.note
            )
            context.insert(meal)
            for entryRecord in record.entries ?? [] {
                let entry = FoodEntry(
                    name: entryRecord.name ?? "",
                    brand: entryRecord.brand,
                    basis: entryRecord.labelBasis ?? .per100Grams,
                    servingSizes: entryRecord.servingSizes ?? [],
                    labelNutrients: entryRecord.labelNutrients ?? NutrientValues(),
                    amount: entryRecord.amount ?? .servings(1, servingName: "")
                )
                entry.syncID = entryRecord.syncID ?? UUID()
                entry.healthSyncVersion = entryRecord.healthSyncVersion ?? 1
                entry.createdAt = entryRecord.createdAt ?? meal.timestamp
                context.insert(entry)
                entry.meal = meal
                entry.food = entryRecord.foodID.flatMap { foodsByID[$0] }
            }
        }

        for record in backup.weights {
            let weight = WeightEntry(timestamp: record.timestamp ?? now, kilograms: record.kilograms ?? 0, note: record.note)
            weight.syncID = record.syncID ?? UUID()
            weight.healthSyncVersion = record.healthSyncVersion ?? 1
            weight.origin = record.origin.flatMap(WeightEntry.Origin.init(rawValue:)) ?? .app
            weight.healthSourceName = record.healthSourceName
            weight.healthSampleUUID = record.healthSampleUUID
            context.insert(weight)
        }

        // Per-day records go through their helpers, which merge duplicates.
        // Oldest first, so the latest record for a day wins.
        for record in backup.calorieGoals.sorted(by: { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }) {
            let timeZone = zone(record.timeZone)
            let day = LoggedDay(date: record.effectiveFrom ?? now, timeZone: timeZone)
            let goal = try CalorieGoal.set(kilocalories: record.kilocalories ?? 0, from: day, timeZone: timeZone, in: context)
            if let createdAt = record.createdAt { goal.createdAt = createdAt }
        }
        for record in backup.dailyActivity.sorted(by: { ($0.updatedAt ?? .distantPast) < ($1.updatedAt ?? .distantPast) }) {
            let timeZone = zone(record.timeZone)
            let day = LoggedDay(date: record.day ?? now, timeZone: timeZone)
            let activity = try DailyActivityStore.upsert(day: day, timeZone: timeZone, activeKilocalories: record.activeKilocalories ?? 0, in: context)
            if let updatedAt = record.updatedAt { activity.updatedAt = updatedAt }
        }
    }

    private static func zone(_ identifier: String?) -> TimeZone {
        identifier.flatMap(TimeZone.init(identifier:)) ?? .current
    }
}

extension HealthSyncState {
    /// Forgets every HealthKit query anchor, so the next sync reads Health
    /// from the start.
    func resetAnchors() {
        anchorsData = nil
    }
}

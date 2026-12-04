import Foundation
import HealthCore
import SwiftData

// Writes to records that sync with Apple Health. Edit and delete them only
// through these helpers, so the Health sync version is bumped on every edit
// and every deletion leaves a `PendingHealthDeletion` tombstone for whichever
// HealthKit device syncs next. Each helper makes its changes in the caller's
// context without saving, so an undo grouping around the call covers the
// edit and its tombstones together.

/// Why a Health sync helper refused a change.
public enum HealthRecordError: Error, Equatable, Sendable {
    /// The weight was imported from another Health source. HealthKit only
    /// lets an app change or delete its own samples, so it is read-only.
    case readOnly
}

/// Deletes records that sync with Apple Health, leaving a tombstone for each
/// app-written record so its Health samples are deleted too.
///
/// Undoing a deletion restores the record as it was, still marked as
/// written, but a sync pass may already have deleted its Health samples.
/// So each deletion also registers an undo action that marks the restored
/// record to be written again (see `rewriteWhenRestored`). These helpers
/// are main-actor isolated because the undo manager is.
public enum HealthRecords {
    /// Deletes an app-origin weight and records a tombstone for it. Throws
    /// `HealthRecordError.readOnly` for a Health-origin weight.
    @MainActor
    public static func delete(_ weight: WeightEntry, in context: ModelContext) throws {
        guard weight.origin == .app else { throw HealthRecordError.readOnly }
        rewriteWhenRestored(weight, in: context)
        context.insert(PendingHealthDeletion(syncIdentifier: weight.healthSyncIdentifier, kind: .weight))
        context.delete(weight)
    }

    /// Deletes a food entry and records a tombstone for it.
    @MainActor
    public static func delete(_ entry: FoodEntry, in context: ModelContext) {
        rewriteWhenRestored(entry, in: context)
        context.insert(PendingHealthDeletion(syncIdentifier: entry.healthSyncIdentifier, kind: .food))
        context.delete(entry)
    }

    /// Deletes a meal and, by cascade, its entries, recording a tombstone
    /// for each entry first.
    @MainActor
    public static func delete(_ meal: Meal, in context: ModelContext) {
        for entry in meal.entries ?? [] {
            rewriteWhenRestored(entry, in: context)
            context.insert(PendingHealthDeletion(syncIdentifier: entry.healthSyncIdentifier, kind: .food))
        }
        context.delete(meal)
    }

    /// Makes undoing the deletion that follows mark the restored record to
    /// be written to Health again: `lastWrittenHealthVersion` is cleared and
    /// the version bumped, so the next pass writes it above any version
    /// Health has seen. If the undo comes before a pass applied the
    /// tombstone (the undo removes the tombstone too), this costs one
    /// redundant rewrite, which Health absorbs by replacing the sample.
    ///
    /// Call it before the model changes. An undo manager runs a group's
    /// actions in reverse order of registration, and SwiftData registers its
    /// own undo for the deletion when it processes the change (no earlier
    /// than the `context.delete` call, at the latest when the group closes),
    /// so on undo SwiftData restores the record first and this action finds
    /// it afterwards in the context.
    @MainActor
    static func rewriteWhenRestored<Record: HealthWrittenRecord>(_ record: Record, in context: ModelContext) {
        guard let undoManager = context.undoManager else { return }
        registerRewrite(Record.self, id: record.persistentModelID, with: undoManager, in: context)
    }

    @MainActor
    private static func registerRewrite<Record: HealthWrittenRecord>(
        _ type: Record.Type,
        id: PersistentIdentifier,
        with undoManager: UndoManager,
        in context: ModelContext
    ) {
        undoManager.registerUndo(withTarget: context) { [weak undoManager] context in
            guard let undoManager else { return }
            // Register again on the opposite stack: during an undo this goes
            // on the redo stack, and redoing puts it back on the undo stack,
            // so undo, redo, undo still marks the record.
            registerRewrite(type, id: id, with: undoManager, in: context)
            // On redo the record is being deleted again; nothing to mark.
            guard undoManager.isUndoing, let record: Record = context.registeredModel(for: id) else { return }
            record.lastWrittenHealthVersion = nil
            record.healthSyncVersion += 1
        }
    }
}

/// A record the app writes to Health, with its sync version bookkeeping.
protocol HealthWrittenRecord: PersistentModel {
    var healthSyncVersion: Int { get set }
    var lastWrittenHealthVersion: Int? { get set }
}

extension SchemaV3.WeightEntry: HealthWrittenRecord {}
extension SchemaV3.FoodEntry: HealthWrittenRecord {}

extension SchemaV3.WeightEntry {
    /// The identifier stamped on this entry's Health sample.
    public var healthSyncIdentifier: String {
        HealthSyncIdentifier.make(kind: .weight, id: syncID)
    }

    /// The entry as the weight reconciliation rules see it.
    public var syncSnapshot: AppWeightSnapshot {
        let snapshotOrigin: WeightOrigin
        switch origin {
        case .app:
            snapshotOrigin = .app
        case .health:
            // Imports always set the sample UUID; fall back to the sync ID
            // so a damaged row still reads as Health-origin (never written).
            snapshotOrigin = .health(sampleUUID: healthSampleUUID ?? syncID, sourceName: healthSourceName ?? "")
        }
        return AppWeightSnapshot(
            id: syncID,
            origin: snapshotOrigin,
            version: healthSyncVersion,
            lastWrittenVersion: lastWrittenHealthVersion,
            date: timestamp,
            kilograms: kilograms
        )
    }

    /// Edits an app-origin weight and bumps its Health sync version if
    /// anything changed. Pass only the values to change; `note` is set when
    /// given, so `.some(nil)` clears it. Throws `HealthRecordError.readOnly`
    /// for a Health-origin weight.
    public func update(kilograms: Double? = nil, timestamp: Date? = nil, note: String?? = nil) throws {
        guard origin == .app else { throw HealthRecordError.readOnly }
        var changed = false
        if let kilograms, kilograms != self.kilograms {
            self.kilograms = kilograms
            changed = true
        }
        if let timestamp, timestamp != self.timestamp {
            self.timestamp = timestamp
            changed = true
        }
        if let note, note != self.note {
            self.note = note
            changed = true
        }
        if changed {
            healthSyncVersion += 1
        }
    }

    /// Inserts or updates the Health-origin entry for a Health sample, keyed
    /// by the sample's UUID. Entries sharing the sample UUID (imported by two
    /// devices at once) merge into the one with the lowest
    /// `syncID.uuidString`, matching HealthCore's `WeightReconciler`.
    @discardableResult
    public static func upsertFromHealth(sampleUUID: UUID, date: Date, kilograms: Double, sourceName: String, in context: ModelContext) throws -> WeightEntry {
        let existing = try imported(sampleUUID: sampleUUID, in: context)
        let entry: WeightEntry
        if let winner = existing.first {
            entry = winner
            for duplicate in existing.dropFirst() {
                context.delete(duplicate)
            }
        } else {
            entry = WeightEntry(timestamp: date, kilograms: kilograms)
            entry.origin = .health
            entry.healthSampleUUID = sampleUUID
            context.insert(entry)
        }
        if entry.timestamp != date { entry.timestamp = date }
        if entry.kilograms != kilograms { entry.kilograms = kilograms }
        if entry.healthSourceName != sourceName { entry.healthSourceName = sourceName }
        return entry
    }

    /// Deletes every entry imported from a Health sample, after Health
    /// reports the sample deleted. Leaves no tombstone: the sample is
    /// already gone.
    public static func deleteImported(sampleUUID: UUID, in context: ModelContext) throws {
        for entry in try imported(sampleUUID: sampleUUID, in: context) {
            context.delete(entry)
        }
    }

    /// Deletes the app-origin entry with this sync ID (and any sync
    /// duplicates of it), after the user deleted its own sample in Health.
    /// Leaves no tombstone: the sample is already gone. Health-origin
    /// entries are never touched.
    public static func deleteAfterHealthDeletion(syncID: UUID, in context: ModelContext) throws {
        let target = syncID
        let descriptor = FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.syncID == target })
        for entry in try context.fetch(descriptor) where entry.origin == .app {
            context.delete(entry)
        }
    }

    /// Entries imported from a Health sample, merge winner first.
    static func imported(sampleUUID: UUID, in context: ModelContext) throws -> [WeightEntry] {
        let target: UUID? = sampleUUID
        let descriptor = FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.healthSampleUUID == target })
        return try context.fetch(descriptor).sorted { $0.syncID.uuidString < $1.syncID.uuidString }
    }
}

extension SchemaV3.FoodEntry {
    /// The identifier stamped on this entry's Health food correlation.
    public var healthSyncIdentifier: String {
        HealthSyncIdentifier.make(kind: .food, id: syncID)
    }

    /// The entry as the food reconciliation rules see it. The meal time is
    /// the meal's; an entry without a meal uses its creation time.
    public var syncSnapshot: AppFoodEntrySnapshot {
        AppFoodEntrySnapshot(
            id: syncID,
            version: healthSyncVersion,
            lastWrittenVersion: lastWrittenHealthVersion,
            name: name,
            mealTime: meal?.timestamp ?? createdAt,
            nutrients: nutrients
        )
    }

    /// Re-snapshots `food`'s current name and label, keeping the amount, and
    /// bumps the Health sync version. Throws, changing nothing, if the
    /// amount can't be related to the new label.
    public func refreshSnapshot(from food: Food) throws(ScalingError) {
        _ = try ServingScaler.factor(for: amount, basis: food.labelBasis, servings: food.servingSizes)
        name = food.name
        brand = food.brand
        basisData = StoredJSON.encode(food.labelBasis)
        servingSizesData = StoredJSON.encode(food.servingSizes)
        labelNutrientsData = StoredJSON.encode(food.nutrients)
        self.food = food
        healthSyncVersion += 1
    }
}

extension SchemaV3.Meal {
    /// Moves the meal to a new time (and optionally time zone), bumping the
    /// Health sync version of every entry, since Health stores the meal time
    /// on each entry's samples.
    public func setTimestamp(_ timestamp: Date, timeZone: TimeZone? = nil) {
        let newZoneIdentifier = timeZone?.identifier ?? timeZoneIdentifier
        guard timestamp != self.timestamp || newZoneIdentifier != timeZoneIdentifier else { return }
        self.timestamp = timestamp
        timeZoneIdentifier = newZoneIdentifier
        for entry in entries ?? [] {
            entry.healthSyncVersion += 1
        }
    }
}

extension SchemaV3.PendingHealthDeletion {
    /// The tombstone as the reconciliation rules see it.
    public var tombstone: HealthTombstone {
        let syncKind: HealthSyncKind
        switch kind {
        case .weight: syncKind = .weight
        case .food: syncKind = .food
        }
        return HealthTombstone(syncIdentifier: syncIdentifier, kind: syncKind)
    }

    /// Every pending deletion, oldest first.
    public static func all(in context: ModelContext) throws -> [PendingHealthDeletion] {
        try context.fetch(FetchDescriptor<PendingHealthDeletion>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    /// Pending deletions as tombstones, oldest first, one per sync
    /// identifier (two devices can each record the same deletion).
    public static func tombstones(in context: ModelContext) throws -> [HealthTombstone] {
        var seen = Set<String>()
        return try all(in: context).map(\.tombstone).filter { seen.insert($0.syncIdentifier).inserted }
    }

    /// Removes every pending deletion for `tombstone`'s sync identifier,
    /// once its Health samples are deleted.
    public static func remove(_ tombstone: HealthTombstone, in context: ModelContext) throws {
        let identifier = tombstone.syncIdentifier
        let descriptor = FetchDescriptor<PendingHealthDeletion>(predicate: #Predicate { $0.syncIdentifier == identifier })
        for record in try context.fetch(descriptor) {
            context.delete(record)
        }
    }
}

import Foundation
import HealthCore
import SwiftData

// Writes to records that sync with Apple Health. Edit and delete them only
// through these helpers, so the Health sync version is bumped on every edit
// and every deletion leaves a `PendingHealthDeletion` tombstone for whichever
// HealthKit device syncs next. Each helper makes its changes in the caller's
// context without saving, so an undo grouping around the call covers the
// edit and its tombstones together. The version last written to Health is
// kept apart, in the device-local `HealthSyncState`, so undoing an edit or a
// deletion never makes Health look up to date when it isn't.

/// Why a Health sync helper refused a change.
public enum HealthRecordError: Error, Equatable, Sendable {
    /// The weight was imported from another Health source. HealthKit only
    /// lets an app change or delete its own samples, so it is read-only.
    case readOnly
}

/// Deletes records that sync with Apple Health, leaving a tombstone for each
/// app-written record so its Health samples are deleted too.
///
/// Undoing a deletion restores the record and removes its tombstone. If a
/// sync pass already applied the tombstone, it also forgot the version this
/// device wrote (in the device-local `HealthSyncState`), so the restored
/// record reads as never written and the next pass writes it again.
public enum HealthRecords {
    /// Deletes an app-origin weight and records a tombstone for it. Throws
    /// `HealthRecordError.readOnly` for a Health-origin weight.
    public static func delete(_ weight: WeightEntry, in context: ModelContext) throws {
        guard weight.origin == .app else { throw HealthRecordError.readOnly }
        context.insert(PendingHealthDeletion(syncIdentifier: weight.healthSyncIdentifier, kind: .weight))
        context.delete(weight)
    }

    /// Deletes a food entry and records a tombstone for it.
    public static func delete(_ entry: FoodEntry, in context: ModelContext) {
        context.insert(PendingHealthDeletion(syncIdentifier: entry.healthSyncIdentifier, kind: .food))
        context.delete(entry)
    }

    /// Deletes a meal and, by cascade, its entries, recording a tombstone
    /// for each entry first.
    public static func delete(_ meal: Meal, in context: ModelContext) {
        for entry in meal.entries ?? [] {
            context.insert(PendingHealthDeletion(syncIdentifier: entry.healthSyncIdentifier, kind: .food))
        }
        context.delete(meal)
    }
}

extension WeightEntry {
    /// The identifier stamped on this entry's Health sample.
    public var healthSyncIdentifier: String {
        HealthSyncIdentifier.make(kind: .weight, id: syncID)
    }

    /// The entry as the weight reconciliation rules see it.
    ///
    /// - Parameter writtenVersion: the version this device last wrote to
    ///   Health for the entry (`HealthSyncState.writtenVersion(for:)`), or
    ///   `nil` if never.
    public func syncSnapshot(writtenVersion: Int?) -> AppWeightSnapshot {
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
            lastWrittenVersion: writtenVersion,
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

extension FoodEntry {
    /// The identifier stamped on this entry's Health food correlation.
    public var healthSyncIdentifier: String {
        HealthSyncIdentifier.make(kind: .food, id: syncID)
    }

    /// The entry as the food reconciliation rules see it. The meal time is
    /// the meal's; an entry without a meal uses its creation time.
    ///
    /// - Parameter writtenVersion: the version this device last wrote to
    ///   Health for the entry (`HealthSyncState.writtenVersion(for:)`), or
    ///   `nil` if never.
    public func syncSnapshot(writtenVersion: Int?) -> AppFoodEntrySnapshot {
        AppFoodEntrySnapshot(
            id: syncID,
            version: healthSyncVersion,
            lastWrittenVersion: writtenVersion,
            name: name,
            mealTime: meal?.timestamp ?? createdAt,
            nutrients: nutrients
        )
    }

    /// Re-snapshots `food`'s current name and label, keeping the amount, and
    /// bumps the Health sync version. Throws, changing nothing, if the
    /// amount can't be related to the new label. A quick calories entry has
    /// no food and keeps the energy the user typed, so it is left alone
    /// (edit it with `setQuickCalories`).
    public func refreshSnapshot(from food: Food) throws(ScalingError) {
        guard !isQuickCalories else { return }
        _ = try ServingScaler.factor(for: amount, basis: food.labelBasis, servings: food.servingSizes)
        name = food.name
        brand = food.brand
        basisData = StoredJSON.encode(food.labelBasis)
        servingSizesData = StoredJSON.encode(food.servingSizes)
        labelNutrientsData = StoredJSON.encode(food.nutrients)
        incompleteNutrientsData = IncompleteNutrients.encode(food.incompleteNutrients)
        self.food = food
        healthSyncVersion += 1
    }
}

/// Why a quick calories helper refused a change.
public enum QuickCaloriesError: Error, Equatable, Sendable {
    /// The entry isn't a quick calories entry (it logs a food, or a food
    /// that was deleted), so its snapshot is never rewritten.
    case notQuickCalories
    /// The value fails `QuickCalories.isValid`.
    case invalid
}

// Quick calories entries: a `FoodEntry` with no food, whose snapshot is the
// energy (and any macros) the user stated, per serving. They are made only
// by `logQuickCalories` and Siri's `log(_:into:…)` (both through
// `makeQuickCalories`), copied by `relog`, and edited only by
// `setQuickCalories`. Nothing here saves: the caller wraps the call in
// `ModelContext.edit(undoManager:_:)`.
extension FoodEntry {
    /// A new, unattached quick calories entry for `value`, which must be
    /// valid. The caller inserts it and sets its meal.
    static func makeQuickCalories(_ value: QuickCalories) -> FoodEntry {
        let entry = FoodEntry(
            name: value.displayName,
            brand: nil,
            basis: value.labelBasis,
            servingSizes: value.servingSizes,
            labelNutrients: value.labelNutrients,
            amount: value.amount
        )
        entry.isQuickCalories = true
        return entry
    }

    /// Logs `value` into `meal` as a quick calories entry: no food, no
    /// brand, a one-serving label with the stated energy and macros, and
    /// the servings eaten. Throws `QuickCaloriesError.invalid`, inserting
    /// nothing, when `value` isn't valid.
    @discardableResult
    public static func logQuickCalories(
        _ value: QuickCalories,
        into meal: Meal,
        createdAt: Date = .now,
        in context: ModelContext
    ) throws(QuickCaloriesError) -> FoodEntry {
        guard value.isValid else { throw .invalid }
        let entry = makeQuickCalories(value)
        entry.createdAt = createdAt
        context.insert(entry)
        entry.meal = meal
        return entry
    }

    /// The quick calories this entry logs, for the edit form; `nil` for an
    /// entry that isn't a quick calories entry.
    public var quickCalories: QuickCalories? {
        guard isQuickCalories else { return nil }
        return QuickCalories(name: name, basis: snapshotBasis, amount: amount, labelNutrients: labelNutrients)
    }

    /// Rewrites a quick calories entry's name, snapshot and amount from
    /// `value`, and bumps the Health sync version once if anything changed.
    /// Throws, changing nothing, `QuickCaloriesError.notQuickCalories` for
    /// any other entry (including a deleted food's, so its snapshot is
    /// never edited) and `.invalid` when `value` isn't valid.
    public func setQuickCalories(_ value: QuickCalories) throws(QuickCaloriesError) {
        guard isQuickCalories, food == nil else { throw .notQuickCalories }
        guard value.isValid else { throw .invalid }
        var changed = false
        if name != value.displayName {
            name = value.displayName
            changed = true
        }
        if brand != nil {
            brand = nil
            changed = true
        }
        if snapshotBasis != value.labelBasis {
            basisData = StoredJSON.encode(value.labelBasis)
            changed = true
        }
        if snapshotServingSizes != value.servingSizes {
            servingSizesData = StoredJSON.encode(value.servingSizes)
            changed = true
        }
        if labelNutrients != value.labelNutrients {
            labelNutrientsData = StoredJSON.encode(value.labelNutrients)
            changed = true
        }
        if !incompleteNutrients.isEmpty {
            incompleteNutrientsData = IncompleteNutrients.encode([])
            changed = true
        }
        if amount != value.amount {
            amountData = StoredJSON.encode(value.amount)
            changed = true
        }
        if changed {
            healthSyncVersion += 1
        }
    }
}

extension Meal {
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

extension PendingHealthDeletion {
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

extension HealthSyncState {
    /// The key the imported weight samples are kept under, beside the query
    /// anchors. It can't clash with a HealthKit type identifier.
    static let importedWeightSamplesKey = "ca.furrypaws.healthtracker.importedWeightSamples"

    /// The Health samples this device imported as weights (HealthCore's
    /// `WeightReconciler.importedSamples`). After an invalid
    /// anchor, only these are pruned, never weights another device imported
    /// and synced here through iCloud. Weights imported before this was kept
    /// aren't in it, so they are never pruned.
    ///
    /// It shares the device-local anchors' storage under a reserved key, so
    /// it needs no schema change, never syncs, isn't backed up, and is saved
    /// together with the weight anchor.
    public var importedWeightSamples: Set<UUID> {
        get {
            StoredJSON.decode([UUID].self, from: anchor(for: Self.importedWeightSamplesKey)).map(Set.init) ?? []
        }
        set {
            guard newValue != importedWeightSamples else { return }
            let sorted = newValue.sorted { $0.uuidString < $1.uuidString }
            setAnchor(newValue.isEmpty ? nil : StoredJSON.encode(sorted), for: Self.importedWeightSamplesKey)
        }
    }
}

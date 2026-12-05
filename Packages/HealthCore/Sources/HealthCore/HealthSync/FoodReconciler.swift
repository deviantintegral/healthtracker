import Foundation

/// A food entry as the reconciliation rules see it.
public struct AppFoodEntrySnapshot: Sendable, Equatable {
    public var id: UUID
    /// Bumped on every edit.
    public var version: Int
    /// The version last written to Health on this device, or `nil` if never.
    public var lastWrittenVersion: Int?
    public var name: String
    public var mealTime: Date
    public var nutrients: NutrientValues

    public init(id: UUID, version: Int, lastWrittenVersion: Int?, name: String, mealTime: Date, nutrients: NutrientValues) {
        self.id = id
        self.version = version
        self.lastWrittenVersion = lastWrittenVersion
        self.name = name
        self.mealTime = mealTime
        self.nutrients = nutrients
    }
}

/// One dietary quantity sample inside a food correlation. The unit is the
/// nutrient's canonical unit; the app maps it to `HKUnit`.
public struct FoodNutrientSample: Equatable, Hashable, Sendable {
    public let healthKitIdentifier: String
    public let unit: NutrientUnit
    public let amount: Double

    public init(healthKitIdentifier: String, unit: NutrientUnit, amount: Double) {
        self.healthKitIdentifier = healthKitIdentifier
        self.unit = unit
        self.amount = amount
    }
}

/// Everything needed to write one food entry to Health as a food correlation.
public struct FoodCorrelationDescription: Equatable, Hashable, Sendable {
    public let syncIdentifier: String
    public let version: Int
    /// The meal time: the correlation's and every sample's start and end date.
    public let date: Date
    public let foodName: String
    /// One sample per known nutrient that HealthKit has a type for, in label order.
    public let samples: [FoodNutrientSample]

    public init(syncIdentifier: String, version: Int, date: Date, foodName: String, samples: [FoodNutrientSample]) {
        self.syncIdentifier = syncIdentifier
        self.version = version
        self.date = date
        self.foodName = foodName
        self.samples = samples
    }

    /// Builds the correlation for a food entry. Nutrients with an unknown
    /// amount or no HealthKit type (trans fat, added sugars) are left out; a
    /// known zero is still written.
    public init(entry: AppFoodEntrySnapshot) {
        self.init(
            syncIdentifier: HealthSyncIdentifier.make(kind: .food, id: entry.id),
            version: entry.version,
            date: entry.mealTime,
            foodName: entry.name,
            samples: entry.nutrients.knownNutrients.compactMap { nutrient in
                guard let identifier = nutrient.healthKitIdentifier, let amount = entry.nutrients[nutrient] else { return nil }
                return FoodNutrientSample(healthKitIdentifier: identifier, unit: nutrient.unit, amount: amount)
            }
        )
    }
}

public enum FoodAction: Equatable, Hashable, Sendable {
    /// Write (or rewrite at a higher version) the entry's food correlation.
    case write(FoodCorrelationDescription)
    /// Delete the app's food correlation (and its samples) with this sync identifier.
    case deleteFromHealth(syncIdentifier: String)
}

/// The food sync rules. Food is write-only: the app never imports food from
/// Health. Pure: callers apply the actions.
public enum FoodReconciler {
    /// App → Health. Writes come first (in `entries` order), then deletions
    /// (in `tombstones` order).
    ///
    /// - An entry is written when never written, or when its version differs
    ///   from the last written one, at the version `HealthSyncVersion.toWrite`
    ///   picks (above the written one after an undo restored an older
    ///   version). The caller stores the written version on the entry.
    /// - Food tombstones (including entries removed with their meal) delete
    ///   by sync identifier; other kinds are ignored.
    public static func reconcileOutgoing(
        entries: [AppFoodEntrySnapshot],
        tombstones: [HealthTombstone]
    ) -> [FoodAction] {
        let writes: [FoodAction] = entries.compactMap { entry in
            guard let version = HealthSyncVersion.toWrite(version: entry.version, lastWritten: entry.lastWrittenVersion) else {
                return nil
            }
            var toWrite = entry
            toWrite.version = version
            return .write(FoodCorrelationDescription(entry: toWrite))
        }
        let deletions: [FoodAction] = tombstones
            .filter { $0.kind == .food }
            .map { .deleteFromHealth(syncIdentifier: $0.syncIdentifier) }
        return writes + deletions
    }

    // MARK: Revoked write access

    /// The dietary types (HealthKit identifiers) this device was allowed to
    /// write before and isn't now. Samples the app wrote of these types
    /// can't be deleted or replaced until access returns, so deleting or
    /// writing a food entry now records them as `FoodLeftovers`.
    ///
    /// HealthKit reports "never allowed" and "turned off later" as the same
    /// denied status, so `remembered` is every type this device has been
    /// allowed to write (`rememberedTypes`). A type never allowed has no
    /// samples to leave behind and is never revoked.
    public static func revokedTypes(remembered: Set<String>, allowed: Set<String>) -> Set<String> {
        remembered.subtracting(allowed)
    }

    /// The dietary types to remember after a pass: every type ever allowed
    /// on this device, including ones turned off since.
    public static func rememberedTypes(remembered: Set<String>, allowed: Set<String>) -> Set<String> {
        remembered.union(allowed)
    }
}

/// One dietary type's sample inside the app's food correlation, deleted on
/// its own by its per-sample sync identifier.
public struct FoodSampleDeletion: Equatable, Hashable, Sendable {
    /// The food correlation's sync identifier.
    public let syncIdentifier: String
    /// The dietary type's HealthKit identifier.
    public let healthKitIdentifier: String

    public init(syncIdentifier: String, healthKitIdentifier: String) {
        self.syncIdentifier = syncIdentifier
        self.healthKitIdentifier = healthKitIdentifier
    }

    /// The sync identifier the sample was written with.
    public var sampleSyncIdentifier: String {
        FoodSampleSyncIdentifier.make(correlation: syncIdentifier, healthKitIdentifier: healthKitIdentifier)
    }
}

/// Dietary samples this device may have left in Health: a food entry was
/// deleted, or rewritten, while the user had turned off writing one of the
/// types this device used to write. HealthKit only lets an app delete or
/// replace samples of types it may write, so the old samples stay until
/// access returns.
///
/// The record is per device, since write access is per device. Every
/// revoked type is recorded for the entry, not only the nutrients it held:
/// a deleted entry's last correlation is unknown, and deleting a sample that
/// doesn't exist is harmless.
public struct FoodLeftovers: Codable, Equatable, Sendable {
    /// Dietary HealthKit identifiers, keyed by food correlation sync identifier.
    public private(set) var types: [String: Set<String>]

    public init(types: [String: Set<String>] = [:]) {
        self.types = types.filter { !$0.value.isEmpty }
    }

    public var isEmpty: Bool { types.isEmpty }

    /// Records that the entry with this sync identifier may have samples of
    /// `revoked` types left in Health, merged with what is already recorded.
    public mutating func record(syncIdentifier: String, revoked: Set<String>) {
        guard !revoked.isEmpty else { return }
        types[syncIdentifier, default: []].formUnion(revoked)
    }

    /// The sample deletions due now: every recorded type in `allowed`, by
    /// sync identifier and then type identifier. After a deletion succeeds,
    /// `remove` it, and rewrite the entry if it still exists, so a type that
    /// is back gets the entry's current value.
    public func due(allowed: Set<String>) -> [FoodSampleDeletion] {
        types.keys.sorted().flatMap { syncIdentifier in
            types[syncIdentifier, default: []].intersection(allowed).sorted().map {
                FoodSampleDeletion(syncIdentifier: syncIdentifier, healthKitIdentifier: $0)
            }
        }
    }

    /// Forgets a type's leftover once its sample is deleted.
    public mutating func remove(_ deletion: FoodSampleDeletion) {
        guard var remaining = types[deletion.syncIdentifier] else { return }
        remaining.remove(deletion.healthKitIdentifier)
        types[deletion.syncIdentifier] = remaining.isEmpty ? nil : remaining
    }
}

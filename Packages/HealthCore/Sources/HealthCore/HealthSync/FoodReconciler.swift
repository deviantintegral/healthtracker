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
}

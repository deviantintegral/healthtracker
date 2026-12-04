import Foundation
import HealthCore
import SwiftData

/// HealthTracker's current data model.
///
/// SchemaV5 adds `Food.isFavorite`, so favourite foods sync with the rest
/// of the data. It is additive: SchemaV4 stores migrate with a lightweight
/// stage, and their foods read as not favourite. The rest is as in
/// SchemaV4, including the device-local `HealthSyncState`, which is stored
/// in its own configuration that never mirrors to CloudKit (see
/// `HealthStoreContainer`).
///
/// Every model follows the CloudKit mirroring rules: no unique attributes,
/// every stored property optional or defaulted, every relationship optional
/// with an inverse, and no `.deny` delete rules.
public enum SchemaV5: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(5, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        mainStoreModels + deviceLocalModels
    }

    /// Models in the main store, which mirrors to CloudKit when sync is on.
    static var mainStoreModels: [any PersistentModel.Type] {
        [Food.self, Meal.self, FoodEntry.self, WeightEntry.self, CalorieGoal.self, DailyActivity.self, PendingHealthDeletion.self]
    }

    /// Models in the device-local store, which never mirrors to CloudKit.
    static var deviceLocalModels: [any PersistentModel.Type] {
        [HealthSyncState.self]
    }

    /// A reusable food with its label's nutrition information.
    @Model
    public final class Food {
        public var name: String = ""
        public var brand: String?
        public var notes: String?
        var labelBasisData: Data?
        var servingSizesData: Data?
        var nutrientsData: Data?
        public var createdAt: Date = Date.now
        public var modifiedAt: Date = Date.now
        /// A small JPEG of the product front, kept from a label scan. Stored
        /// outside the database file (a CloudKit asset when sync is on).
        @Attribute(.externalStorage) public var thumbnailData: Data?
        /// Starred by the user, to keep it at the top of the Add Food picker.
        public var isFavorite: Bool = false

        /// Deleting a food keeps its logged entries (they hold snapshots).
        @Relationship(deleteRule: .nullify, inverse: \FoodEntry.food)
        public var entries: [FoodEntry]? = []

        public init(
            name: String,
            brand: String? = nil,
            notes: String? = nil,
            labelBasis: LabelBasis = .per100Grams,
            servingSizes: [ServingSize] = [],
            nutrients: NutrientValues = NutrientValues()
        ) {
            self.name = name
            self.brand = brand
            self.notes = notes
            self.labelBasisData = StoredJSON.encode(labelBasis)
            self.servingSizesData = StoredJSON.encode(servingSizes)
            self.nutrientsData = StoredJSON.encode(nutrients)
        }

        /// What the nutrient values refer to.
        public var labelBasis: LabelBasis {
            get { StoredJSON.decode(LabelBasis.self, from: labelBasisData) ?? .per100Grams }
            set { labelBasisData = StoredJSON.encode(newValue) }
        }

        /// Named serving sizes besides the label's own serving.
        public var servingSizes: [ServingSize] {
            get { StoredJSON.decode([ServingSize].self, from: servingSizesData) ?? [] }
            set { servingSizesData = StoredJSON.encode(newValue) }
        }

        /// Nutrients as the label states them, for `labelBasis`.
        public var nutrients: NutrientValues {
            get { StoredJSON.decode(NutrientValues.self, from: nutrientsData) ?? NutrientValues() }
            set { nutrientsData = StoredJSON.encode(newValue) }
        }
    }

    /// An eating occasion. Several meals of the same type per day are fine.
    @Model
    public final class Meal {
        public var timestamp: Date = Date.now
        /// The time zone at logging time; decides which day the meal is on.
        public var timeZoneIdentifier: String = TimeZone.current.identifier
        var mealTypeRaw: String = MealType.snack.rawValue
        public var note: String?

        @Relationship(deleteRule: .cascade, inverse: \FoodEntry.meal)
        public var entries: [FoodEntry]? = []

        public init(timestamp: Date = .now, timeZone: TimeZone = .current, mealType: MealType? = nil, note: String? = nil) {
            self.timestamp = timestamp
            self.timeZoneIdentifier = timeZone.identifier
            let hour = Self.hour(of: timestamp, in: timeZone)
            self.mealTypeRaw = (mealType ?? MealType.default(forHour: hour)).rawValue
            self.note = note
        }

        public var mealType: MealType {
            get { MealType(rawValue: mealTypeRaw) ?? .snack }
            set { mealTypeRaw = newValue.rawValue }
        }

        public var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .current }

        public var loggedDay: LoggedDay { LoggedDay(date: timestamp, timeZone: timeZone) }

        /// Entries in the order they were logged.
        public var sortedEntries: [FoodEntry] { (entries ?? []).sorted { $0.createdAt < $1.createdAt } }

        public var nutrients: NutrientValues { (entries ?? []).reduce(NutrientValues()) { $0 + $1.nutrients } }

        static func hour(of date: Date, in timeZone: TimeZone) -> Int {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            return calendar.component(.hour, from: date)
        }
    }

    /// A logged amount of a food. It snapshots the food's name and label at
    /// log time, so editing or deleting the food never changes history.
    @Model
    public final class FoodEntry {
        var amountData: Data?
        public var name: String = ""
        public var brand: String?
        var basisData: Data?
        var servingSizesData: Data?
        var labelNutrientsData: Data?
        public var createdAt: Date = Date.now
        /// Stable identity for Apple Health. Rows from V2 get theirs in the
        /// V2 → V3 migration stage.
        public var syncID: UUID = UUID()
        /// Increases whenever the amount, snapshot or meal time changes, so
        /// Health replaces the samples it wrote. The version last written to
        /// Health is device-local, in `HealthSyncState`.
        public var healthSyncVersion: Int = 1

        public var food: Food?
        public var meal: Meal?

        init(name: String, brand: String?, basis: LabelBasis, servingSizes: [ServingSize], labelNutrients: NutrientValues, amount: EntryAmount) {
            self.syncID = UUID()
            self.name = name
            self.brand = brand
            self.basisData = StoredJSON.encode(basis)
            self.servingSizesData = StoredJSON.encode(servingSizes)
            self.labelNutrientsData = StoredJSON.encode(labelNutrients)
            self.amountData = StoredJSON.encode(amount)
        }

        /// Snapshots `food` for `amount`. Throws if the amount can't be
        /// related to the food's label (for example grams with no serving
        /// weight). The caller inserts the entry and sets its meal.
        public static func make(food: Food, amount: EntryAmount) throws(ScalingError) -> FoodEntry {
            _ = try ServingScaler.factor(for: amount, basis: food.labelBasis, servings: food.servingSizes)
            let entry = FoodEntry(
                name: food.name,
                brand: food.brand,
                basis: food.labelBasis,
                servingSizes: food.servingSizes,
                labelNutrients: food.nutrients,
                amount: amount
            )
            entry.food = food
            return entry
        }

        public var amount: EntryAmount {
            StoredJSON.decode(EntryAmount.self, from: amountData) ?? .servings(1, servingName: "")
        }

        /// Changes the amount, re-scaling from the snapshot taken at log
        /// time, and bumps the Health sync version if the amount changed.
        public func setAmount(_ amount: EntryAmount) throws(ScalingError) {
            _ = try ServingScaler.factor(for: amount, basis: snapshotBasis, servings: snapshotServingSizes)
            guard amount != self.amount else { return }
            amountData = StoredJSON.encode(amount)
            healthSyncVersion += 1
        }

        public var snapshotBasis: LabelBasis {
            StoredJSON.decode(LabelBasis.self, from: basisData) ?? .per100Grams
        }

        public var snapshotServingSizes: [ServingSize] {
            StoredJSON.decode([ServingSize].self, from: servingSizesData) ?? []
        }

        /// The label's values as they were when the entry was logged.
        public var labelNutrients: NutrientValues {
            StoredJSON.decode(NutrientValues.self, from: labelNutrientsData) ?? NutrientValues()
        }

        /// Nutrients for the amount eaten. Empty if the stored amount no
        /// longer scales (which `setAmount` prevents).
        public var nutrients: NutrientValues {
            guard let factor = try? ServingScaler.factor(for: amount, basis: snapshotBasis, servings: snapshotServingSizes) else {
                return NutrientValues()
            }
            return labelNutrients.scaled(by: factor)
        }
    }

    /// A body weight measurement, entered in the app or imported from
    /// Apple Health.
    @Model
    public final class WeightEntry {
        /// Where a weight came from.
        public enum Origin: String, Sendable, CaseIterable {
            /// Entered in HealthTracker. The app writes it to Health.
            case app
            /// Imported from another Health source. Read-only in the app.
            case health
        }

        public var timestamp: Date = Date.now
        public var kilograms: Double = 0
        public var note: String?
        /// Stable identity for Apple Health. Rows from V2 get theirs in the
        /// V2 → V3 migration stage.
        public var syncID: UUID = UUID()
        /// Increases on every user edit, so Health replaces the sample. The
        /// version last written to Health is device-local, in
        /// `HealthSyncState`.
        public var healthSyncVersion: Int = 1
        var originRaw: String = Origin.app.rawValue
        /// For Health-origin entries, the source name shown to the user.
        public var healthSourceName: String?
        /// For Health-origin entries, the HealthKit sample's UUID.
        public var healthSampleUUID: UUID?

        public init(timestamp: Date = .now, kilograms: Double, note: String? = nil) {
            self.syncID = UUID()
            self.timestamp = timestamp
            self.kilograms = kilograms
            self.note = note
        }

        public var origin: Origin {
            get { Origin(rawValue: originRaw) ?? .app }
            set { originRaw = newValue.rawValue }
        }
    }

    /// A daily calorie goal from `effectiveFrom` onwards. Changing the goal
    /// adds a record, so past days keep the goal they had.
    @Model
    public final class CalorieGoal {
        /// Start of the effective day, in `timeZoneIdentifier`.
        public var effectiveFrom: Date = Date.now
        public var timeZoneIdentifier: String = TimeZone.current.identifier
        public var kilocalories: Double = 0
        public var createdAt: Date = Date.now

        public init(effectiveFrom day: LoggedDay, timeZone: TimeZone = .current, kilocalories: Double) {
            self.effectiveFrom = day.start(in: timeZone)
            self.timeZoneIdentifier = timeZone.identifier
            self.kilocalories = kilocalories
        }

        public var effectiveDay: LoggedDay {
            LoggedDay(date: effectiveFrom, timeZone: TimeZone(identifier: timeZoneIdentifier) ?? .current)
        }

        public var record: GoalRecord {
            GoalRecord(effectiveFrom: effectiveDay, kilocalories: kilocalories, recordedAt: createdAt)
        }
    }

    /// One day's Active Energy total, written by the HealthKit importer.
    /// Write it only through `DailyActivityStore.upsert`, which merges
    /// duplicates that concurrent devices can create.
    @Model
    public final class DailyActivity {
        /// Start of the day, in `timeZoneIdentifier`.
        public var day: Date = Date.now
        public var timeZoneIdentifier: String = TimeZone.current.identifier
        public var activeKilocalories: Double = 0
        public var updatedAt: Date = Date.now

        init(day: LoggedDay, timeZone: TimeZone, activeKilocalories: Double) {
            self.day = day.start(in: timeZone)
            self.timeZoneIdentifier = timeZone.identifier
            self.activeKilocalories = activeKilocalories
        }

        public var loggedDay: LoggedDay {
            LoggedDay(date: day, timeZone: TimeZone(identifier: timeZoneIdentifier) ?? .current)
        }
    }

    /// A synced tombstone. When an app-written record is deleted, whichever
    /// HealthKit device syncs next deletes its Health samples by sync
    /// identifier and then removes the tombstone.
    @Model
    public final class PendingHealthDeletion {
        /// The deleted record's type. Raw values match HealthCore's sync
        /// identifier kinds.
        public enum Kind: String, Sendable, CaseIterable {
            case weight
            case food
        }

        /// The Health sync identifier of the deleted record.
        public var syncIdentifier: String = ""
        var kindRaw: String = Kind.weight.rawValue
        public var createdAt: Date = Date.now

        public init(syncIdentifier: String, kind: Kind) {
            self.syncIdentifier = syncIdentifier
            self.kindRaw = kind.rawValue
        }

        public var kind: Kind {
            get { Kind(rawValue: kindRaw) ?? .weight }
            set { kindRaw = newValue.rawValue }
        }
    }

    /// Device-local Health sync state: HealthKit query anchors, the version
    /// last written to Health for each record, whether the user connected
    /// Apple Health, and when sync last ran. These describe this device's
    /// own sync passes, so this model lives in its own configuration that
    /// never mirrors to CloudKit. Only the sync engine writes the written
    /// versions, so the user's undo never rolls them back. Get it with
    /// `current(in:)`.
    @Model
    public final class HealthSyncState {
        /// Archived HealthKit query anchors as JSON, keyed by the HealthKit
        /// type identifier's raw value.
        var anchorsData: Data?
        /// The version this device last wrote to Health for each record, as
        /// JSON keyed by Health sync identifier. It lives here rather than on
        /// the synced records so the user's undo (which reverts a record's
        /// stored properties) never rolls it back, and an undone edit is
        /// still seen as differing from what Health holds.
        var writtenVersionsData: Data?
        public var isConnected: Bool = false
        public var lastSyncDate: Date?

        init() {}

        /// The archived anchor for a HealthKit type; `nil` before its first
        /// sync.
        public func anchor(for typeIdentifier: String) -> Data? {
            anchors[typeIdentifier]
        }

        /// Stores the anchor for a HealthKit type, or clears it with `nil`.
        public func setAnchor(_ anchor: Data?, for typeIdentifier: String) {
            var updated = anchors
            updated[typeIdentifier] = anchor
            anchorsData = StoredJSON.encode(updated)
        }

        private var anchors: [String: Data] {
            StoredJSON.decode([String: Data].self, from: anchorsData) ?? [:]
        }

        /// The version this device last wrote to Health for a sync
        /// identifier; `nil` if it never wrote it (or its Health samples were
        /// deleted since).
        public func writtenVersion(for syncIdentifier: String) -> Int? {
            writtenVersions[syncIdentifier]
        }

        /// Records that this device wrote `version` to Health for a sync
        /// identifier.
        public func setWrittenVersion(_ version: Int, for syncIdentifier: String) {
            var updated = writtenVersions
            guard updated[syncIdentifier] != version else { return }
            updated[syncIdentifier] = version
            writtenVersionsData = StoredJSON.encode(updated)
        }

        /// Forgets the written version for a sync identifier, once its Health
        /// samples are deleted. A record restored later is written again.
        public func removeWrittenVersion(for syncIdentifier: String) {
            var updated = writtenVersions
            guard updated.removeValue(forKey: syncIdentifier) != nil else { return }
            writtenVersionsData = StoredJSON.encode(updated)
        }

        /// Every written version, keyed by sync identifier.
        public var writtenVersions: [String: Int] {
            StoredJSON.decode([String: Int].self, from: writtenVersionsData) ?? [:]
        }

        /// This device's state, inserted on first use.
        public static func current(in context: ModelContext) throws -> HealthSyncState {
            if let state = try context.fetch(FetchDescriptor<HealthSyncState>()).first {
                return state
            }
            let state = HealthSyncState()
            context.insert(state)
            return state
        }
    }
}

public typealias Food = SchemaV5.Food
public typealias Meal = SchemaV5.Meal
public typealias FoodEntry = SchemaV5.FoodEntry
public typealias WeightEntry = SchemaV5.WeightEntry
public typealias CalorieGoal = SchemaV5.CalorieGoal
public typealias DailyActivity = SchemaV5.DailyActivity
public typealias PendingHealthDeletion = SchemaV5.PendingHealthDeletion
public typealias HealthSyncState = SchemaV5.HealthSyncState

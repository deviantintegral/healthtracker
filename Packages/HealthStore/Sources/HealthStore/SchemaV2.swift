import Foundation
import HealthCore
import SwiftData

/// HealthTracker's data model.
///
/// SchemaV2 replaced the temporary probe schema (V1) outright, a one-time
/// exception allowed because no data had reached CloudKit production. From
/// here on, schema changes are additive and go through a new version.
///
/// Every model follows the CloudKit mirroring rules: no unique attributes,
/// every stored property optional or defaulted, every relationship optional
/// with an inverse, and no `.deny` delete rules.
public enum SchemaV2: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [Food.self, Meal.self, FoodEntry.self, WeightEntry.self, CalorieGoal.self, DailyActivity.self]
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

        public var food: Food?
        public var meal: Meal?

        init(name: String, brand: String?, basis: LabelBasis, servingSizes: [ServingSize], labelNutrients: NutrientValues, amount: EntryAmount) {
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

        /// Changes the amount, re-scaling from the snapshot taken at log time.
        public func setAmount(_ amount: EntryAmount) throws(ScalingError) {
            _ = try ServingScaler.factor(for: amount, basis: snapshotBasis, servings: snapshotServingSizes)
            amountData = StoredJSON.encode(amount)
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

    /// A body weight measurement. App-only for now; the HealthKit plan adds
    /// its source fields additively.
    @Model
    public final class WeightEntry {
        public var timestamp: Date = Date.now
        public var kilograms: Double = 0
        public var note: String?

        public init(timestamp: Date = .now, kilograms: Double, note: String? = nil) {
            self.timestamp = timestamp
            self.kilograms = kilograms
            self.note = note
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
}

public typealias Food = SchemaV2.Food
public typealias Meal = SchemaV2.Meal
public typealias FoodEntry = SchemaV2.FoodEntry
public typealias WeightEntry = SchemaV2.WeightEntry
public typealias CalorieGoal = SchemaV2.CalorieGoal
public typealias DailyActivity = SchemaV2.DailyActivity

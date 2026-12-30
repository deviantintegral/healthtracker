import Foundation
import HealthCore
import SwiftData

/// HealthTracker's current data model.
///
/// SchemaV18 adds daily nutrient goals (`NutrientGoal`): a protein amount to
/// reach and a sodium amount to stay under. It is additive: SchemaV17 stores
/// migrate with a lightweight stage and start with no nutrient goals, and an
/// older app ignores them.
///
/// Every main-store attribute is encrypted in iCloud
/// (`.allowsCloudEncryption`), as SchemaV16 describes. A new attribute must
/// be encrypted from the start, because that can't change once the field is
/// in the Production schema (`CloudEncryptionTests` checks). `Food.name`
/// keeps its `hashModifier` from SchemaV16.
///
/// Every model follows the CloudKit mirroring rules: no unique attributes,
/// every stored property optional or defaulted, every relationship optional
/// with an inverse, and no `.deny` delete rules.
public enum SchemaV18: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(18, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        mainStoreModels + deviceLocalModels
    }

    /// Models in the main store, which mirrors to CloudKit when sync is on.
    static var mainStoreModels: [any PersistentModel.Type] {
        [Food.self, RecipeIngredient.self, Meal.self, FoodEntry.self, WeightEntry.self, CalorieGoal.self, DailyActivity.self, PendingHealthDeletion.self, PendingScan.self, WeightGoal.self, UserProfile.self, RestaurantMenu.self, NutrientGoal.self]
    }

    /// Models in the device-local store, which never mirrors to CloudKit.
    static var deviceLocalModels: [any PersistentModel.Type] {
        [HealthSyncState.self]
    }

    /// A reusable food with its label's nutrition information. A recipe is
    /// a food with `recipeServings` set: its label fields hold nutrition per
    /// serving, derived from its ingredients by `RecipeStore`.
    @Model
    public final class Food {
        @Attribute(.allowsCloudEncryption, hashModifier: "SchemaV16") public var name: String = ""
        @Attribute(.allowsCloudEncryption) public var brand: String?
        @Attribute(.allowsCloudEncryption) public var notes: String?
        @Attribute(.allowsCloudEncryption) var labelBasisData: Data?
        @Attribute(.allowsCloudEncryption) var servingSizesData: Data?
        @Attribute(.allowsCloudEncryption) var nutrientsData: Data?
        @Attribute(.allowsCloudEncryption) public var createdAt: Date = Date.now
        @Attribute(.allowsCloudEncryption) public var modifiedAt: Date = Date.now
        /// A JPEG of the product front, kept from a label scan, or a recipe's
        /// photo: up to 1024 px for photos saved after SchemaV12, 512 px
        /// before. Stored outside the database file (a CloudKit asset when
        /// sync is on).
        @Attribute(.externalStorage, .allowsCloudEncryption) public var thumbnailData: Data?
        /// The scanned nutrition panel, a JPEG of up to 1024 px, kept from a
        /// label scan; `nil` for recipes and foods saved before SchemaV12.
        /// Stored outside the database file (a CloudKit asset when sync is on).
        @Attribute(.externalStorage, .allowsCloudEncryption) public var panelPhotoData: Data?
        /// Starred by the user, to keep it at the top of the Add Food picker.
        @Attribute(.allowsCloudEncryption) public var isFavorite: Bool = false
        /// How many servings the recipe makes. Set only on recipes, so it
        /// also marks a food as a recipe.
        @Attribute(.allowsCloudEncryption) public internal(set) var recipeServings: Double?
        /// The finished dish's weight, if the user weighed it, so a portion
        /// can be logged in grams.
        @Attribute(.allowsCloudEncryption) public internal(set) var recipeCookedWeightGrams: Double?
        /// Nutrients whose values are partial sums (some of a recipe's
        /// ingredients don't state them), as a JSON array of raw values.
        @Attribute(.allowsCloudEncryption) var incompleteNutrientsData: Data?
        /// The ID of the bundled reference food this food was copied from,
        /// such as `cnf:1696`; `nil` for the user's own foods. Set only by
        /// `ReferenceFoodStore`, so the next use of that reference food
        /// reuses this copy.
        @Attribute(.allowsCloudEncryption) public internal(set) var referenceID: String?
        /// The 14-digit GTIN of the packaged product this food was saved
        /// from (scanned, or saved from a scan's draft), so scanning it
        /// again finds this food. `nil` for foods without a barcode. Find
        /// foods by barcode with `BarcodeFoodStore`.
        @Attribute(.allowsCloudEncryption) public var barcode: String?
        /// How much the user likes the recipe: whole stars from 1 to 5
        /// (`RecipeRating`), or `nil` when unrated. Set only on recipes, by
        /// `RecipeStore.save` and a backup restore.
        @Attribute(.allowsCloudEncryption) public internal(set) var rating: Int?
        /// The recipe's method, as plain text steps; `nil` when it has none.
        /// Set only on recipes, by `RecipeStore.save`.
        @Attribute(.allowsCloudEncryption) public internal(set) var recipeMethod: String?
        /// The link the recipe came from, stored exactly as the recipe
        /// editor shows it; `nil` when it has none. Set only on recipes, by
        /// `RecipeStore.save`.
        @Attribute(.allowsCloudEncryption) public internal(set) var recipeSourceURL: String?
        /// The restaurant menu item this food was copied from
        /// (`RestaurantMenuItem.itemID(menuIdentifier:)`), so the next use of
        /// that item reuses this copy; `nil` for every other food. The menu
        /// may have changed or been deleted since.
        @Attribute(.allowsCloudEncryption) public internal(set) var menuItemID: String?

        /// Deleting a food keeps its logged entries (they hold snapshots).
        @Relationship(deleteRule: .nullify, inverse: \FoodEntry.food)
        public var entries: [FoodEntry]? = []

        /// A recipe's ingredients, deleted with it. Use `sortedIngredients`
        /// for the recipe's order.
        @Relationship(deleteRule: .cascade, inverse: \RecipeIngredient.recipe)
        public var ingredients: [RecipeIngredient]? = []

        /// Recipe ingredients made from this food. Deleting the food keeps
        /// them (and so the recipes' nutrition) through their snapshots.
        @Relationship(deleteRule: .nullify, inverse: \RecipeIngredient.food)
        public var usedIn: [RecipeIngredient]? = []

        /// Label scans offering a correction to this food, deleted with it.
        @Relationship(deleteRule: .cascade, inverse: \PendingScan.food)
        public var pendingScans: [PendingScan]? = []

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

        /// Nutrients whose values are lower bounds. Empty for label foods.
        public internal(set) var incompleteNutrients: Set<Nutrient> {
            get { IncompleteNutrients.decode(incompleteNutrientsData) }
            set { incompleteNutrientsData = IncompleteNutrients.encode(newValue) }
        }

        public var isRecipe: Bool { recipeServings != nil }

        /// A recipe's ingredients in the recipe's order, leaving out rows
        /// deleted in this context but not saved yet.
        public var sortedIngredients: [RecipeIngredient] {
            (ingredients ?? []).filter { !$0.isDeleted }.sorted { ($0.position, $0.createdAt) < ($1.position, $1.createdAt) }
        }
    }

    /// One ingredient of a recipe: an amount of a food, with a snapshot of
    /// that food's label taken whenever the recipe is recalculated. If the
    /// food is deleted the row stays, and the recipe keeps its nutrition
    /// from the snapshot. Write it only through `RecipeStore`.
    @Model
    public final class RecipeIngredient {
        @Attribute(.allowsCloudEncryption) var amountData: Data?
        /// The ingredient's place in the recipe, from 0.
        @Attribute(.allowsCloudEncryption) public internal(set) var position: Int = 0
        @Attribute(.allowsCloudEncryption) var name: String = ""
        @Attribute(.allowsCloudEncryption) var brand: String?
        @Attribute(.allowsCloudEncryption) var basisData: Data?
        @Attribute(.allowsCloudEncryption) var servingSizesData: Data?
        @Attribute(.allowsCloudEncryption) var nutrientsData: Data?
        @Attribute(.allowsCloudEncryption) var incompleteNutrientsData: Data?
        @Attribute(.allowsCloudEncryption) public internal(set) var createdAt: Date = Date.now

        /// The recipe this row belongs to.
        public internal(set) var recipe: Food?
        /// The food this row measures; `nil` once that food is deleted.
        public internal(set) var food: Food?

        init(snapshot: IngredientSnapshot, amount: EntryAmount, position: Int) {
            self.position = position
            self.amountData = StoredJSON.encode(amount)
            self.name = snapshot.name
            self.brand = snapshot.brand
            self.basisData = StoredJSON.encode(snapshot.basis)
            self.servingSizesData = StoredJSON.encode(snapshot.servingSizes)
            self.nutrientsData = StoredJSON.encode(snapshot.nutrients)
            self.incompleteNutrientsData = IncompleteNutrients.encode(snapshot.incomplete)
        }

        public internal(set) var amount: EntryAmount {
            get { StoredJSON.decode(EntryAmount.self, from: amountData) ?? .servings(1, servingName: "") }
            set { amountData = StoredJSON.encode(newValue) }
        }

        /// The food's label as it was when the recipe was last calculated.
        public internal(set) var snapshot: IngredientSnapshot {
            get {
                IngredientSnapshot(
                    name: name,
                    brand: brand,
                    basis: StoredJSON.decode(LabelBasis.self, from: basisData) ?? .per100Grams,
                    servingSizes: StoredJSON.decode([ServingSize].self, from: servingSizesData) ?? [],
                    nutrients: StoredJSON.decode(NutrientValues.self, from: nutrientsData) ?? NutrientValues(),
                    incomplete: IncompleteNutrients.decode(incompleteNutrientsData)
                )
            }
            set {
                name = newValue.name
                brand = newValue.brand
                basisData = StoredJSON.encode(newValue.basis)
                servingSizesData = StoredJSON.encode(newValue.servingSizes)
                nutrientsData = StoredJSON.encode(newValue.nutrients)
                incompleteNutrientsData = IncompleteNutrients.encode(newValue.incomplete)
            }
        }
    }

    /// An eating occasion. Several meals of the same type per day are fine.
    @Model
    public final class Meal {
        @Attribute(.allowsCloudEncryption) public var timestamp: Date = Date.now
        /// The time zone at logging time; decides which day the meal is on.
        @Attribute(.allowsCloudEncryption) public var timeZoneIdentifier: String = TimeZone.current.identifier
        @Attribute(.allowsCloudEncryption) var mealTypeRaw: String = MealType.snack.rawValue
        @Attribute(.allowsCloudEncryption) public var note: String?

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
        @Attribute(.allowsCloudEncryption) var amountData: Data?
        @Attribute(.allowsCloudEncryption) public var name: String = ""
        @Attribute(.allowsCloudEncryption) public var brand: String?
        @Attribute(.allowsCloudEncryption) var basisData: Data?
        @Attribute(.allowsCloudEncryption) var servingSizesData: Data?
        @Attribute(.allowsCloudEncryption) var labelNutrientsData: Data?
        @Attribute(.allowsCloudEncryption) public var createdAt: Date = Date.now
        /// Stable identity for Apple Health. Rows from V2 get theirs in the
        /// V2 → V3 migration stage.
        @Attribute(.allowsCloudEncryption) public var syncID: UUID = UUID()
        /// Increases whenever the amount, snapshot or meal time changes, so
        /// Health replaces the samples it wrote. The version last written to
        /// Health is device-local, in `HealthSyncState`.
        @Attribute(.allowsCloudEncryption) public var healthSyncVersion: Int = 1
        /// Nutrients the logged food recorded as partial sums (a recipe
        /// whose ingredients didn't all state them), copied at log time as
        /// a JSON array of raw values, so the day's totals flag them.
        @Attribute(.allowsCloudEncryption) var incompleteNutrientsData: Data?
        /// A calories-only entry with no Food, written only by the quick
        /// calories helpers. Its snapshot is the energy (and any macros) the
        /// user typed, per serving.
        @Attribute(.allowsCloudEncryption) public var isQuickCalories: Bool = false

        public var food: Food?
        public var meal: Meal?

        init(
            name: String,
            brand: String?,
            basis: LabelBasis,
            servingSizes: [ServingSize],
            labelNutrients: NutrientValues,
            incompleteNutrients: Set<Nutrient> = [],
            amount: EntryAmount
        ) {
            self.syncID = UUID()
            self.name = name
            self.brand = brand
            self.basisData = StoredJSON.encode(basis)
            self.servingSizesData = StoredJSON.encode(servingSizes)
            self.labelNutrientsData = StoredJSON.encode(labelNutrients)
            self.incompleteNutrientsData = IncompleteNutrients.encode(incompleteNutrients)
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
                incompleteNutrients: food.incompleteNutrients,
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

        /// Nutrients whose snapshot values are lower bounds.
        public var incompleteNutrients: Set<Nutrient> {
            IncompleteNutrients.decode(incompleteNutrientsData)
        }

        /// The nutrients eaten with their incomplete list, for the day's
        /// totals.
        public var loggedNutrition: LoggedNutrition {
            LoggedNutrition(nutrients: nutrients, incomplete: incompleteNutrients)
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

        @Attribute(.allowsCloudEncryption) public var timestamp: Date = Date.now
        @Attribute(.allowsCloudEncryption) public var kilograms: Double = 0
        @Attribute(.allowsCloudEncryption) public var note: String?
        /// Stable identity for Apple Health. Rows from V2 get theirs in the
        /// V2 → V3 migration stage.
        @Attribute(.allowsCloudEncryption) public var syncID: UUID = UUID()
        /// Increases on every user edit, so Health replaces the sample. The
        /// version last written to Health is device-local, in
        /// `HealthSyncState`.
        @Attribute(.allowsCloudEncryption) public var healthSyncVersion: Int = 1
        @Attribute(.allowsCloudEncryption) var originRaw: String = Origin.app.rawValue
        /// For Health-origin entries, the source name shown to the user.
        @Attribute(.allowsCloudEncryption) public var healthSourceName: String?
        /// For Health-origin entries, the HealthKit sample's UUID.
        @Attribute(.allowsCloudEncryption) public var healthSampleUUID: UUID?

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
        @Attribute(.allowsCloudEncryption) public var effectiveFrom: Date = Date.now
        @Attribute(.allowsCloudEncryption) public var timeZoneIdentifier: String = TimeZone.current.identifier
        @Attribute(.allowsCloudEncryption) public var kilocalories: Double = 0
        @Attribute(.allowsCloudEncryption) public var createdAt: Date = Date.now
        /// `CalorieGoalSource`'s stored value: nil for a goal entered by
        /// hand (and every goal from before sources were recorded). Written
        /// only by `CalorieGoal.set`.
        @Attribute(.allowsCloudEncryption) public var sourceRaw: String?

        public init(effectiveFrom day: LoggedDay, timeZone: TimeZone = .current, kilocalories: Double, source: CalorieGoalSource = .entered) {
            self.effectiveFrom = day.start(in: timeZone)
            self.timeZoneIdentifier = timeZone.identifier
            self.kilocalories = kilocalories
            self.sourceRaw = source.storedValue
        }

        /// How the goal was set.
        public var source: CalorieGoalSource {
            CalorieGoalSource(storedValue: sourceRaw)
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
        @Attribute(.allowsCloudEncryption) public var day: Date = Date.now
        @Attribute(.allowsCloudEncryption) public var timeZoneIdentifier: String = TimeZone.current.identifier
        @Attribute(.allowsCloudEncryption) public var activeKilocalories: Double = 0
        @Attribute(.allowsCloudEncryption) public var updatedAt: Date = Date.now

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
        @Attribute(.allowsCloudEncryption) public var syncIdentifier: String = ""
        @Attribute(.allowsCloudEncryption) var kindRaw: String = Kind.weight.rawValue
        @Attribute(.allowsCloudEncryption) public var createdAt: Date = Date.now

        public init(syncIdentifier: String, kind: Kind) {
            self.syncIdentifier = syncIdentifier
            self.kindRaw = kind.rawValue
        }

        public var kind: Kind {
            get { Kind(rawValue: kindRaw) ?? .weight }
            set { kindRaw = newValue.rawValue }
        }
    }

    /// A label scan waiting for the user: a scan queued or running in the
    /// background, or its finished result waiting for review. It syncs
    /// with its photos, so a scan taken on one device can be reviewed on
    /// another; the photos are deleted with it once the user reviews it.
    ///
    /// Only the device that took the photos (`deviceID`) runs it; others
    /// show it as scanning on another device until the result syncs. AI
    /// output in `resultData` is never saved on its own: a correction is
    /// applied, or a draft saved, only when the user chooses. Write it only
    /// through the helpers in `PendingScans.swift`.
    @Model
    public final class PendingScan {
        public enum State: String, Sendable, CaseIterable {
            /// Queued on the capturing device.
            case waiting
            /// Being read on the capturing device.
            case scanning
            /// Read; `result` holds the draft or the reason it couldn't be.
            case ready
            /// The scan failed; it can be scanned again.
            case failed
        }

        @Attribute(.allowsCloudEncryption) public var createdAt: Date = Date.now
        @Attribute(.allowsCloudEncryption) public var modifiedAt: Date = Date.now
        /// The installation that took the photos and runs the scan.
        @Attribute(.allowsCloudEncryption) public var deviceID: String?
        /// The scanned barcode's GTIN-14, if any. A draft saved from this
        /// scan keeps it as the food's barcode.
        @Attribute(.allowsCloudEncryption) public var barcode: String?
        /// Whether this scan checks an existing food (`food`) rather than
        /// making a new one. Stored, so a correction whose food hasn't
        /// synced yet doesn't read as a draft.
        @Attribute(.allowsCloudEncryption) public var isCorrection: Bool = false
        /// The food a correction is for.
        public var food: Food?
        /// The product front, as a JPEG. Stored outside the database file
        /// (a CloudKit asset when sync is on).
        @Attribute(.externalStorage, .allowsCloudEncryption) public var frontPhotoData: Data?
        /// The nutrition panel, as a JPEG.
        @Attribute(.externalStorage, .allowsCloudEncryption) public var panelPhotoData: Data?
        @Attribute(.allowsCloudEncryption) var stateRaw: String = State.waiting.rawValue
        /// The scan's `PendingScanResult` as JSON, once it has run.
        @Attribute(.allowsCloudEncryption) var resultData: Data?

        public init(deviceID: String?, barcode: String?, food: Food? = nil, frontPhotoData: Data?, panelPhotoData: Data?) {
            self.deviceID = deviceID
            self.barcode = barcode
            self.isCorrection = food != nil
            self.food = food
            self.frontPhotoData = frontPhotoData
            self.panelPhotoData = panelPhotoData
        }

        public var state: State {
            get { State(rawValue: stateRaw) ?? .waiting }
            set { stateRaw = newValue.rawValue }
        }

        /// The finished scan's result; `nil` until it has run.
        public var result: PendingScanResult? {
            get { PendingScanResult.decode(resultData) }
            set { resultData = newValue?.encoded() }
        }
    }

    /// Device-local Health sync state: HealthKit query anchors, the version
    /// last written to Health for each record, whether the user connected
    /// Apple Health, when sync last ran, the dietary types this device has
    /// been allowed to write and the food samples it may have left in
    /// Health. These describe this device's own sync passes (Health write
    /// access is per device), so this model lives in its own configuration
    /// that never mirrors to CloudKit. Only the sync engine writes the
    /// written versions, so the user's undo never rolls them back. Get it
    /// with `current(in:)`.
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
        /// Every dietary type (HealthKit identifier) this device has been
        /// allowed to write, as a JSON array, including ones turned off
        /// since. HealthKit reports "never allowed" and "turned off" alike,
        /// so this tells the engine which denied types may have samples.
        var allowedDietaryTypesData: Data?
        /// `FoodLeftovers` as JSON: dietary samples this device may have
        /// left in Health while their type was turned off.
        var foodLeftoversData: Data?

        init() {}

        /// Every dietary type this device has been allowed to write.
        public var allowedDietaryTypes: Set<String> {
            get { StoredJSON.decode(Set<String>.self, from: allowedDietaryTypesData) ?? [] }
            set {
                guard newValue != allowedDietaryTypes else { return }
                allowedDietaryTypesData = StoredJSON.encode(newValue.sorted())
            }
        }

        /// Dietary samples this device may have left in Health, to delete
        /// once their type can be written again.
        public var foodLeftovers: FoodLeftovers {
            get { StoredJSON.decode(FoodLeftovers.self, from: foodLeftoversData) ?? FoodLeftovers() }
            set {
                guard newValue != foodLeftovers else { return }
                foodLeftoversData = newValue.isEmpty ? nil : StoredJSON.encode(newValue)
            }
        }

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

    /// The user's weight goal: a goal weight with an optional day to reach
    /// it by. There is only ever one; sync can make duplicates, which
    /// `current(in:)` reads past and the write helpers delete. Write it only
    /// through `set(goalKilograms:trendKilograms:targetDay:timeZone:in:)`
    /// and `clear(in:)` (WeightGoalStore.swift).
    @Model
    public final class WeightGoal {
        /// The weight to reach, in kg.
        @Attribute(.allowsCloudEncryption) public var goalKilograms: Double = 0
        /// The trend weight when the goal weight was set or last changed, in
        /// kg, or `nil` when there was no trend yet. The goal's direction
        /// (losing or gaining) comes from it.
        @Attribute(.allowsCloudEncryption) public var startKilograms: Double?
        /// Start of the day to reach the goal by, in `timeZoneIdentifier`,
        /// or `nil` without a target date.
        @Attribute(.allowsCloudEncryption) public var targetDay: Date?
        @Attribute(.allowsCloudEncryption) public var timeZoneIdentifier: String = TimeZone.current.identifier
        @Attribute(.allowsCloudEncryption) public var createdAt: Date = Date.now
        @Attribute(.allowsCloudEncryption) public var updatedAt: Date = Date.now

        init(goalKilograms: Double, startKilograms: Double?, targetDay: LoggedDay?, timeZone: TimeZone) {
            self.goalKilograms = goalKilograms
            self.startKilograms = startKilograms
            self.targetDay = targetDay?.start(in: timeZone)
            self.timeZoneIdentifier = timeZone.identifier
        }

        /// The target day, if the goal has one.
        public var targetLoggedDay: LoggedDay? {
            guard let targetDay else { return nil }
            return LoggedDay(date: targetDay, timeZone: TimeZone(identifier: timeZoneIdentifier) ?? .current)
        }
    }

    /// What the maintenance estimate needs to know about the user: birth
    /// date, sex and height, each optional. There is only ever one; sync can
    /// make duplicates, which `current(in:)` reads past and `update(in:_:)`
    /// deletes. Write it only through `update(in:_:)` (WeightGoalStore.swift).
    @Model
    public final class UserProfile {
        @Attribute(.allowsCloudEncryption) public var birthDate: Date?
        /// A `BodySex` raw value; `nil` when not set.
        @Attribute(.allowsCloudEncryption) var sexRaw: String?
        @Attribute(.allowsCloudEncryption) public var heightCentimetres: Double?
        @Attribute(.allowsCloudEncryption) public var createdAt: Date = Date.now
        @Attribute(.allowsCloudEncryption) public var updatedAt: Date = Date.now

        init() {}

        /// The stored sex; `.notSet` is stored as `nil`.
        public var sex: BodySex {
            get { sexRaw.flatMap(BodySex.init(rawValue:)) ?? .notSet }
            set { sexRaw = newValue == .notSet ? nil : newValue.rawValue }
        }
    }

    /// A restaurant's menu, imported from a page or file the user chose: its
    /// items with the values the restaurant states. One record holds the
    /// whole menu, so it syncs, and is replaced, in one piece. Write it only
    /// through `RestaurantMenuStore`.
    @Model
    public final class RestaurantMenu {
        /// Stable identity. Foods copied from the menu refer to it
        /// (`Food.menuItemID`), so it survives undo, sync and a restore.
        @Attribute(.allowsCloudEncryption) public internal(set) var syncID: UUID = UUID()
        /// The restaurant's name.
        @Attribute(.allowsCloudEncryption) public internal(set) var name: String = ""
        @Attribute(.allowsCloudEncryption) public internal(set) var createdAt: Date = Date.now
        @Attribute(.allowsCloudEncryption) public internal(set) var modifiedAt: Date = Date.now
        /// When items were last imported.
        @Attribute(.allowsCloudEncryption) public internal(set) var importedAt: Date?
        /// The last import's link; `nil` when it was a file.
        @Attribute(.allowsCloudEncryption) public internal(set) var sourceURL: String?
        /// The last import's file name; `nil` when it was a link.
        @Attribute(.allowsCloudEncryption) public internal(set) var sourceFileName: String?
        /// The items as JSON. Stored outside the database file (a CloudKit
        /// asset when sync is on), because a menu can have hundreds.
        @Attribute(.externalStorage, .allowsCloudEncryption) var itemsData: Data?

        init(name: String) {
            self.syncID = UUID()
            self.name = name
        }

        /// The menu's part of its items' `RestaurantMenuItem.itemID`.
        public var identifier: String { syncID.uuidString }

        /// The items in the menu's order. Empty when the stored data can't
        /// be read. Every read decodes them all, so keep the result.
        public internal(set) var items: [RestaurantMenuItem] {
            get { StoredJSON.decode([RestaurantMenuItem].self, from: itemsData) ?? [] }
            set { itemsData = StoredJSON.encode(newValue) }
        }
    }

    /// A daily goal for one nutrient from `effectiveFrom` onwards: an amount
    /// to reach or to stay under, whichever HealthCore's `NutrientGoalRule`
    /// says the nutrient has. Changing or clearing a goal adds a record, so
    /// past days keep the goal they had. Write it only through
    /// `NutrientGoal.set` (Queries.swift).
    @Model
    public final class NutrientGoal {
        /// The `Nutrient` raw value. One this version doesn't know is kept,
        /// and ignored by screens.
        @Attribute(.allowsCloudEncryption) public internal(set) var nutrientRaw: String = ""
        /// In the nutrient's unit. `nil` means no goal from this day, which
        /// zero can't mean: a limit of 0 g is a real goal.
        @Attribute(.allowsCloudEncryption) public internal(set) var amount: Double?
        /// Start of the effective day, in `timeZoneIdentifier`.
        @Attribute(.allowsCloudEncryption) public internal(set) var effectiveFrom: Date = Date.now
        @Attribute(.allowsCloudEncryption) public internal(set) var timeZoneIdentifier: String = TimeZone.current.identifier
        /// Names the record for `SetupHold`.
        @Attribute(.allowsCloudEncryption) public internal(set) var createdAt: Date = Date.now
        /// Set by every write. The latest wins between a day's records, which
        /// sync can duplicate.
        @Attribute(.allowsCloudEncryption) public internal(set) var updatedAt: Date = Date.now

        init(nutrientRaw: String, amount: Double?, effectiveFrom day: LoggedDay, timeZone: TimeZone) {
            self.nutrientRaw = nutrientRaw
            self.amount = amount
            self.effectiveFrom = day.start(in: timeZone)
            self.timeZoneIdentifier = timeZone.identifier
        }

        public var effectiveDay: LoggedDay {
            LoggedDay(date: effectiveFrom, timeZone: TimeZone(identifier: timeZoneIdentifier) ?? .current)
        }

        public var record: NutrientGoalRecord {
            NutrientGoalRecord(
                nutrientRaw: nutrientRaw, amount: amount, effectiveFrom: effectiveDay,
                createdAt: createdAt, updatedAt: updatedAt)
        }
    }
}

public typealias Food = SchemaV18.Food
public typealias RecipeIngredient = SchemaV18.RecipeIngredient
public typealias Meal = SchemaV18.Meal
public typealias FoodEntry = SchemaV18.FoodEntry
public typealias WeightEntry = SchemaV18.WeightEntry
public typealias CalorieGoal = SchemaV18.CalorieGoal
public typealias DailyActivity = SchemaV18.DailyActivity
public typealias PendingHealthDeletion = SchemaV18.PendingHealthDeletion
public typealias HealthSyncState = SchemaV18.HealthSyncState
public typealias PendingScan = SchemaV18.PendingScan
public typealias WeightGoal = SchemaV18.WeightGoal
public typealias UserProfile = SchemaV18.UserProfile
public typealias RestaurantMenu = SchemaV18.RestaurantMenu
public typealias NutrientGoal = SchemaV18.NutrientGoal

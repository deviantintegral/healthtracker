import Foundation

/// A complete HealthTracker backup: every synced record, as plain values.
///
/// This is the open, documented file format (`docs/backup-format.md`). The
/// store maps its models to and from it; `HealthBackupCodec` reads and
/// writes it: a zip archive of `backup.json` and photo files since version
/// 2, a single JSON file with base64 photos in version 1. Version 3 has
/// version 2's layout and may hold restaurant menus; version 4 may also hold
/// nutrient goals.
///
/// Compatibility rules:
/// - Only `format`, `formatVersion` and the record arrays are required.
///   Every field on a record is optional when read, so older files (missing
///   newer fields) and files with fields this version doesn't know (which
///   are ignored) both read. A restore skips records whose required fields
///   are missing (`BackupRestorePlan`).
/// - Adding an optional field doesn't change `formatVersion`. The version
///   goes up when existing data must be read differently, or when an older
///   app restoring the file would silently lose a whole kind of record. The
///   decoder keeps reading every earlier version. It refuses later versions.
public struct HealthBackup: Codable, Equatable, Sendable {
    /// The value of `format` in every backup file.
    public static let formatMarker = "healthtracker-backup"
    /// The format version this app writes. Version 2 moved photos out of
    /// the JSON into files in a zip archive. Version 3 added restaurant
    /// menus, so an app that doesn't know them refuses the file rather than
    /// dropping them. Version 4 added nutrient goals, for the same reason.
    public static let currentFormatVersion = 4

    public var format: String
    public var formatVersion: Int
    public var exportedAt: Date?
    /// The exporting app's marketing version, for people reading the file.
    public var appVersion: String?
    public var foods: [Food]
    public var meals: [Meal]
    public var weights: [Weight]
    public var calorieGoals: [CalorieGoal]
    public var dailyActivity: [DailyActivity]
    /// Label scans waiting for review, with their photos. Optional: files
    /// from before barcode scanning have none.
    public var pendingScans: [PendingScan]?
    /// The user's weight goal. Absent when none is set, and in files from
    /// before weight goals; both restore as no goal.
    public var weightGoal: WeightGoal?
    /// The birth date, sex and height the maintenance estimate uses. Absent
    /// when never saved, and in files from before weight goals; both restore
    /// as no profile.
    public var userProfile: UserProfile?
    /// The saved restaurant menus. Absent when there are none, and in files
    /// from before version 3.
    public var restaurantMenus: [RestaurantMenu]?
    /// The protein and sodium goals, with their history. Absent when there
    /// are none, and in files from before version 4.
    public var nutrientGoals: [NutrientGoal]?

    public init(
        exportedAt: Date? = nil,
        appVersion: String? = nil,
        foods: [Food] = [],
        meals: [Meal] = [],
        weights: [Weight] = [],
        calorieGoals: [CalorieGoal] = [],
        dailyActivity: [DailyActivity] = [],
        pendingScans: [PendingScan]? = nil,
        weightGoal: WeightGoal? = nil,
        userProfile: UserProfile? = nil,
        restaurantMenus: [RestaurantMenu]? = nil,
        nutrientGoals: [NutrientGoal]? = nil
    ) {
        self.format = Self.formatMarker
        self.formatVersion = Self.currentFormatVersion
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        self.foods = foods
        self.meals = meals
        self.weights = weights
        self.calorieGoals = calorieGoals
        self.dailyActivity = dailyActivity
        self.pendingScans = pendingScans
        self.weightGoal = weightGoal
        self.userProfile = userProfile
        self.restaurantMenus = restaurantMenus
        self.nutrientGoals = nutrientGoals
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = try c.decode(String.self, forKey: .format)
        formatVersion = try c.decode(Int.self, forKey: .formatVersion)
        exportedAt = try c.decodeIfPresent(Date.self, forKey: .exportedAt)
        appVersion = try c.decodeIfPresent(String.self, forKey: .appVersion)
        foods = try c.decode([Food].self, forKey: .foods)
        meals = try c.decode([Meal].self, forKey: .meals)
        weights = try c.decode([Weight].self, forKey: .weights)
        calorieGoals = try c.decode([CalorieGoal].self, forKey: .calorieGoals)
        dailyActivity = try c.decode([DailyActivity].self, forKey: .dailyActivity)
        pendingScans = try c.decodeIfPresent([PendingScan].self, forKey: .pendingScans)
        // Single records added after version 2: a damaged one reads as
        // absent (then skipped as unreadable) rather than failing the file.
        weightGoal = c.lenient(WeightGoal.self, .weightGoal)
        userProfile = c.lenient(UserProfile.self, .userProfile)
        restaurantMenus = try c.decodeIfPresent([RestaurantMenu].self, forKey: .restaurantMenus)
        nutrientGoals = try c.decodeIfPresent([NutrientGoal].self, forKey: .nutrientGoals)
    }

    /// A reusable food and its label.
    public struct Food: Codable, Equatable, Sendable {
        /// Identifies the food within this file only; entries refer to it.
        public var id: String?
        public var name: String?
        public var brand: String?
        public var notes: String?
        public var labelBasis: LabelBasis?
        public var servingSizes: [ServingSize]?
        /// Label values for `labelBasis`, keyed by `Nutrient` raw value.
        public var nutrients: NutrientValues?
        public var createdAt: Date?
        public var modifiedAt: Date?
        /// A JPEG of the product front, from a label scan, or a recipe's
        /// photo: up to 1024 px for photos saved since foods kept their
        /// panel, smaller before. An archive path in the JSON (base64 in
        /// version 1). Files from before label scanning have none.
        public var thumbnail: Data?
        /// Starred by the user. Files from before favourites have none, which
        /// restores as not favourite.
        public var isFavorite: Bool?
        /// Set only on a recipe: how many servings it makes. Its label is then
        /// nutrition per serving, calculated from `ingredients`. Files from
        /// before recipes have none.
        public var recipeServings: Double?
        /// A recipe's total cooked weight in grams, if known.
        public var recipeCookedWeightGrams: Double?
        /// `Nutrient` raw values the label's sums are incomplete for, because
        /// some of a recipe's ingredients don't state them.
        public var incompleteNutrients: [String]?
        /// A recipe's ingredients, in order.
        public var ingredients: [RecipeIngredient]?
        /// The bundled reference food it was copied from, such as
        /// `cnf:1696`. Absent for other foods and in files from before
        /// reference foods.
        public var referenceID: String?
        /// The product's 14-digit GTIN, for a food saved from a barcode scan.
        /// Absent for other foods and in files from before barcodes.
        public var barcode: String?
        /// A recipe's rating, whole stars from 1 to 5. Absent when unrated,
        /// for other foods, and in files from before ratings.
        public var rating: Int?
        /// A recipe's method, as plain text. Absent for foods without one
        /// and in files from before recipe methods.
        public var recipeMethod: String?
        /// The link a recipe came from, as the recipe editor shows it.
        /// Absent for foods without one and in files from before recipe
        /// source links.
        public var recipeSourceURL: String?
        /// A JPEG of the scanned nutrition panel, kept next to `thumbnail`.
        /// An archive path in the JSON (base64 in version 1). Absent for
        /// recipes, for foods saved before foods kept their panel, and in
        /// older files.
        public var panelPhoto: Data?
        /// The restaurant menu item it was copied from: the menu's
        /// `RestaurantMenu.identifier`, "/" and the item's key. The menu may
        /// be gone since. Absent for other foods and in files from before
        /// version 3.
        public var menuItemID: String?

        public init(
            id: String? = nil, name: String? = nil, brand: String? = nil, notes: String? = nil,
            labelBasis: LabelBasis? = nil, servingSizes: [ServingSize]? = nil, nutrients: NutrientValues? = nil,
            createdAt: Date? = nil, modifiedAt: Date? = nil, thumbnail: Data? = nil, isFavorite: Bool? = nil,
            recipeServings: Double? = nil, recipeCookedWeightGrams: Double? = nil,
            incompleteNutrients: [String]? = nil, ingredients: [RecipeIngredient]? = nil,
            referenceID: String? = nil, barcode: String? = nil, rating: Int? = nil,
            recipeMethod: String? = nil, recipeSourceURL: String? = nil, panelPhoto: Data? = nil,
            menuItemID: String? = nil
        ) {
            self.id = id
            self.name = name
            self.brand = brand
            self.notes = notes
            self.labelBasis = labelBasis
            self.servingSizes = servingSizes
            self.nutrients = nutrients
            self.createdAt = createdAt
            self.modifiedAt = modifiedAt
            self.thumbnail = thumbnail
            self.isFavorite = isFavorite
            self.recipeServings = recipeServings
            self.recipeCookedWeightGrams = recipeCookedWeightGrams
            self.incompleteNutrients = incompleteNutrients
            self.ingredients = ingredients
            self.referenceID = referenceID
            self.barcode = barcode
            self.rating = rating
            self.recipeMethod = recipeMethod
            self.recipeSourceURL = recipeSourceURL
            self.panelPhoto = panelPhoto
            self.menuItemID = menuItemID
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = c.lenient(String.self, .id)
            name = c.lenient(String.self, .name)
            brand = c.lenient(String.self, .brand)
            notes = c.lenient(String.self, .notes)
            labelBasis = c.lenient(LabelBasis.self, .labelBasis)
            servingSizes = c.lenient([ServingSize].self, .servingSizes)
            nutrients = c.lenient(NutrientValues.self, .nutrients)
            createdAt = c.lenient(Date.self, .createdAt)
            modifiedAt = c.lenient(Date.self, .modifiedAt)
            thumbnail = c.lenient(Data.self, .thumbnail)
            isFavorite = c.lenient(Bool.self, .isFavorite)
            recipeServings = c.lenient(Double.self, .recipeServings)
            recipeCookedWeightGrams = c.lenient(Double.self, .recipeCookedWeightGrams)
            incompleteNutrients = c.lenient([String].self, .incompleteNutrients)
            ingredients = c.lenient([RecipeIngredient].self, .ingredients)
            referenceID = c.lenient(String.self, .referenceID)
            barcode = c.lenient(String.self, .barcode)
            rating = c.lenient(Int.self, .rating)
            recipeMethod = c.lenient(String.self, .recipeMethod)
            recipeSourceURL = c.lenient(String.self, .recipeSourceURL)
            panelPhoto = c.lenient(Data.self, .panelPhoto)
            menuItemID = c.lenient(String.self, .menuItemID)
        }
    }

    /// One ingredient of a recipe (inside a food): an amount of a food, with
    /// the snapshot of that food's label the recipe was last calculated from.
    public struct RecipeIngredient: Codable, Equatable, Sendable {
        /// The `Food.id` of the ingredient, if that food still exists.
        public var foodID: String?
        public var amount: EntryAmount?
        public var name: String?
        public var brand: String?
        public var labelBasis: LabelBasis?
        public var servingSizes: [ServingSize]?
        public var nutrients: NutrientValues?
        public var incompleteNutrients: [String]?
        public var createdAt: Date?

        public init(
            foodID: String? = nil, amount: EntryAmount? = nil, name: String? = nil, brand: String? = nil,
            labelBasis: LabelBasis? = nil, servingSizes: [ServingSize]? = nil, nutrients: NutrientValues? = nil,
            incompleteNutrients: [String]? = nil, createdAt: Date? = nil
        ) {
            self.foodID = foodID
            self.amount = amount
            self.name = name
            self.brand = brand
            self.labelBasis = labelBasis
            self.servingSizes = servingSizes
            self.nutrients = nutrients
            self.incompleteNutrients = incompleteNutrients
            self.createdAt = createdAt
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            foodID = c.lenient(String.self, .foodID)
            amount = c.lenient(EntryAmount.self, .amount)
            name = c.lenient(String.self, .name)
            brand = c.lenient(String.self, .brand)
            labelBasis = c.lenient(LabelBasis.self, .labelBasis)
            servingSizes = c.lenient([ServingSize].self, .servingSizes)
            nutrients = c.lenient(NutrientValues.self, .nutrients)
            incompleteNutrients = c.lenient([String].self, .incompleteNutrients)
            createdAt = c.lenient(Date.self, .createdAt)
        }
    }

    /// An eating occasion with its food entries.
    public struct Meal: Codable, Equatable, Sendable {
        public var timestamp: Date?
        /// The time zone the meal was logged in; it decides the meal's day.
        public var timeZone: String?
        /// A `MealType` raw value.
        public var mealType: String?
        public var note: String?
        public var entries: [FoodEntry]?

        public init(timestamp: Date? = nil, timeZone: String? = nil, mealType: String? = nil, note: String? = nil, entries: [FoodEntry]? = nil) {
            self.timestamp = timestamp
            self.timeZone = timeZone
            self.mealType = mealType
            self.note = note
            self.entries = entries
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            timestamp = c.lenient(Date.self, .timestamp)
            timeZone = c.lenient(String.self, .timeZone)
            mealType = c.lenient(String.self, .mealType)
            note = c.lenient(String.self, .note)
            entries = c.lenient([FoodEntry].self, .entries)
        }
    }

    /// A logged amount of a food, with the snapshot of its label taken when
    /// it was logged.
    public struct FoodEntry: Codable, Equatable, Sendable {
        /// Stable identity, also used as the Apple Health sync identifier.
        public var syncID: UUID?
        public var healthSyncVersion: Int?
        /// The `Food.id` this entry was logged from, if the food still exists.
        public var foodID: String?
        public var name: String?
        public var brand: String?
        public var amount: EntryAmount?
        public var labelBasis: LabelBasis?
        public var servingSizes: [ServingSize]?
        public var labelNutrients: NutrientValues?
        public var createdAt: Date?
        /// `Nutrient` raw values `labelNutrients` are incomplete for (logged
        /// from a recipe whose ingredients don't all state them).
        public var incompleteNutrients: [String]?
        /// `true` for a quick calories entry: calories (and any macros) the
        /// user typed, with no food, so `foodID` is absent. Absent means
        /// false, as in files from before quick calories.
        public var isQuickCalories: Bool?

        public init(
            syncID: UUID? = nil, healthSyncVersion: Int? = nil, foodID: String? = nil, name: String? = nil, brand: String? = nil,
            amount: EntryAmount? = nil, labelBasis: LabelBasis? = nil, servingSizes: [ServingSize]? = nil,
            labelNutrients: NutrientValues? = nil, createdAt: Date? = nil, incompleteNutrients: [String]? = nil,
            isQuickCalories: Bool? = nil
        ) {
            self.syncID = syncID
            self.healthSyncVersion = healthSyncVersion
            self.foodID = foodID
            self.name = name
            self.brand = brand
            self.amount = amount
            self.labelBasis = labelBasis
            self.servingSizes = servingSizes
            self.labelNutrients = labelNutrients
            self.createdAt = createdAt
            self.incompleteNutrients = incompleteNutrients
            self.isQuickCalories = isQuickCalories
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            syncID = c.lenient(UUID.self, .syncID)
            healthSyncVersion = c.lenient(Int.self, .healthSyncVersion)
            foodID = c.lenient(String.self, .foodID)
            name = c.lenient(String.self, .name)
            brand = c.lenient(String.self, .brand)
            amount = c.lenient(EntryAmount.self, .amount)
            labelBasis = c.lenient(LabelBasis.self, .labelBasis)
            servingSizes = c.lenient([ServingSize].self, .servingSizes)
            labelNutrients = c.lenient(NutrientValues.self, .labelNutrients)
            createdAt = c.lenient(Date.self, .createdAt)
            incompleteNutrients = c.lenient([String].self, .incompleteNutrients)
            isQuickCalories = c.lenient(Bool.self, .isQuickCalories)
        }

        /// Nutrients for the amount eaten, or `nil` if the amount can't be
        /// related to the label.
        public var nutrientsEaten: NutrientValues? {
            guard let amount, let labelNutrients,
                  let factor = try? ServingScaler.factor(for: amount, basis: labelBasis ?? .per100Grams, servings: servingSizes ?? [])
            else { return nil }
            return labelNutrients.scaled(by: factor)
        }
    }

    /// A body weight measurement.
    public struct Weight: Codable, Equatable, Sendable {
        public var syncID: UUID?
        public var healthSyncVersion: Int?
        public var timestamp: Date?
        public var kilograms: Double?
        public var note: String?
        /// `app` (entered in HealthTracker) or `health` (imported from another
        /// Apple Health source).
        public var origin: String?
        public var healthSourceName: String?
        public var healthSampleUUID: UUID?

        public init(
            syncID: UUID? = nil, healthSyncVersion: Int? = nil, timestamp: Date? = nil, kilograms: Double? = nil,
            note: String? = nil, origin: String? = nil, healthSourceName: String? = nil, healthSampleUUID: UUID? = nil
        ) {
            self.syncID = syncID
            self.healthSyncVersion = healthSyncVersion
            self.timestamp = timestamp
            self.kilograms = kilograms
            self.note = note
            self.origin = origin
            self.healthSourceName = healthSourceName
            self.healthSampleUUID = healthSampleUUID
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            syncID = c.lenient(UUID.self, .syncID)
            healthSyncVersion = c.lenient(Int.self, .healthSyncVersion)
            timestamp = c.lenient(Date.self, .timestamp)
            kilograms = c.lenient(Double.self, .kilograms)
            note = c.lenient(String.self, .note)
            origin = c.lenient(String.self, .origin)
            healthSourceName = c.lenient(String.self, .healthSourceName)
            healthSampleUUID = c.lenient(UUID.self, .healthSampleUUID)
        }
    }

    /// A daily calorie goal from `effectiveFrom` onwards.
    public struct CalorieGoal: Codable, Equatable, Sendable {
        /// Start of the effective day in `timeZone`.
        public var effectiveFrom: Date?
        public var timeZone: String?
        public var kilocalories: Double?
        public var createdAt: Date?
        /// `CalorieGoalSource`'s stored value: `"weightGoal"` for a goal set
        /// with Use This Goal; absent for one entered by hand.
        public var source: String?

        public init(effectiveFrom: Date? = nil, timeZone: String? = nil, kilocalories: Double? = nil, createdAt: Date? = nil, source: String? = nil) {
            self.effectiveFrom = effectiveFrom
            self.timeZone = timeZone
            self.kilocalories = kilocalories
            self.createdAt = createdAt
            self.source = source
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            effectiveFrom = c.lenient(Date.self, .effectiveFrom)
            timeZone = c.lenient(String.self, .timeZone)
            kilocalories = c.lenient(Double.self, .kilocalories)
            createdAt = c.lenient(Date.self, .createdAt)
            source = c.lenient(String.self, .source)
        }
    }

    /// A daily goal for one nutrient from `effectiveFrom` onwards, or its end.
    public struct NutrientGoal: Codable, Equatable, Sendable {
        /// The `Nutrient` raw value. One this version doesn't know is kept.
        public var nutrient: String?
        /// In the nutrient's unit. Absent when `cleared`.
        public var amount: Double?
        /// `true` when there is no goal from this day; otherwise absent.
        /// Stated rather than read from a missing `amount`, because a damaged
        /// amount also reads as missing.
        public var cleared: Bool?
        /// Start of the effective day in `timeZone`.
        public var effectiveFrom: Date?
        public var timeZone: String?
        public var createdAt: Date?
        /// The latest wins between records for the same nutrient and day.
        public var updatedAt: Date?

        public init(
            nutrient: String? = nil, amount: Double? = nil, cleared: Bool? = nil, effectiveFrom: Date? = nil, timeZone: String? = nil,
            createdAt: Date? = nil, updatedAt: Date? = nil
        ) {
            self.nutrient = nutrient
            self.amount = amount
            self.cleared = cleared
            self.effectiveFrom = effectiveFrom
            self.timeZone = timeZone
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            nutrient = c.lenient(String.self, .nutrient)
            amount = c.lenient(Double.self, .amount)
            cleared = c.lenient(Bool.self, .cleared)
            effectiveFrom = c.lenient(Date.self, .effectiveFrom)
            timeZone = c.lenient(String.self, .timeZone)
            createdAt = c.lenient(Date.self, .createdAt)
            updatedAt = c.lenient(Date.self, .updatedAt)
        }
    }

    /// One day's Active Energy total.
    public struct DailyActivity: Codable, Equatable, Sendable {
        /// Start of the day in `timeZone`.
        public var day: Date?
        public var timeZone: String?
        public var activeKilocalories: Double?
        public var updatedAt: Date?

        public init(day: Date? = nil, timeZone: String? = nil, activeKilocalories: Double? = nil, updatedAt: Date? = nil) {
            self.day = day
            self.timeZone = timeZone
            self.activeKilocalories = activeKilocalories
            self.updatedAt = updatedAt
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            day = c.lenient(Date.self, .day)
            timeZone = c.lenient(String.self, .timeZone)
            activeKilocalories = c.lenient(Double.self, .activeKilocalories)
            updatedAt = c.lenient(Date.self, .updatedAt)
        }
    }

    /// A label scan waiting in the background or for review: a draft for a
    /// new food, or a correction for an existing one (`foodID`).
    public struct PendingScan: Codable, Equatable, Sendable {
        public var createdAt: Date?
        public var modifiedAt: Date?
        /// The installation that took the photos and runs the scan.
        public var deviceID: String?
        /// The scanned barcode's 14-digit GTIN, if any.
        public var barcode: String?
        /// Whether the scan checks an existing food rather than drafting one.
        public var isCorrection: Bool?
        /// For a correction, the food's `Food.id`.
        public var foodID: String?
        /// The product front, a JPEG (an archive path in the JSON; base64 in
        /// version 1).
        public var frontPhoto: Data?
        /// The nutrition panel, a JPEG (an archive path in the JSON; base64
        /// in version 1).
        public var panelPhoto: Data?
        /// `waiting`, `scanning`, `ready` or `failed`.
        public var state: String?
        /// The scan's outcome, once it has run.
        public var result: PendingScanResult?

        public init(
            createdAt: Date? = nil, modifiedAt: Date? = nil, deviceID: String? = nil, barcode: String? = nil,
            isCorrection: Bool? = nil, foodID: String? = nil, frontPhoto: Data? = nil, panelPhoto: Data? = nil,
            state: String? = nil, result: PendingScanResult? = nil
        ) {
            self.createdAt = createdAt
            self.modifiedAt = modifiedAt
            self.deviceID = deviceID
            self.barcode = barcode
            self.isCorrection = isCorrection
            self.foodID = foodID
            self.frontPhoto = frontPhoto
            self.panelPhoto = panelPhoto
            self.state = state
            self.result = result
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            createdAt = c.lenient(Date.self, .createdAt)
            modifiedAt = c.lenient(Date.self, .modifiedAt)
            deviceID = c.lenient(String.self, .deviceID)
            barcode = c.lenient(String.self, .barcode)
            isCorrection = c.lenient(Bool.self, .isCorrection)
            foodID = c.lenient(String.self, .foodID)
            frontPhoto = c.lenient(Data.self, .frontPhoto)
            panelPhoto = c.lenient(Data.self, .panelPhoto)
            state = c.lenient(String.self, .state)
            result = c.lenient(PendingScanResult.self, .result)
        }
    }

    /// The user's one weight goal.
    public struct WeightGoal: Codable, Equatable, Sendable {
        /// The weight to reach, in kg.
        public var goalKilograms: Double?
        /// The trend weight when the goal weight was set or last changed, in
        /// kg. Absent when there was no trend yet.
        public var startKilograms: Double?
        /// Start of the day to reach the goal by, in `timeZone`. Absent
        /// without a target date.
        public var targetDay: Date?
        public var timeZone: String?
        public var createdAt: Date?
        public var updatedAt: Date?

        public init(
            goalKilograms: Double? = nil, startKilograms: Double? = nil, targetDay: Date? = nil, timeZone: String? = nil,
            createdAt: Date? = nil, updatedAt: Date? = nil
        ) {
            self.goalKilograms = goalKilograms
            self.startKilograms = startKilograms
            self.targetDay = targetDay
            self.timeZone = timeZone
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            goalKilograms = c.lenient(Double.self, .goalKilograms)
            startKilograms = c.lenient(Double.self, .startKilograms)
            targetDay = c.lenient(Date.self, .targetDay)
            timeZone = c.lenient(String.self, .timeZone)
            createdAt = c.lenient(Date.self, .createdAt)
            updatedAt = c.lenient(Date.self, .updatedAt)
        }
    }

    /// What the maintenance estimate knows about the user. Every field is
    /// optional; an absent one restores as not set.
    public struct UserProfile: Codable, Equatable, Sendable {
        public var birthDate: Date?
        /// A `BodySex` raw value (`female` or `male`); absent when not set.
        public var sex: String?
        public var heightCentimetres: Double?
        public var createdAt: Date?
        public var updatedAt: Date?

        public init(birthDate: Date? = nil, sex: String? = nil, heightCentimetres: Double? = nil, createdAt: Date? = nil, updatedAt: Date? = nil) {
            self.birthDate = birthDate
            self.sex = sex
            self.heightCentimetres = heightCentimetres
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            birthDate = c.lenient(Date.self, .birthDate)
            sex = c.lenient(String.self, .sex)
            heightCentimetres = c.lenient(Double.self, .heightCentimetres)
            createdAt = c.lenient(Date.self, .createdAt)
            updatedAt = c.lenient(Date.self, .updatedAt)
        }
    }

    /// A saved restaurant menu, with the values the restaurant states.
    public struct RestaurantMenu: Codable, Equatable, Sendable {
        /// Stable identity; `Food.menuItemID` starts with it.
        public var identifier: UUID?
        /// The restaurant's name.
        public var name: String?
        public var createdAt: Date?
        public var modifiedAt: Date?
        /// When items were last imported.
        public var importedAt: Date?
        /// The last import's link; absent when it was a file.
        public var sourceURL: String?
        /// The last import's file name; absent when it was a link.
        public var sourceFileName: String?
        /// The items in the menu's order. One that can't be read is left out
        /// and the rest are kept.
        public var items: [RestaurantMenuItem]?

        public init(
            identifier: UUID? = nil, name: String? = nil, createdAt: Date? = nil, modifiedAt: Date? = nil, importedAt: Date? = nil,
            sourceURL: String? = nil, sourceFileName: String? = nil, items: [RestaurantMenuItem]? = nil
        ) {
            self.identifier = identifier
            self.name = name
            self.createdAt = createdAt
            self.modifiedAt = modifiedAt
            self.importedAt = importedAt
            self.sourceURL = sourceURL
            self.sourceFileName = sourceFileName
            self.items = items
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            identifier = c.lenient(UUID.self, .identifier)
            name = c.lenient(String.self, .name)
            createdAt = c.lenient(Date.self, .createdAt)
            modifiedAt = c.lenient(Date.self, .modifiedAt)
            importedAt = c.lenient(Date.self, .importedAt)
            sourceURL = c.lenient(String.self, .sourceURL)
            sourceFileName = c.lenient(String.self, .sourceFileName)
            items = c.lenient([ReadableItem].self, .items)?.compactMap(\.item)
        }

        /// An item, or nil when it can't be read. `RestaurantMenuItem`
        /// itself decodes strictly, so without this one bad item would lose
        /// the whole menu's.
        private struct ReadableItem: Decodable {
            let item: RestaurantMenuItem?

            init(from decoder: any Decoder) throws {
                item = try? RestaurantMenuItem(from: decoder)
            }
        }
    }

    /// What the restore confirmation shows.
    public var summary: Summary {
        Summary(
            exportedAt: exportedAt,
            appVersion: appVersion,
            foods: foods.count,
            meals: meals.count,
            foodEntries: meals.reduce(0) { $0 + ($1.entries?.count ?? 0) },
            weights: weights.count,
            calorieGoals: calorieGoals.count,
            activityDays: dailyActivity.count,
            recipeIngredients: foods.reduce(0) { $0 + ($1.ingredients?.count ?? 0) },
            pendingScans: pendingScans?.count ?? 0,
            weightGoals: weightGoal == nil ? 0 : 1,
            userProfiles: userProfile == nil ? 0 : 1,
            restaurantMenus: restaurantMenus?.count ?? 0,
            nutrientGoals: nutrientGoals?.count ?? 0
        )
    }

    public struct Summary: Equatable, Sendable {
        public var exportedAt: Date?
        public var appVersion: String?
        public var foods: Int
        public var meals: Int
        public var foodEntries: Int
        public var weights: Int
        public var calorieGoals: Int
        public var activityDays: Int
        /// Ingredients across every recipe in `foods`.
        public var recipeIngredients: Int
        /// Label scans waiting for review.
        public var pendingScans: Int
        /// 1 with a weight goal, else 0.
        public var weightGoals: Int
        /// 1 with a profile, else 0.
        public var userProfiles: Int
        /// Saved restaurant menus, not their items.
        public var restaurantMenus: Int
        /// Nutrient goals, the cleared ones included.
        public var nutrientGoals: Int

        public init(
            exportedAt: Date?, appVersion: String?, foods: Int, meals: Int, foodEntries: Int, weights: Int,
            calorieGoals: Int, activityDays: Int, recipeIngredients: Int = 0, pendingScans: Int = 0,
            weightGoals: Int = 0, userProfiles: Int = 0, restaurantMenus: Int = 0, nutrientGoals: Int = 0
        ) {
            self.exportedAt = exportedAt
            self.appVersion = appVersion
            self.foods = foods
            self.meals = meals
            self.foodEntries = foodEntries
            self.weights = weights
            self.calorieGoals = calorieGoals
            self.activityDays = activityDays
            self.recipeIngredients = recipeIngredients
            self.pendingScans = pendingScans
            self.weightGoals = weightGoals
            self.userProfiles = userProfiles
            self.restaurantMenus = restaurantMenus
            self.nutrientGoals = nutrientGoals
        }

        /// Whether the backup holds no records at all.
        public var isEmpty: Bool {
            recordCount == 0
        }

        /// Every record, food entries included.
        var recordCount: Int {
            foods + meals + foodEntries + weights + calorieGoals + activityDays + recipeIngredients + pendingScans + weightGoals + userProfiles
                + restaurantMenus + nutrientGoals
        }
    }
}

extension KeyedDecodingContainer {
    /// Decodes a value if present and readable; anything else is `nil`, so
    /// one odd field never makes a whole backup unreadable.
    func lenient<T: Decodable>(_ type: T.Type, _ key: Key) -> T? {
        (try? decodeIfPresent(type, forKey: key)) ?? nil
    }
}

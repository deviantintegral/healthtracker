import Foundation
import HealthCore
import SwiftData

// What undo restores for each model the user edits. These extend the current
// schema's models through their typealiases, so they follow a model into the
// next schema version. `ModelUndoTests.undoCoversEveryStoredProperty` fails when a model gains a stored
// property that isn't listed here: add it to `UndoValues`, `undoValues`,
// `applyUndoValues` and `undoPropertyNames`.
//
// Not undoable, because only the Health sync engine writes them:
// `DailyActivity` and `HealthSyncState`.

extension Food: UndoableModel {
    public struct UndoValues {
        var name: String
        var brand: String?
        var notes: String?
        var labelBasisData: Data?
        var servingSizesData: Data?
        var nutrientsData: Data?
        var createdAt: Date
        var modifiedAt: Date
        /// The scanned front's JPEG thumbnail, so undoing a delete restores it.
        var thumbnailData: Data?
        /// The scanned nutrition panel's JPEG, so undoing a delete restores it.
        var panelPhotoData: Data?
        var isFavorite: Bool
        var recipeServings: Double?
        var recipeCookedWeightGrams: Double?
        var incompleteNutrientsData: Data?
        /// The reference food it was copied from, so undoing a delete keeps
        /// it reused as that food's copy.
        var referenceID: String?
        /// The product barcode, so undoing a delete keeps scans finding it.
        var barcode: String?
        /// A recipe's star rating.
        var rating: Int?
        /// A recipe's method and source link.
        var recipeMethod: String?
        var recipeSourceURL: String?
        /// The menu item it was copied from, so undoing a delete keeps it
        /// reused as that item's copy.
        var menuItemID: String?
        /// Deleting a food nullifies its entries' link to it; re-creating
        /// it links them again.
        var entryIDs: [PersistentIdentifier]
        /// Likewise for the recipe ingredients made from it. A recipe's own
        /// `ingredients` are restored from each row's side
        /// (`RecipeIngredient.recipe`).
        var usedInIDs: [PersistentIdentifier]
    }

    public var undoValues: UndoValues {
        UndoValues(
            name: name, brand: brand, notes: notes,
            labelBasisData: labelBasisData, servingSizesData: servingSizesData, nutrientsData: nutrientsData,
            createdAt: createdAt, modifiedAt: modifiedAt,
            thumbnailData: thumbnailData,
            panelPhotoData: panelPhotoData,
            isFavorite: isFavorite,
            recipeServings: recipeServings, recipeCookedWeightGrams: recipeCookedWeightGrams,
            incompleteNutrientsData: incompleteNutrientsData,
            referenceID: referenceID,
            barcode: barcode,
            rating: rating,
            recipeMethod: recipeMethod, recipeSourceURL: recipeSourceURL,
            menuItemID: menuItemID,
            entryIDs: (entries ?? []).map(\.persistentModelID),
            usedInIDs: (usedIn ?? []).map(\.persistentModelID)
        )
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        name = values.name
        brand = values.brand
        notes = values.notes
        labelBasisData = values.labelBasisData
        servingSizesData = values.servingSizesData
        nutrientsData = values.nutrientsData
        createdAt = values.createdAt
        modifiedAt = values.modifiedAt
        thumbnailData = values.thumbnailData
        panelPhotoData = values.panelPhotoData
        isFavorite = values.isFavorite
        recipeServings = values.recipeServings
        recipeCookedWeightGrams = values.recipeCookedWeightGrams
        incompleteNutrientsData = values.incompleteNutrientsData
        referenceID = values.referenceID
        barcode = values.barcode
        rating = values.rating
        recipeMethod = values.recipeMethod
        recipeSourceURL = values.recipeSourceURL
        menuItemID = values.menuItemID
        for entry in resolver.models(values.entryIDs, as: FoodEntry.self) where entry.food == nil {
            entry.food = self
        }
        // A row reused for another deleted ingredient since then has that
        // ingredient's snapshot; leave it alone.
        for ingredient in resolver.models(values.usedInIDs, as: RecipeIngredient.self) where ingredient.food == nil && ingredient.name == values.name {
            ingredient.food = self
        }
    }

    public static func makeForUndo() -> Food { Food(name: "") }

    public static var undoPropertyNames: Set<String> {
        [
            "name", "brand", "notes", "labelBasisData", "servingSizesData", "nutrientsData", "createdAt", "modifiedAt",
            "thumbnailData", "panelPhotoData", "isFavorite", "recipeServings", "recipeCookedWeightGrams", "incompleteNutrientsData",
            "referenceID", "barcode", "rating", "recipeMethod", "recipeSourceURL", "menuItemID", "entries", "ingredients", "usedIn", "pendingScans",
        ]
    }

    /// A recipe's ingredient rows, and the label scans offering it a
    /// correction, are deleted with it (cascade). Both are restored from
    /// their own side (`RecipeIngredient.recipe`, `PendingScan.food`).
    public var undoCascade: [any UndoableModel] { (ingredients ?? []) + (pendingScans ?? []) }
}

extension RecipeIngredient: UndoableModel {
    public struct UndoValues {
        var amountData: Data?
        var position: Int
        var name: String
        var brand: String?
        var basisData: Data?
        var servingSizesData: Data?
        var nutrientsData: Data?
        var incompleteNutrientsData: Data?
        var createdAt: Date
        var recipeID: PersistentIdentifier?
        var foodID: PersistentIdentifier?
    }

    public var undoValues: UndoValues {
        UndoValues(
            amountData: amountData, position: position, name: name, brand: brand,
            basisData: basisData, servingSizesData: servingSizesData, nutrientsData: nutrientsData,
            incompleteNutrientsData: incompleteNutrientsData, createdAt: createdAt,
            recipeID: recipe?.persistentModelID, foodID: food?.persistentModelID
        )
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        amountData = values.amountData
        position = values.position
        name = values.name
        brand = values.brand
        basisData = values.basisData
        servingSizesData = values.servingSizesData
        nutrientsData = values.nutrientsData
        incompleteNutrientsData = values.incompleteNutrientsData
        createdAt = values.createdAt
        recipe = resolver.model(values.recipeID, as: Food.self)
        food = resolver.model(values.foodID, as: Food.self)
    }

    public static func makeForUndo() -> RecipeIngredient {
        RecipeIngredient(snapshot: IngredientSnapshot(name: "", basis: .per100Grams, nutrients: NutrientValues()), amount: .grams(0), position: 0)
    }

    public static var undoPropertyNames: Set<String> {
        [
            "amountData", "position", "name", "brand", "basisData", "servingSizesData", "nutrientsData",
            "incompleteNutrientsData", "createdAt", "recipe", "food",
        ]
    }
}

extension Meal: UndoableModel {
    public struct UndoValues {
        var timestamp: Date
        var timeZoneIdentifier: String
        var mealTypeRaw: String
        var note: String?
    }

    public var undoValues: UndoValues {
        UndoValues(timestamp: timestamp, timeZoneIdentifier: timeZoneIdentifier, mealTypeRaw: mealTypeRaw, note: note)
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        timestamp = values.timestamp
        timeZoneIdentifier = values.timeZoneIdentifier
        mealTypeRaw = values.mealTypeRaw
        note = values.note
    }

    public static func makeForUndo() -> Meal { Meal() }

    /// `entries` is restored from each entry's side (`FoodEntry.meal`).
    public static var undoPropertyNames: Set<String> {
        ["timestamp", "timeZoneIdentifier", "mealTypeRaw", "note", "entries"]
    }

    /// The meal's entries are deleted with it (cascade).
    public var undoCascade: [any UndoableModel] { entries ?? [] }

    public func deleteForUndo(in context: ModelContext) {
        for entry in entries ?? [] {
            PendingHealthDeletion.insertIfMissing(syncIdentifier: entry.healthSyncIdentifier, kind: .food, in: context)
        }
        context.delete(self)
    }
}

extension FoodEntry: UndoableModel {
    public struct UndoValues {
        var amountData: Data?
        var name: String
        var brand: String?
        var basisData: Data?
        var servingSizesData: Data?
        var labelNutrientsData: Data?
        var incompleteNutrientsData: Data?
        var createdAt: Date
        var syncID: UUID
        var healthSyncVersion: Int
        var isQuickCalories: Bool
        var foodID: PersistentIdentifier?
        var mealID: PersistentIdentifier?
    }

    public var undoValues: UndoValues {
        UndoValues(
            amountData: amountData, name: name, brand: brand,
            basisData: basisData, servingSizesData: servingSizesData, labelNutrientsData: labelNutrientsData,
            incompleteNutrientsData: incompleteNutrientsData, createdAt: createdAt, syncID: syncID, healthSyncVersion: healthSyncVersion,
            isQuickCalories: isQuickCalories, foodID: food?.persistentModelID, mealID: meal?.persistentModelID
        )
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        amountData = values.amountData
        name = values.name
        brand = values.brand
        basisData = values.basisData
        servingSizesData = values.servingSizesData
        labelNutrientsData = values.labelNutrientsData
        incompleteNutrientsData = values.incompleteNutrientsData
        createdAt = values.createdAt
        syncID = values.syncID
        healthSyncVersion = values.healthSyncVersion
        isQuickCalories = values.isQuickCalories
        food = resolver.model(values.foodID, as: Food.self)
        meal = resolver.model(values.mealID, as: Meal.self)
    }

    public static func makeForUndo() -> FoodEntry {
        FoodEntry(name: "", brand: nil, basis: .per100Grams, servingSizes: [], labelNutrients: NutrientValues(), amount: .grams(0))
    }

    public static var undoPropertyNames: Set<String> {
        [
            "amountData", "name", "brand", "basisData", "servingSizesData", "labelNutrientsData",
            "incompleteNutrientsData", "createdAt", "syncID", "healthSyncVersion", "isQuickCalories", "food", "meal",
        ]
    }

    public func deleteForUndo(in context: ModelContext) {
        PendingHealthDeletion.insertIfMissing(syncIdentifier: healthSyncIdentifier, kind: .food, in: context)
        context.delete(self)
    }
}

extension WeightEntry: UndoableModel {
    public struct UndoValues {
        var timestamp: Date
        var kilograms: Double
        var note: String?
        var syncID: UUID
        var healthSyncVersion: Int
        var originRaw: String
        var healthSourceName: String?
        var healthSampleUUID: UUID?
    }

    public var undoValues: UndoValues {
        UndoValues(
            timestamp: timestamp, kilograms: kilograms, note: note, syncID: syncID,
            healthSyncVersion: healthSyncVersion, originRaw: originRaw,
            healthSourceName: healthSourceName, healthSampleUUID: healthSampleUUID
        )
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        timestamp = values.timestamp
        kilograms = values.kilograms
        note = values.note
        syncID = values.syncID
        healthSyncVersion = values.healthSyncVersion
        originRaw = values.originRaw
        healthSourceName = values.healthSourceName
        healthSampleUUID = values.healthSampleUUID
    }

    public static func makeForUndo() -> WeightEntry { WeightEntry(kilograms: 0) }

    public static var undoPropertyNames: Set<String> {
        ["timestamp", "kilograms", "note", "syncID", "healthSyncVersion", "originRaw", "healthSourceName", "healthSampleUUID"]
    }

    /// Undoing an app weight's insertion deletes it from Health too.
    public func deleteForUndo(in context: ModelContext) {
        if origin == .app {
            PendingHealthDeletion.insertIfMissing(syncIdentifier: healthSyncIdentifier, kind: .weight, in: context)
        }
        context.delete(self)
    }
}

extension CalorieGoal: UndoableModel {
    public struct UndoValues {
        var effectiveFrom: Date
        var timeZoneIdentifier: String
        var kilocalories: Double
        var createdAt: Date
        var sourceRaw: String?
    }

    public var undoValues: UndoValues {
        UndoValues(
            effectiveFrom: effectiveFrom, timeZoneIdentifier: timeZoneIdentifier, kilocalories: kilocalories,
            createdAt: createdAt, sourceRaw: sourceRaw)
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        effectiveFrom = values.effectiveFrom
        timeZoneIdentifier = values.timeZoneIdentifier
        kilocalories = values.kilocalories
        createdAt = values.createdAt
        sourceRaw = values.sourceRaw
    }

    public static func makeForUndo() -> CalorieGoal {
        CalorieGoal(effectiveFrom: LoggedDay(year: 2000, month: 1, day: 1), kilocalories: 0)
    }

    public static var undoPropertyNames: Set<String> {
        ["effectiveFrom", "timeZoneIdentifier", "kilocalories", "createdAt", "sourceRaw"]
    }
}

extension NutrientGoal: UndoableModel {
    public struct UndoValues {
        var nutrientRaw: String
        var amount: Double?
        var effectiveFrom: Date
        var timeZoneIdentifier: String
        /// `SetupHold` finds the record by it.
        var createdAt: Date
        var updatedAt: Date
    }

    public var undoValues: UndoValues {
        UndoValues(
            nutrientRaw: nutrientRaw, amount: amount, effectiveFrom: effectiveFrom,
            timeZoneIdentifier: timeZoneIdentifier, createdAt: createdAt, updatedAt: updatedAt
        )
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        nutrientRaw = values.nutrientRaw
        amount = values.amount
        effectiveFrom = values.effectiveFrom
        timeZoneIdentifier = values.timeZoneIdentifier
        createdAt = values.createdAt
        updatedAt = values.updatedAt
    }

    public static func makeForUndo() -> NutrientGoal {
        NutrientGoal(nutrientRaw: "", amount: nil, effectiveFrom: LoggedDay(year: 2000, month: 1, day: 1), timeZone: .current)
    }

    public static var undoPropertyNames: Set<String> {
        ["nutrientRaw", "amount", "effectiveFrom", "timeZoneIdentifier", "createdAt", "updatedAt"]
    }
}

extension WeightGoal: UndoableModel {
    public struct UndoValues {
        var goalKilograms: Double
        var startKilograms: Double?
        var targetDay: Date?
        var timeZoneIdentifier: String
        var createdAt: Date
        var updatedAt: Date
    }

    public var undoValues: UndoValues {
        UndoValues(
            goalKilograms: goalKilograms, startKilograms: startKilograms, targetDay: targetDay,
            timeZoneIdentifier: timeZoneIdentifier, createdAt: createdAt, updatedAt: updatedAt
        )
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        goalKilograms = values.goalKilograms
        startKilograms = values.startKilograms
        targetDay = values.targetDay
        timeZoneIdentifier = values.timeZoneIdentifier
        createdAt = values.createdAt
        updatedAt = values.updatedAt
    }

    public static func makeForUndo() -> WeightGoal {
        WeightGoal(goalKilograms: 0, startKilograms: nil, targetDay: nil, timeZone: .current)
    }

    public static var undoPropertyNames: Set<String> {
        ["goalKilograms", "startKilograms", "targetDay", "timeZoneIdentifier", "createdAt", "updatedAt"]
    }
}

extension UserProfile: UndoableModel {
    public struct UndoValues {
        var birthDate: Date?
        var sexRaw: String?
        var heightCentimetres: Double?
        var createdAt: Date
        var updatedAt: Date
    }

    public var undoValues: UndoValues {
        UndoValues(birthDate: birthDate, sexRaw: sexRaw, heightCentimetres: heightCentimetres, createdAt: createdAt, updatedAt: updatedAt)
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        birthDate = values.birthDate
        sexRaw = values.sexRaw
        heightCentimetres = values.heightCentimetres
        createdAt = values.createdAt
        updatedAt = values.updatedAt
    }

    public static func makeForUndo() -> UserProfile {
        UserProfile()
    }

    public static var undoPropertyNames: Set<String> {
        ["birthDate", "sexRaw", "heightCentimetres", "createdAt", "updatedAt"]
    }
}

extension RestaurantMenu: UndoableModel {
    public struct UndoValues {
        /// Foods copied from the menu refer to it, so undoing a delete keeps it.
        var syncID: UUID
        var name: String
        var createdAt: Date
        var modifiedAt: Date
        var importedAt: Date?
        var sourceURL: String?
        var sourceFileName: String?
        var itemsData: Data?
    }

    public var undoValues: UndoValues {
        UndoValues(
            syncID: syncID, name: name, createdAt: createdAt, modifiedAt: modifiedAt, importedAt: importedAt,
            sourceURL: sourceURL, sourceFileName: sourceFileName, itemsData: itemsData
        )
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        syncID = values.syncID
        name = values.name
        createdAt = values.createdAt
        modifiedAt = values.modifiedAt
        importedAt = values.importedAt
        sourceURL = values.sourceURL
        sourceFileName = values.sourceFileName
        itemsData = values.itemsData
    }

    public static func makeForUndo() -> RestaurantMenu { RestaurantMenu(name: "") }

    public static var undoPropertyNames: Set<String> {
        ["syncID", "name", "createdAt", "modifiedAt", "importedAt", "sourceURL", "sourceFileName", "itemsData"]
    }
}

extension PendingScan: UndoableModel {
    public struct UndoValues {
        var createdAt: Date
        var modifiedAt: Date
        var deviceID: String?
        var barcode: String?
        var isCorrection: Bool
        var foodID: PersistentIdentifier?
        /// The photos, so undoing a review brings the scan back whole.
        var frontPhotoData: Data?
        var panelPhotoData: Data?
        var stateRaw: String
        var resultData: Data?
    }

    public var undoValues: UndoValues {
        UndoValues(
            createdAt: createdAt, modifiedAt: modifiedAt, deviceID: deviceID, barcode: barcode, isCorrection: isCorrection,
            foodID: food?.persistentModelID, frontPhotoData: frontPhotoData, panelPhotoData: panelPhotoData,
            stateRaw: stateRaw, resultData: resultData
        )
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        createdAt = values.createdAt
        modifiedAt = values.modifiedAt
        deviceID = values.deviceID
        barcode = values.barcode
        isCorrection = values.isCorrection
        food = resolver.model(values.foodID, as: Food.self)
        frontPhotoData = values.frontPhotoData
        panelPhotoData = values.panelPhotoData
        stateRaw = values.stateRaw
        resultData = values.resultData
    }

    public static func makeForUndo() -> PendingScan {
        PendingScan(deviceID: nil, barcode: nil, frontPhotoData: nil, panelPhotoData: nil)
    }

    public static var undoPropertyNames: Set<String> {
        [
            "createdAt", "modifiedAt", "deviceID", "barcode", "isCorrection", "food",
            "frontPhotoData", "panelPhotoData", "stateRaw", "resultData",
        ]
    }
}

extension PendingHealthDeletion: UndoableModel {
    public struct UndoValues {
        var syncIdentifier: String
        var kindRaw: String
        var createdAt: Date
    }

    public var undoValues: UndoValues {
        UndoValues(syncIdentifier: syncIdentifier, kindRaw: kindRaw, createdAt: createdAt)
    }

    public func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver) {
        syncIdentifier = values.syncIdentifier
        kindRaw = values.kindRaw
        createdAt = values.createdAt
    }

    public static func makeForUndo() -> PendingHealthDeletion {
        PendingHealthDeletion(syncIdentifier: "", kind: .weight)
    }

    public static var undoPropertyNames: Set<String> {
        ["syncIdentifier", "kindRaw", "createdAt"]
    }

    /// Records a tombstone unless one for the same record is already
    /// pending. Redoing a deletion re-creates the tombstone its undo
    /// removed, so it mustn't add a second.
    static func insertIfMissing(syncIdentifier: String, kind: Kind, in context: ModelContext) {
        let descriptor = FetchDescriptor<PendingHealthDeletion>(predicate: #Predicate { $0.syncIdentifier == syncIdentifier })
        let existing = (try? context.fetchCount(descriptor)) ?? 0
        if existing == 0 {
            context.insert(PendingHealthDeletion(syncIdentifier: syncIdentifier, kind: kind))
        }
    }
}

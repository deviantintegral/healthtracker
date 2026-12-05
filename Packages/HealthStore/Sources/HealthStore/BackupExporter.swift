import Foundation
import HealthCore
import SwiftData

/// Builds a `HealthBackup` from the store. Read-only.
///
/// Every stored attribute of every synced model is mapped (a test walks the
/// schema to enforce it). Device-local state is left out: unit preferences
/// live in `UserDefaults`, and `HealthSyncState` describes this device's own
/// Health sync. `PendingHealthDeletion` tombstones are Health bookkeeping,
/// not user data, so they stay out too.
public enum BackupExporter {
    public static func backup(from context: ModelContext, exportedAt: Date = .now, appVersion: String? = nil) throws -> HealthBackup {
        // Sorted so the same data always exports the same file.
        let foods = try context.fetch(FetchDescriptor<Food>()).sorted {
            ($0.createdAt, $0.name, $0.modifiedAt, $0.brand ?? "") < ($1.createdAt, $1.name, $1.modifiedAt, $1.brand ?? "")
        }
        // Foods have no stable identifier in the store, so the file numbers
        // them and entries refer to those numbers.
        var foodIDs: [PersistentIdentifier: String] = [:]
        for (index, food) in foods.enumerated() {
            foodIDs[food.persistentModelID] = "food-\(index + 1)"
        }

        let meals = try context.fetch(FetchDescriptor<Meal>()).sorted {
            ($0.timestamp, $0.timeZoneIdentifier, $0.firstEntryKey) < ($1.timestamp, $1.timeZoneIdentifier, $1.firstEntryKey)
        }
        let weights = try context.fetch(FetchDescriptor<WeightEntry>()).sorted {
            ($0.timestamp, $0.syncID.uuidString) < ($1.timestamp, $1.syncID.uuidString)
        }
        let goals = try context.fetch(FetchDescriptor<CalorieGoal>()).sorted {
            ($0.effectiveFrom, $0.createdAt, $0.kilocalories) < ($1.effectiveFrom, $1.createdAt, $1.kilocalories)
        }
        let activity = try context.fetch(FetchDescriptor<DailyActivity>()).sorted {
            ($0.day, $0.updatedAt, $0.activeKilocalories) < ($1.day, $1.updatedAt, $1.activeKilocalories)
        }
        let scans = try context.fetch(FetchDescriptor<PendingScan>()).sorted {
            ($0.createdAt, $0.modifiedAt, $0.barcode ?? "") < ($1.createdAt, $1.modifiedAt, $1.barcode ?? "")
        }

        return HealthBackup(
            exportedAt: exportedAt,
            appVersion: appVersion,
            foods: foods.map { food in
                HealthBackup.Food(
                    id: foodIDs[food.persistentModelID],
                    name: food.name,
                    brand: food.brand,
                    notes: food.notes,
                    labelBasis: food.labelBasis,
                    servingSizes: food.servingSizes,
                    nutrients: food.nutrients,
                    createdAt: food.createdAt,
                    modifiedAt: food.modifiedAt,
                    thumbnail: food.thumbnailData,
                    isFavorite: food.isFavorite,
                    recipeServings: food.recipeServings,
                    recipeCookedWeightGrams: food.recipeCookedWeightGrams,
                    incompleteNutrients: food.incompleteNutrients.backupValue,
                    // Ingredients are written in the recipe's order, which a
                    // restore numbers again from 0.
                    ingredients: food.isRecipe
                        ? food.sortedIngredients.map { ingredient in
                            let snapshot = ingredient.snapshot
                            return HealthBackup.RecipeIngredient(
                                foodID: ingredient.food.flatMap { foodIDs[$0.persistentModelID] },
                                amount: ingredient.amount,
                                name: snapshot.name,
                                brand: snapshot.brand,
                                labelBasis: snapshot.basis,
                                servingSizes: snapshot.servingSizes,
                                nutrients: snapshot.nutrients,
                                incompleteNutrients: snapshot.incomplete.backupValue,
                                createdAt: ingredient.createdAt
                            )
                        }
                        : nil,
                    referenceID: food.referenceID,
                    barcode: food.barcode,
                    rating: food.rating,
                    recipeMethod: food.recipeMethod,
                    recipeSourceURL: food.recipeSourceURL
                )
            },
            meals: meals.map { meal in
                HealthBackup.Meal(
                    timestamp: meal.timestamp,
                    timeZone: meal.timeZoneIdentifier,
                    mealType: meal.mealTypeRaw,
                    note: meal.note,
                    entries: meal.sortedEntries.map { entry in
                        HealthBackup.FoodEntry(
                            syncID: entry.syncID,
                            healthSyncVersion: entry.healthSyncVersion,
                            foodID: entry.food.flatMap { foodIDs[$0.persistentModelID] },
                            name: entry.name,
                            brand: entry.brand,
                            amount: entry.amount,
                            labelBasis: entry.snapshotBasis,
                            servingSizes: entry.snapshotServingSizes,
                            labelNutrients: entry.labelNutrients,
                            createdAt: entry.createdAt,
                            incompleteNutrients: entry.incompleteNutrients.backupValue
                        )
                    }
                )
            },
            weights: weights.map { weight in
                HealthBackup.Weight(
                    syncID: weight.syncID,
                    healthSyncVersion: weight.healthSyncVersion,
                    timestamp: weight.timestamp,
                    kilograms: weight.kilograms,
                    note: weight.note,
                    origin: weight.originRaw,
                    healthSourceName: weight.healthSourceName,
                    healthSampleUUID: weight.healthSampleUUID
                )
            },
            calorieGoals: goals.map { goal in
                HealthBackup.CalorieGoal(
                    effectiveFrom: goal.effectiveFrom,
                    timeZone: goal.timeZoneIdentifier,
                    kilocalories: goal.kilocalories,
                    createdAt: goal.createdAt
                )
            },
            dailyActivity: activity.map { record in
                HealthBackup.DailyActivity(
                    day: record.day,
                    timeZone: record.timeZoneIdentifier,
                    activeKilocalories: record.activeKilocalories,
                    updatedAt: record.updatedAt
                )
            },
            pendingScans: scans.isEmpty ? nil : scans.map { scan in
                HealthBackup.PendingScan(
                    createdAt: scan.createdAt,
                    modifiedAt: scan.modifiedAt,
                    deviceID: scan.deviceID,
                    barcode: scan.barcode,
                    isCorrection: scan.isCorrection,
                    foodID: scan.food.flatMap { foodIDs[$0.persistentModelID] },
                    frontPhoto: scan.frontPhotoData,
                    panelPhoto: scan.panelPhotoData,
                    state: scan.stateRaw,
                    result: scan.result
                )
            }
        )
    }
}

extension Set<Nutrient> {
    /// Sorted raw values, or `nil` when empty, as the store keeps them.
    var backupValue: [String]? {
        isEmpty ? nil : map(\.rawValue).sorted()
    }

    /// The nutrients a backup lists, leaving out names this version
    /// doesn't know.
    init(backupValue: [String]?) {
        self.init((backupValue ?? []).compactMap(Nutrient.init(rawValue:)))
    }
}

private extension Meal {
    /// Breaks ties between meals logged at the same instant.
    var firstEntryKey: String { sortedEntries.first?.syncID.uuidString ?? "" }
}

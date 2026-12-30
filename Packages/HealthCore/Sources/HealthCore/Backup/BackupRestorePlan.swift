import Foundation

/// What a restore writes from a backup, and what it leaves out.
///
/// Decoding is lenient, so a damaged field reads as missing. A record whose
/// required fields are missing is skipped rather than restored with
/// defaults: a default weight of 0 kg, a meal dated now, or an entry with no
/// nutrients would be wrong, and would be written to Apple Health.
///
/// Weights imported from Apple Health (`origin` other than `app`) are never
/// restored. They are Health's data: the restore leaves those on the device
/// alone, and Health sync keeps them current on every device. Restoring them
/// from a file could bring back a sample since deleted in Health, which the
/// app could then never remove. A weight with no readable `origin` is
/// treated the same way, so it can't be written to Health as a duplicate.
public struct BackupRestorePlan: Equatable, Sendable {
    /// The records to restore.
    public var records: HealthBackup
    /// Weights from Apple Health in the file, left to Health sync.
    public var healthWeights: Int
    /// Records skipped because a required field is missing or unreadable,
    /// including the entries of a skipped meal.
    public var unreadable: Int

    public init(_ backup: HealthBackup) {
        var records = backup
        records.foods = backup.foods.compactMap(\.restorable)
        records.meals = backup.meals.compactMap(\.restorable)
        let appWeights = backup.weights.filter { $0.origin == WeightOrigin.app }
        records.weights = appWeights.filter(\.isRestorable)
        records.calorieGoals = backup.calorieGoals.filter(\.isRestorable)
        records.dailyActivity = backup.dailyActivity.filter(\.isRestorable)
        // A correction for a food that isn't restored has nothing to check.
        let foodIDs = Set(records.foods.compactMap(\.id))
        records.pendingScans = backup.pendingScans.map { scans in
            scans.filter { $0.isRestorable(foodIDs: foodIDs) }
        }
        records.weightGoal = backup.weightGoal.flatMap { $0.isRestorable ? $0 : nil }
        records.restaurantMenus = backup.restaurantMenus?.filter(\.isRestorable)
        records.nutrientGoals = backup.nutrientGoals?.compactMap(\.restorable)
        self.records = records
        healthWeights = backup.weights.count - appWeights.count
        unreadable = backup.summary.recordCount - records.summary.recordCount - healthWeights
    }

    private enum WeightOrigin {
        static let app = "app"
    }
}

extension HealthBackup {
    /// The records a restore writes; see `BackupRestorePlan`.
    public var restorePlan: BackupRestorePlan { BackupRestorePlan(self) }
}

private extension Double {
    var isPlausibleAmount: Bool { isFinite && self >= 0 }
}

private extension HealthBackup.Food {
    /// The food with its restorable ingredients, or `nil` if its label is
    /// unreadable. A recipe keeps its stored nutrition either way. A skipped
    /// food's ingredients count as skipped too.
    var restorable: HealthBackup.Food? {
        guard name != nil, labelBasis != nil, nutrients != nil else { return nil }
        var food = self
        food.ingredients = ingredients?.filter(\.isRestorable)
        return food
    }
}

private extension HealthBackup.RecipeIngredient {
    var isRestorable: Bool {
        guard let amount, labelBasis != nil, nutrients != nil else { return false }
        return amount.isAboveZero
    }
}

extension EntryAmount {
    /// Whether the amount is a finite number above zero.
    var isAboveZero: Bool {
        switch self {
        case .servings(let count, _): return count.isFinite && count > 0
        case .grams(let value), .milliliters(let value): return value.isFinite && value > 0
        }
    }
}

private extension HealthBackup.Meal {
    /// The meal with its restorable entries, or `nil` if the meal itself
    /// can't be placed in time.
    var restorable: HealthBackup.Meal? {
        guard timestamp != nil else { return nil }
        var meal = self
        meal.entries = entries?.filter(\.isRestorable)
        return meal
    }
}

private extension HealthBackup.FoodEntry {
    var isRestorable: Bool {
        guard let amount, labelBasis != nil, labelNutrients != nil else { return false }
        switch amount {
        case .servings(let count, _): return count.isFinite && count > 0
        case .grams(let value), .milliliters(let value): return value.isFinite && value > 0
        }
    }
}

private extension HealthBackup.Weight {
    var isRestorable: Bool {
        guard timestamp != nil, let kilograms else { return false }
        return kilograms.isFinite && kilograms > 0
    }
}

private extension HealthBackup.CalorieGoal {
    var isRestorable: Bool {
        effectiveFrom != nil && kilocalories?.isPlausibleAmount == true
    }
}

private extension HealthBackup.NutrientGoal {
    /// The goal, or `nil` when it doesn't say which nutrient, from when, or
    /// how much. Only `cleared` ends a goal: a missing amount may be a
    /// damaged one. A cleared record's amount, if any, means nothing.
    var restorable: HealthBackup.NutrientGoal? {
        guard let nutrient, !nutrient.isEmpty, effectiveFrom != nil else { return nil }
        guard cleared == true else { return amount?.isPlausibleAmount == true ? self : nil }
        var goal = self
        goal.amount = nil
        return goal
    }
}

private extension HealthBackup.DailyActivity {
    var isRestorable: Bool {
        day != nil && activeKilocalories?.isPlausibleAmount == true
    }
}

private extension HealthBackup.WeightGoal {
    /// A goal needs its goal weight; the start and target day are optional.
    var isRestorable: Bool {
        guard let goalKilograms else { return false }
        return goalKilograms.isFinite && goalKilograms > 0
    }
}

private extension HealthBackup.RestaurantMenu {
    /// Without its identifier a menu would lose the foods copied from it,
    /// and every menu has a name.
    var isRestorable: Bool {
        guard identifier != nil, let name else { return false }
        return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

private extension HealthBackup.PendingScan {
    /// A scan needs its photos or its result to be reviewed, and a
    /// correction needs its food.
    func isRestorable(foodIDs: Set<String>) -> Bool {
        guard frontPhoto != nil || panelPhoto != nil || result != nil else { return false }
        if isCorrection == true {
            guard let foodID, foodIDs.contains(foodID) else { return false }
        }
        return true
    }
}

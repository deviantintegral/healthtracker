import Foundation
import HealthCore
import SwiftData

/// Replaces the app's own records with a backup's, in one save.
///
/// The backup must already be decoded and validated (`HealthBackupCodec`),
/// so a bad file never touches the store. Use `BackupService`, which writes
/// a safety backup of the current data first. Only `HealthBackup.restorePlan`
/// is restored: records with missing required fields, and weights from
/// Apple Health, are left out.
///
/// Apple Health's data stays put, so a restore is safe on any device, even
/// one that doesn't sync with Health (a Mac) whose changes reach the iPhone
/// through iCloud:
/// - Weights imported from Health stay as they are and aren't restored from
///   the file. Health sync adds, updates and removes them as before. The
///   query anchors are kept, so deletions Health reports later still apply.
/// - Days of Active Energy already on the device stay. The backup only adds
///   days the device doesn't have. This device's last sync date is cleared,
///   so its next Health sync re-reads Active Energy from the start.
///
/// The app's own records are replaced:
/// - Restored weights and food entries keep their sync identifiers and
///   versions, so Health replaces its samples instead of gaining copies.
///   This device's written versions (in `HealthSyncState`) are kept, so a
///   record restored at an older version than Health holds is rewritten
///   above it (`HealthSyncVersion.toWrite`).
/// - App-written records the restore removes get a `PendingHealthDeletion`
///   tombstone, as any deletion does, so their samples leave Health too.
public enum BackupRestorer {
    /// Replaces the app's records with `backup`'s and saves. Returns what
    /// was restored. If anything throws, the context is rolled back and the
    /// store is unchanged.
    @discardableResult
    public static func replaceAll(with backup: HealthBackup, in context: ModelContext) throws -> HealthBackup.Summary {
        try replaceAll(with: backup, in: context, beforeSave: {})
    }

    /// Empties the store for Fresh Start and saves. Use
    /// `BackupService.freshStart(removingHealthSamples:)`, which writes a
    /// safety backup first.
    ///
    /// It restores an empty backup with every rule above, and also deletes
    /// every day of Active Energy, all in the same save:
    /// - Foods, recipes, restaurant menus, meals, food entries, calorie
    ///   and nutrient goals, the weight goal, the profile and the app's
    ///   weights are gone.
    /// - `removingHealthSamples` decides what happens in Apple Health.
    ///   When true, each removed app weight and food entry gets a
    ///   `PendingHealthDeletion` tombstone, as a restore does, so its
    ///   samples leave Health at the next sync. When false (keep mode), no
    ///   tombstone is written and nothing in Health changes: later syncs
    ///   delete nothing, and never import the app's own samples back.
    /// - Weights imported from Health, tombstones already queued, the query
    ///   anchors, this device's written versions, the dietary types it may
    ///   write and its food leftovers (samples left in Health while a type
    ///   was off, which the engine deletes when the type is back) stay. Only
    ///   the last sync date is cleared, so the next sync re-reads every day
    ///   of Active Energy.
    ///
    /// If anything throws, the context is rolled back and the store is
    /// unchanged.
    public static func eraseAll(removingHealthSamples: Bool, in context: ModelContext) throws {
        try eraseAll(removingHealthSamples: removingHealthSamples, in: context, beforeSave: {})
    }

    /// `beforeSave` runs after every change is made and before the save;
    /// tests throw from it to check the rollback.
    static func eraseAll(removingHealthSamples: Bool, in context: ModelContext, beforeSave: () throws -> Void) throws {
        try replaceAll(with: HealthBackup(), erasing: true, tombstones: removingHealthSamples, in: context, beforeSave: beforeSave)
    }

    /// `beforeSave` runs after every change is made and before the save;
    /// tests throw from it to check the rollback.
    static func replaceAll(with backup: HealthBackup, in context: ModelContext, beforeSave: () throws -> Void) throws -> HealthBackup.Summary {
        try replaceAll(with: backup, erasing: false, tombstones: true, in: context, beforeSave: beforeSave)
    }

    /// The restore, shared by `replaceAll` and `eraseAll`. `erasing`
    /// deletes every day of Active Energy before the backup's days are
    /// added; `tombstones` says whether removed app records leave Health.
    @discardableResult
    private static func replaceAll(
        with backup: HealthBackup,
        erasing: Bool,
        tombstones: Bool,
        in context: ModelContext,
        beforeSave: () throws -> Void
    ) throws -> HealthBackup.Summary {
        let records = backup.restorePlan.records
        do {
            try removeAppRecords(keeping: records, tombstones: tombstones, in: context)
            if erasing {
                for day in try context.fetch(FetchDescriptor<DailyActivity>()) { context.delete(day) }
            }
            try insert(records, in: context)
            try replaceGoals(with: records.calorieGoals, in: context)
            try replaceNutrientGoals(with: records.nutrientGoals ?? [], in: context)
            try addMissingActivity(from: records.dailyActivity, in: context)
            for state in try context.fetch(FetchDescriptor<HealthSyncState>()) {
                state.lastSyncDate = nil
            }
            try beforeSave()
            try context.save()
            return records.summary
        } catch {
            context.rollback()
            throw error
        }
    }

    /// Deletes the app's records that the restore replaces. Calorie
    /// and nutrient goals are replaced in place (`replaceGoals`,
    /// `replaceNutrientGoals`), and Health's data stays.
    /// With `tombstones`, removed app weights and food entries that aren't
    /// in `backup` get a `PendingHealthDeletion`, so their samples leave
    /// Health; without, Health keeps them.
    private static func removeAppRecords(keeping backup: HealthBackup, tombstones: Bool, in context: ModelContext) throws {
        let restoredWeights = Set(backup.weights.compactMap(\.syncID))
        let restoredEntries = Set(backup.meals.flatMap { $0.entries ?? [] }.compactMap(\.syncID))

        for weight in try context.fetch(FetchDescriptor<WeightEntry>()) where weight.origin == .app {
            if tombstones, !restoredWeights.contains(weight.syncID) {
                context.insert(PendingHealthDeletion(syncIdentifier: weight.healthSyncIdentifier, kind: .weight))
            }
            context.delete(weight)
        }
        for entry in try context.fetch(FetchDescriptor<FoodEntry>()) {
            if tombstones, !restoredEntries.contains(entry.syncID) {
                context.insert(PendingHealthDeletion(syncIdentifier: entry.healthSyncIdentifier, kind: .food))
            }
            context.delete(entry)
        }
        for record in try context.fetch(FetchDescriptor<Meal>()) { context.delete(record) }
        // A food's delete cascades to its pending corrections; this also
        // removes drafts, which have no food.
        for record in try context.fetch(FetchDescriptor<PendingScan>()) { context.delete(record) }
        // A food's delete cascades to its recipe rows; this also catches
        // rows whose recipe sync never delivered.
        for record in try context.fetch(FetchDescriptor<RecipeIngredient>()) { context.delete(record) }
        for record in try context.fetch(FetchDescriptor<Food>()) { context.delete(record) }
        // Duplicates from sync included; a backup without them restores as
        // no goal and no profile.
        for record in try context.fetch(FetchDescriptor<WeightGoal>()) { context.delete(record) }
        for record in try context.fetch(FetchDescriptor<UserProfile>()) { context.delete(record) }
        for record in try context.fetch(FetchDescriptor<RestaurantMenu>()) { context.delete(record) }
    }

    /// Inserts the backup's foods with their recipe ingredients, meals with
    /// their entries, app weights and restaurant menus. The plan has already dropped records
    /// missing a required field, so the fallbacks here only cover optional
    /// ones. Recipes keep the nutrition in the file; nothing is recalculated.
    private static func insert(_ backup: HealthBackup, in context: ModelContext) throws {
        let now = Date.now
        var foodsByID: [String: Food] = [:]
        var recipes: [(Food, [HealthBackup.RecipeIngredient])] = []
        for record in backup.foods {
            let food = Food(
                name: record.name ?? "",
                brand: record.brand,
                notes: record.notes,
                labelBasis: record.labelBasis ?? .per100Grams,
                servingSizes: record.servingSizes ?? [],
                nutrients: record.nutrients ?? NutrientValues()
            )
            food.createdAt = record.createdAt ?? now
            food.modifiedAt = record.modifiedAt ?? food.createdAt
            food.thumbnailData = record.thumbnail
            food.panelPhotoData = record.panelPhoto
            food.isFavorite = record.isFavorite ?? false
            food.recipeServings = record.recipeServings
            food.recipeCookedWeightGrams = record.recipeCookedWeightGrams
            food.incompleteNutrients = Set(backupValue: record.incompleteNutrients)
            food.referenceID = record.referenceID
            food.barcode = record.barcode
            // Only recipes are rated; a value out of range reads as unrated.
            food.rating = record.recipeServings == nil ? nil : RecipeRating.normalized(record.rating)
            food.recipeMethod = record.recipeMethod
            food.recipeSourceURL = record.recipeSourceURL
            // Kept even when its menu isn't in the file, as when a menu is
            // deleted.
            food.menuItemID = record.menuItemID
            context.insert(food)
            if let id = record.id, foodsByID[id] == nil {
                foodsByID[id] = food
            }
            if let ingredients = record.ingredients, !ingredients.isEmpty {
                recipes.append((food, ingredients))
            }
        }

        // After every food exists, so an ingredient can link to a food later
        // in the file. As with entries, an ingredient whose food isn't in the
        // file keeps its snapshot and links to nothing.
        for (recipe, records) in recipes {
            for (position, record) in records.enumerated() {
                guard let amount = record.amount, let basis = record.labelBasis, let nutrients = record.nutrients else { continue }
                let snapshot = IngredientSnapshot(
                    name: record.name ?? "",
                    brand: record.brand,
                    basis: basis,
                    servingSizes: record.servingSizes ?? [],
                    nutrients: nutrients,
                    incomplete: Set(backupValue: record.incompleteNutrients)
                )
                let ingredient = RecipeIngredient(snapshot: snapshot, amount: amount, position: position)
                ingredient.createdAt = record.createdAt ?? recipe.createdAt
                context.insert(ingredient)
                ingredient.recipe = recipe
                ingredient.food = record.foodID.flatMap { foodsByID[$0] }
            }
        }

        for record in backup.meals {
            guard let timestamp = record.timestamp else { continue }
            let meal = Meal(
                timestamp: timestamp,
                timeZone: zone(record.timeZone),
                mealType: record.mealType.flatMap(MealType.init(rawValue:)),
                note: record.note
            )
            context.insert(meal)
            for entryRecord in record.entries ?? [] {
                guard let amount = entryRecord.amount, let basis = entryRecord.labelBasis, let labelNutrients = entryRecord.labelNutrients else { continue }
                let entry = FoodEntry(
                    name: entryRecord.name ?? "",
                    brand: entryRecord.brand,
                    basis: basis,
                    servingSizes: entryRecord.servingSizes ?? [],
                    labelNutrients: labelNutrients,
                    incompleteNutrients: Set(backupValue: entryRecord.incompleteNutrients),
                    amount: amount
                )
                entry.syncID = entryRecord.syncID ?? UUID()
                entry.healthSyncVersion = entryRecord.healthSyncVersion ?? 1
                entry.createdAt = entryRecord.createdAt ?? meal.timestamp
                entry.isQuickCalories = entryRecord.isQuickCalories == true
                context.insert(entry)
                entry.meal = meal
                // A quick calories entry has no food, even if a hand-edited
                // file names one: its edit helper relies on that.
                entry.food = entry.isQuickCalories ? nil : entryRecord.foodID.flatMap { foodsByID[$0] }
            }
        }

        // The plan has dropped corrections whose food isn't restored.
        for record in backup.pendingScans ?? [] {
            let food = record.foodID.flatMap { foodsByID[$0] }
            if record.isCorrection == true, food == nil { continue }
            let scan = PendingScan(
                deviceID: record.deviceID,
                barcode: record.barcode,
                food: food,
                frontPhotoData: record.frontPhoto,
                panelPhotoData: record.panelPhoto
            )
            scan.createdAt = record.createdAt ?? now
            scan.modifiedAt = record.modifiedAt ?? scan.createdAt
            scan.state = record.state.flatMap(PendingScan.State.init(rawValue:)) ?? (record.result == nil ? .waiting : .ready)
            scan.result = record.result
            context.insert(scan)
        }

        for record in backup.weights {
            guard let timestamp = record.timestamp, let kilograms = record.kilograms else { continue }
            let weight = WeightEntry(timestamp: timestamp, kilograms: kilograms, note: record.note)
            weight.syncID = record.syncID ?? UUID()
            weight.healthSyncVersion = record.healthSyncVersion ?? 1
            weight.origin = .app
            context.insert(weight)
        }

        // Inserted as stored rather than through `WeightGoal.set`, which
        // would take a new start weight from today's trend.
        if let record = backup.weightGoal, let goalKilograms = record.goalKilograms {
            let timeZone = zone(record.timeZone)
            let goal = WeightGoal(
                goalKilograms: goalKilograms,
                startKilograms: record.startKilograms,
                targetDay: record.targetDay.map { LoggedDay(date: $0, timeZone: timeZone) },
                timeZone: timeZone
            )
            goal.createdAt = record.createdAt ?? now
            goal.updatedAt = record.updatedAt ?? goal.createdAt
            context.insert(goal)
        }

        if let record = backup.userProfile {
            let profile = UserProfile()
            profile.birthDate = record.birthDate
            // An unknown value reads as not set.
            profile.sex = record.sex.flatMap(BodySex.init(rawValue:)) ?? .notSet
            profile.heightCentimetres = record.heightCentimetres
            profile.createdAt = record.createdAt ?? now
            profile.updatedAt = record.updatedAt ?? profile.createdAt
            context.insert(profile)
        }

        // Inserted as stored rather than through `RestaurantMenuStore`,
        // which would give a new identifier and import date.
        for record in backup.restaurantMenus ?? [] {
            guard let identifier = record.identifier, let name = record.name else { continue }
            let menu = RestaurantMenu(name: name)
            menu.syncID = identifier
            menu.createdAt = record.createdAt ?? now
            menu.modifiedAt = record.modifiedAt ?? menu.createdAt
            menu.importedAt = record.importedAt
            menu.sourceURL = record.sourceURL
            menu.sourceFileName = record.sourceFileName
            menu.items = record.items ?? []
            context.insert(menu)
        }
    }

    /// Sets each of the backup's goals through `CalorieGoal.set`, which
    /// updates a goal already on that day, then deletes every other goal.
    /// Nothing is deleted before the helper looks for that day's goal, so
    /// it never updates a record that's about to be deleted.
    private static func replaceGoals(with goals: [HealthBackup.CalorieGoal], in context: ModelContext) throws {
        var kept = Set<ObjectIdentifier>()
        // Oldest first, so the latest goal for a day wins.
        for record in goals.sorted(by: { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }) {
            guard let effectiveFrom = record.effectiveFrom, let kilocalories = record.kilocalories else { continue }
            let timeZone = zone(record.timeZone)
            let day = LoggedDay(date: effectiveFrom, timeZone: timeZone)
            let goal = try CalorieGoal.set(
                kilocalories: kilocalories, from: day, source: CalorieGoalSource(storedValue: record.source),
                timeZone: timeZone, in: context)
            if let createdAt = record.createdAt { goal.createdAt = createdAt }
            kept.insert(ObjectIdentifier(goal))
        }
        for goal in try context.fetch(FetchDescriptor<CalorieGoal>()) where !kept.contains(ObjectIdentifier(goal)) {
            context.delete(goal)
        }
    }

    /// `replaceGoals` for nutrient goals, through `NutrientGoal.set`.
    private static func replaceNutrientGoals(with goals: [HealthBackup.NutrientGoal], in context: ModelContext) throws {
        var kept = Set<ObjectIdentifier>()
        // Oldest first, ties as `NutrientGoalSelector` breaks them, so the
        // goal in force for a day stays the one in force.
        for record in goals.sorted(by: { $0.writtenOrder < $1.writtenOrder }) {
            guard let nutrient = record.nutrient, let effectiveFrom = record.effectiveFrom else { continue }
            let timeZone = zone(record.timeZone)
            let day = LoggedDay(date: effectiveFrom, timeZone: timeZone)
            let goal = try NutrientGoal.set(nutrientRaw: nutrient, amount: record.amount, from: day, timeZone: timeZone, in: context)
            // The helper keeps an updated record's time zone and dates it now.
            goal.effectiveFrom = day.start(in: timeZone)
            goal.timeZoneIdentifier = timeZone.identifier
            if let createdAt = record.createdAt { goal.createdAt = createdAt }
            if let updatedAt = record.updatedAt ?? record.createdAt { goal.updatedAt = updatedAt }
            kept.insert(ObjectIdentifier(goal))
        }
        for goal in try context.fetch(FetchDescriptor<NutrientGoal>()) where !kept.contains(ObjectIdentifier(goal)) {
            context.delete(goal)
        }
    }

    /// Adds the backup's Active Energy for days the device has none of.
    /// Days already here came from Health and stay; Health is the source of
    /// truth, and the next sync re-reads every day.
    private static func addMissingActivity(from days: [HealthBackup.DailyActivity], in context: ModelContext) throws {
        // Newest first, so the latest record for a day wins.
        for record in days.sorted(by: { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }) {
            guard let date = record.day, let kilocalories = record.activeKilocalories else { continue }
            let timeZone = zone(record.timeZone)
            let day = LoggedDay(date: date, timeZone: timeZone)
            guard try DailyActivityStore.activity(for: day, in: context) == nil else { continue }
            let activity = try DailyActivityStore.upsert(day: day, timeZone: timeZone, activeKilocalories: kilocalories, in: context)
            if let updatedAt = record.updatedAt { activity.updatedAt = updatedAt }
        }
    }

    private static func zone(_ identifier: String?) -> TimeZone {
        identifier.flatMap(TimeZone.init(identifier:)) ?? .current
    }
}

private extension HealthBackup.NutrientGoal {
    var writtenOrder: (Date, Date, Double) {
        (updatedAt ?? createdAt ?? .distantPast, createdAt ?? .distantPast, amount ?? -.infinity)
    }
}

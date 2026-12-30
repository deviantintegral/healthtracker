import Foundation
import SwiftData

/// Lists every schema version in order. Each schema change adds a new
/// `VersionedSchema` here and, when needed, a migration stage.
public enum HealthStoreMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [SchemaV2.self, SchemaV3.self, SchemaV4.self, SchemaV5.self, SchemaV6.self, SchemaV7.self, SchemaV8.self, SchemaV9.self, SchemaV10.self, SchemaV11.self, SchemaV12.self, SchemaV13.self, SchemaV14.self, SchemaV15.self, SchemaV16.self, SchemaV17.self, SchemaV18.self] }

    public static var stages: [MigrationStage] { [migrateV2toV3, migrateV3toV4, migrateV4toV5, migrateV5toV6, migrateV6toV7, migrateV7toV8, migrateV8toV9, migrateV9toV10, migrateV10toV11, migrateV11toV12, migrateV12toV13, migrateV13toV14, migrateV14toV15, migrateV15toV16, migrateV16toV17, migrateV17toV18] }

    /// V2 → V3 adds columns and models only. A lightweight migration would
    /// give every existing row the same `syncID` default, so afterwards each
    /// WeightEntry and FoodEntry gets its own identifier, and existing
    /// weights (all entered in the app) are marked app-origin.
    ///
    /// The identifiers are derived from the rows' own synced values
    /// (`MigrationSyncID`), not drawn at random: with iCloud on, every
    /// device migrates the same rows, and must pick the same identifiers or
    /// Health gets each food and weight once per device.
    static var migrateV2toV3: MigrationStage {
        .custom(
            fromVersion: SchemaV2.self,
            toVersion: SchemaV3.self,
            willMigrate: nil,
            didMigrate: { context in
                // Rows with equal keys (the same second, name or weight) are
                // numbered in turn; order them by their millisecond time and
                // other values so every device numbers them alike. Rows equal
                // in all of these are interchangeable.
                func milliseconds(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }
                let weights = try context.fetch(FetchDescriptor<SchemaV3.WeightEntry>())
                    .map { (key: MigrationSyncID.weightKey(timestamp: $0.timestamp, kilograms: $0.kilograms), row: $0) }
                    .sorted {
                        ($0.key, milliseconds($0.row.timestamp), $0.row.note ?? "")
                            < ($1.key, milliseconds($1.row.timestamp), $1.row.note ?? "")
                    }
                for (weight, id) in zip(weights, MigrationSyncID.identifiers(for: weights.map(\.key))) {
                    weight.row.syncID = id
                    weight.row.origin = .app
                }
                let entries = try context.fetch(FetchDescriptor<SchemaV3.FoodEntry>())
                    .map { (key: MigrationSyncID.foodEntryKey(createdAt: $0.createdAt, name: $0.name), row: $0) }
                    .sorted {
                        ($0.key, milliseconds($0.row.createdAt), $0.row.nutrients[.energy] ?? -1, milliseconds($0.row.meal?.timestamp ?? .distantPast))
                            < ($1.key, milliseconds($1.row.createdAt), $1.row.nutrients[.energy] ?? -1, milliseconds($1.row.meal?.timestamp ?? .distantPast))
                    }
                for (entry, id) in zip(entries, MigrationSyncID.identifiers(for: entries.map(\.key))) {
                    entry.row.syncID = id
                }
                try context.save()
            }
        )
    }

    /// V3 → V4 adds `Food.thumbnailData`, an optional column with no default
    /// to fill in, so a lightweight migration is enough.
    static var migrateV3toV4: MigrationStage {
        .lightweight(fromVersion: SchemaV3.self, toVersion: SchemaV4.self)
    }

    /// V4 → V5 adds `Food.isFavorite`, defaulting to `false`, so a
    /// lightweight migration is enough.
    static var migrateV4toV5: MigrationStage {
        .lightweight(fromVersion: SchemaV4.self, toVersion: SchemaV5.self)
    }

    /// V5 → V6 adds recipes: optional `Food` and `FoodEntry` columns, two
    /// optional `Food` relationships and the `RecipeIngredient` model. Every
    /// existing food reads as not a recipe and nothing as incomplete, so a
    /// lightweight migration is enough.
    static var migrateV5toV6: MigrationStage {
        .lightweight(fromVersion: SchemaV5.self, toVersion: SchemaV6.self)
    }

    /// V6 → V7 adds `Food.referenceID`, an optional column with no default
    /// to fill in (no existing food is a reference copy), so a lightweight
    /// migration is enough.
    static var migrateV6toV7: MigrationStage {
        .lightweight(fromVersion: SchemaV6.self, toVersion: SchemaV7.self)
    }

    /// V7 → V8 adds two optional columns to the device-local
    /// `HealthSyncState` (the remembered dietary types and the food
    /// leftovers). Both start empty, so a lightweight migration is enough.
    static var migrateV7toV8: MigrationStage {
        .lightweight(fromVersion: SchemaV7.self, toVersion: SchemaV8.self)
    }

    /// V8 → V9 adds `Food.barcode`, an optional column with no default to
    /// fill in (no existing food has a barcode), the `Food.pendingScans`
    /// relationship and the `PendingScan` model, so a lightweight migration
    /// is enough.
    static var migrateV8toV9: MigrationStage {
        .lightweight(fromVersion: SchemaV8.self, toVersion: SchemaV9.self)
    }

    /// V9 → V10 adds `Food.rating`, an optional column with no default to
    /// fill in (every existing recipe starts unrated), so a lightweight
    /// migration is enough.
    static var migrateV9toV10: MigrationStage {
        .lightweight(fromVersion: SchemaV9.self, toVersion: SchemaV10.self)
    }

    /// V10 → V11 adds two optional `Food` columns, a recipe's method and its
    /// source link. Existing recipes have neither, so a lightweight
    /// migration is enough.
    static var migrateV10toV11: MigrationStage {
        .lightweight(fromVersion: SchemaV10.self, toVersion: SchemaV11.self)
    }

    /// V11 → V12 adds `Food.panelPhotoData`, an optional externally stored
    /// column with no default to fill in (existing foods have no panel), so
    /// a lightweight migration is enough.
    static var migrateV11toV12: MigrationStage {
        .lightweight(fromVersion: SchemaV11.self, toVersion: SchemaV12.self)
    }

    /// V12 → V13 adds the `WeightGoal` and `UserProfile` models. Existing
    /// stores have neither (no goal, no profile), so a lightweight migration
    /// is enough.
    static var migrateV12toV13: MigrationStage {
        .lightweight(fromVersion: SchemaV12.self, toVersion: SchemaV13.self)
    }

    /// V13 → V14 adds `FoodEntry.isQuickCalories`, defaulted to false.
    /// Every existing entry is a food's entry, so a lightweight migration is
    /// enough.
    static var migrateV13toV14: MigrationStage {
        .lightweight(fromVersion: SchemaV13.self, toVersion: SchemaV14.self)
    }

    /// V14 → V15 adds the optional `CalorieGoal.sourceRaw`. Every existing
    /// goal reads as entered by hand (nil), so a lightweight migration is
    /// enough.
    static var migrateV14toV15: MigrationStage {
        .lightweight(fromVersion: SchemaV14.self, toVersion: SchemaV15.self)
    }

    /// V15 → V16 only marks the synced attributes for encryption in CloudKit.
    /// The local columns and their data are unchanged, so a lightweight
    /// migration is enough.
    static var migrateV15toV16: MigrationStage {
        .lightweight(fromVersion: SchemaV15.self, toVersion: SchemaV16.self)
    }

    /// V16 → V17 adds the `RestaurantMenu` model and the optional
    /// `Food.menuItemID`. Existing stores have no menus and no food copied
    /// from one, so a lightweight migration is enough.
    static var migrateV16toV17: MigrationStage {
        .lightweight(fromVersion: SchemaV16.self, toVersion: SchemaV17.self)
    }

    /// V17 → V18 adds the `NutrientGoal` model. Existing stores have no
    /// nutrient goals, so a lightweight migration is enough.
    static var migrateV17toV18: MigrationStage {
        .lightweight(fromVersion: SchemaV17.self, toVersion: SchemaV18.self)
    }
}

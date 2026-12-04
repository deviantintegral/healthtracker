import Foundation
import SwiftData

/// Lists every schema version in order. Each schema change adds a new
/// `VersionedSchema` here and, when needed, a migration stage.
public enum HealthStoreMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [SchemaV2.self, SchemaV3.self, SchemaV4.self] }

    public static var stages: [MigrationStage] { [migrateV2toV3, migrateV3toV4] }

    /// V2 → V3 adds columns and models only. A lightweight migration would
    /// give every existing row the same `syncID` default, so afterwards each
    /// WeightEntry and FoodEntry gets its own UUID, and existing weights
    /// (all entered in the app) are marked app-origin.
    static var migrateV2toV3: MigrationStage {
        .custom(
            fromVersion: SchemaV2.self,
            toVersion: SchemaV3.self,
            willMigrate: nil,
            didMigrate: { context in
                for weight in try context.fetch(FetchDescriptor<SchemaV3.WeightEntry>()) {
                    weight.syncID = UUID()
                    weight.origin = .app
                }
                for entry in try context.fetch(FetchDescriptor<SchemaV3.FoodEntry>()) {
                    entry.syncID = UUID()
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
}

import SwiftData

/// Lists every schema version in order. Each schema change adds a new
/// `VersionedSchema` here and, when needed, a migration stage.
public enum HealthStoreMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }

    public static var stages: [MigrationStage] { [] }
}

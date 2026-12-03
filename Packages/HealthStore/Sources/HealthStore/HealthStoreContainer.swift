import Foundation
import SwiftData

/// Where the app's data lives. The app picks one at launch; this package has
/// no compile-time flags.
public enum StoreConfiguration: Sendable, Equatable {
    /// Nothing is written to disk. For tests, previews and UI tests.
    case inMemory
    /// An on-disk store with CloudKit off. `nil` uses SwiftData's default
    /// location (Application Support, inside the sandbox on macOS).
    case local(url: URL? = nil)
    /// An on-disk store mirrored to the given CloudKit container's private
    /// database. Needs the iCloud entitlement, so only signed builds use it.
    case cloudKit(containerIdentifier: String, url: URL? = nil)
}

public enum HealthStoreContainer {
    /// The iCloud container reserved for HealthTracker.
    public static let cloudKitContainerIdentifier = "iCloud.ca.furrypaws.healthtracker"

    /// The current schema. Change this when a new `VersionedSchema` is added.
    public static var schema: Schema { Schema(versionedSchema: SchemaV1.self) }

    public static func modelConfiguration(for configuration: StoreConfiguration) -> ModelConfiguration {
        switch configuration {
        case .inMemory:
            return ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        case .local(let url):
            return onDisk(url: url, cloudKitDatabase: .none)
        case .cloudKit(let identifier, let url):
            return onDisk(url: url, cloudKitDatabase: .private(identifier))
        }
    }

    public static func make(_ configuration: StoreConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: schema,
            migrationPlan: HealthStoreMigrationPlan.self,
            configurations: [modelConfiguration(for: configuration)]
        )
    }

    private static func onDisk(url: URL?, cloudKitDatabase: ModelConfiguration.CloudKitDatabase) -> ModelConfiguration {
        if let url {
            return ModelConfiguration(schema: schema, url: url, cloudKitDatabase: cloudKitDatabase)
        }
        return ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: cloudKitDatabase)
    }
}

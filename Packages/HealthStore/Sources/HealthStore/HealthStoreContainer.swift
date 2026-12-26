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

/// Builds the app's `ModelContainer`. It has two configurations: the main
/// store (every synced model, mirrored to CloudKit in `.cloudKit`) and a
/// device-local store for `HealthSyncState`, which never mirrors.
public enum HealthStoreContainer {
    /// The iCloud container reserved for HealthTracker.
    public static let cloudKitContainerIdentifier = "iCloud.ca.furrypaws.healthtracker"

    /// The current schema. Change this when a new `VersionedSchema` is added.
    public static var schema: Schema { Schema(versionedSchema: SchemaV17.self) }

    /// The main store's models: everything except device-local state.
    static var mainSchema: Schema {
        Schema(SchemaV17.mainStoreModels, version: SchemaV17.versionIdentifier)
    }

    /// The entities that mirror to CloudKit when sync is on, by name.
    public static let syncedEntityNames: Set<String> = Set(mainSchema.entities.map(\.name))

    /// The device-local store's models.
    static var syncStateSchema: Schema {
        Schema(SchemaV17.deviceLocalModels, version: SchemaV17.versionIdentifier)
    }

    /// Name of the device-local configuration. With SwiftData's default
    /// location it is also the store's file name (`SyncState.store`).
    static let syncStateConfigurationName = "SyncState"

    /// The main store's configuration. It keeps its pre-V3 name and location
    /// so existing stores open and migrate in place.
    public static func modelConfiguration(for configuration: StoreConfiguration) -> ModelConfiguration {
        switch configuration {
        case .inMemory:
            return ModelConfiguration(schema: mainSchema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        case .local(let url):
            return onDisk(nil, schema: mainSchema, url: url, cloudKitDatabase: .none)
        case .cloudKit(let identifier, let url):
            return onDisk(nil, schema: mainSchema, url: url, cloudKitDatabase: .private(identifier))
        }
    }

    /// The device-local configuration for `HealthSyncState`. It never
    /// mirrors to CloudKit. With an explicit store URL it sits next to that
    /// store, named after it (`Name.store` → `Name-SyncState.store`).
    public static func syncStateConfiguration(for configuration: StoreConfiguration) -> ModelConfiguration {
        switch configuration {
        case .inMemory:
            return ModelConfiguration(
                syncStateConfigurationName,
                schema: syncStateSchema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: .none
            )
        case .local(let url), .cloudKit(_, let url):
            return onDisk(
                syncStateConfigurationName,
                schema: syncStateSchema,
                url: url.map(syncStateURL(besides:)),
                cloudKitDatabase: .none
            )
        }
    }

    /// Every configuration the container opens, main store first.
    public static func modelConfigurations(for configuration: StoreConfiguration) -> [ModelConfiguration] {
        [modelConfiguration(for: configuration), syncStateConfiguration(for: configuration)]
    }

    public static func make(_ configuration: StoreConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: schema,
            migrationPlan: HealthStoreMigrationPlan.self,
            configurations: modelConfigurations(for: configuration)
        )
    }

    static func syncStateURL(besides storeURL: URL) -> URL {
        let name = storeURL.deletingPathExtension().lastPathComponent
        return storeURL.deletingLastPathComponent().appending(path: "\(name)-\(syncStateConfigurationName).store")
    }

    private static func onDisk(
        _ name: String?,
        schema: Schema,
        url: URL?,
        cloudKitDatabase: ModelConfiguration.CloudKitDatabase
    ) -> ModelConfiguration {
        if let url {
            return ModelConfiguration(name, schema: schema, url: url, cloudKitDatabase: cloudKitDatabase)
        }
        return ModelConfiguration(name, schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: cloudKitDatabase)
    }
}

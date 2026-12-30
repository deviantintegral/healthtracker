import CoreData
import Foundation
import SwiftData

/// Creates the CloudKit Development schema on demand. SwiftData has no API
/// for this, so it uses Core Data with CloudKit over the same models, as
/// Apple's "Syncing model data across a person's devices" describes.
extension HealthStoreContainer {
    enum CloudKitSchemaError: Error {
        /// Core Data couldn't build a model from the SwiftData models.
        case noManagedObjectModel
    }

    /// The Core Data model of the main store, which is what mirrors to
    /// CloudKit. CloudKitSchemaRendering reads it too.
    package static func mainManagedObjectModel() throws -> NSManagedObjectModel {
        guard let model = NSManagedObjectModel.makeManagedObjectModel(for: SchemaV18.mainStoreModels) else {
            throw CloudKitSchemaError.noManagedObjectModel
        }
        return model
    }

    /// Creates every record type and field of the main store in the
    /// CloudKit Development environment, so they can be checked before they
    /// are deployed to Production. It waits for the network, and needs a
    /// signed build with the iCloud entitlement and a signed-in account.
    ///
    /// Call it before the app's `ModelContainer` exists. It uses an empty
    /// throwaway store, so the user's store isn't opened by two stacks.
    public static func initializeCloudKitSchema(containerIdentifier: String) throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "CloudKitSchema-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        // The pool releases the Core Data stack before the files are deleted
        // and before SwiftData starts mirroring.
        try autoreleasepool {
            let store = NSPersistentStoreDescription(url: directory.appending(path: "Schema.store"))
            store.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: containerIdentifier)
            store.shouldAddStoreAsynchronously = false

            let container = NSPersistentCloudKitContainer(name: "CloudKitSchema", managedObjectModel: try mainManagedObjectModel())
            container.persistentStoreDescriptions = [store]
            var loadError: (any Error)?
            container.loadPersistentStores { _, error in loadError = error }
            if let loadError { throw loadError }

            let coordinator = container.persistentStoreCoordinator
            defer { coordinator.persistentStores.forEach { try? coordinator.remove($0) } }
            try container.initializeCloudKitSchema()
        }
    }
}

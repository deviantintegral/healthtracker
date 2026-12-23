import CoreData
import SwiftData
import Testing
@testable import HealthStore

/// Every synced attribute must be encrypted in CloudKit. Once a field is in
/// the Production schema its encryption can't change, so a new attribute
/// that fails here needs `@Attribute(.allowsCloudEncryption)` before it ships.
struct CloudEncryptionTests {
    /// Settings > iCloud Sync waits for an upload after these are saved.
    @Test func healthSyncStateIsNotASyncedEntity() {
        #expect(HealthStoreContainer.syncedEntityNames.count == SchemaV16.mainStoreModels.count)
        #expect(HealthStoreContainer.syncedEntityNames.contains("Food"))
        #expect(!HealthStoreContainer.syncedEntityNames.contains("HealthSyncState"))
    }

    @Test func everySyncedAttributeIsEncrypted() {
        let entities = HealthStoreContainer.mainSchema.entities
        #expect(entities.count == SchemaV16.mainStoreModels.count)
        let attributes = entities.flatMap { entity in entity.attributes.map { (entity: entity, attribute: $0) } }
        #expect(!attributes.isEmpty)
        let unencrypted = attributes
            .filter { !$0.attribute.options.contains(.allowsCloudEncryption) }
            .map { "\($0.entity.name).\($0.attribute.name)" }
        #expect(unencrypted.sorted() == [])
    }

    /// `initializeCloudKitSchema` creates the CloudKit schema from the Core
    /// Data model, so that model must match SwiftData's, encryption included.
    @Test func coreDataModelMatchesTheSchemaAndIsEncrypted() throws {
        let model = try HealthStoreContainer.mainManagedObjectModel()
        let schema = HealthStoreContainer.mainSchema
        #expect(Set(model.entities.compactMap(\.name)) == Set(schema.entities.map(\.name)))
        for entity in schema.entities {
            let description = try #require(model.entitiesByName[entity.name])
            #expect(Set(description.attributesByName.keys) == Set(entity.attributes.map(\.name)), "\(entity.name)")
            #expect(Set(description.relationshipsByName.keys) == Set(entity.relationships.map(\.name)), "\(entity.name)")
            let unencrypted = description.attributesByName.filter { !$0.value.allowsCloudEncryption }.keys
            #expect(unencrypted.sorted() == [], "\(entity.name)")
        }
    }
}

import CloudKitSchema
import CoreData
import Foundation
import HealthStore

/// Something in the model whose CloudKit fields the generator can't work out.
package struct UnsupportedModelError: Error, CustomStringConvertible {
    package var description: String
}

/// Renders the committed CloudKit schema file from the newest schema's models.
package enum CloudKitSchemaRendering {
    package static let command = "swift run --package-path Packages/HealthStore CloudKitSchemaGenerator"

    /// The committed file, found from this source file's place in the package.
    package static let fileURL = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "CloudKitSchema.ckdb")

    private static let header = [
        "Generated from the newest HealthStore schema. Never edit it by hand.",
        "After a model change, run this on a Mac from the repository root:",
        "  \(command)",
        "CI imports this file into the CloudKit Development environment.",
    ]

    /// The text the committed file must have.
    package static func render() throws -> String {
        let model = try cloudKitModel(from: HealthStoreContainer.mainManagedObjectModel())
        return CloudKitSchemaFile(model: model).rendered(header: header)
    }

    /// Describes `model` as plain values, or throws `UnsupportedModelError`
    /// for anything whose CloudKit fields aren't known.
    package static func cloudKitModel(from model: NSManagedObjectModel) throws -> CloudKitModel {
        CloudKitModel(entities: try model.entities.map(entity))
    }

    private static func entity(_ description: NSEntityDescription) throws -> CloudKitModel.Entity {
        let name = description.name ?? "(unnamed entity)"
        if let parent = description.superentity {
            throw UnsupportedModelError(description: "\(name) inherits from \(parent.name ?? "another entity")")
        }
        let attributes = try description.attributesByName.values
            .filter { !$0.isTransient }
            .map { attribute in
                CloudKitModel.Attribute(
                    name: attribute.name,
                    type: try valueType(of: attribute, in: name),
                    isEncrypted: attribute.allowsCloudEncryption)
            }
        let relationships = description.relationshipsByName.values.filter { !$0.isTransient }
        for relationship in relationships where relationship.isToMany {
            // The other side's to-one field holds the relationship. Without
            // one, Core Data uses record types of its own.
            guard let inverse = relationship.inverseRelationship, !inverse.isToMany else {
                throw UnsupportedModelError(
                    description: "\(name).\(relationship.name) is a to-many relationship without a to-one inverse")
            }
        }
        let toOne = relationships.filter { !$0.isToMany }
        return CloudKitModel.Entity(name: name, attributes: attributes, toOneRelationships: toOne.map(\.name))
    }

    private static func valueType(
        of attribute: NSAttributeDescription, in entity: String
    ) throws -> CloudKitModel.Attribute.ValueType {
        switch attribute.attributeType {
        case .stringAttributeType: .string
        case .binaryDataAttributeType: .data
        case .integer16AttributeType, .integer32AttributeType, .integer64AttributeType: .integer
        case .doubleAttributeType: .double
        case .booleanAttributeType: .boolean
        case .dateAttributeType: .date
        case .UUIDAttributeType: .uuid
        default:
            throw UnsupportedModelError(
                description: "\(entity).\(attribute.name) has an unsupported attribute type (\(attribute.attributeType.rawValue))")
        }
    }
}

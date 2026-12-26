import CloudKitSchemaRendering
import CoreData
import Testing

struct CloudKitSchemaFileTests {
    /// The file is what Production is checked against, so a model change must
    /// carry its schema change.
    @Test func theCommittedFileMatchesTheModels() throws {
        let committed = try? String(contentsOf: CloudKitSchemaRendering.fileURL, encoding: .utf8)
        // Not compared inside #expect, which would print both files.
        let isCurrent = try committed == CloudKitSchemaRendering.render()
        #expect(
            isCurrent,
            """
            Packages/HealthStore/CloudKitSchema.ckdb is out of date. On a Mac, run \
            `\(CloudKitSchemaRendering.command)` and commit the file. From Linux, use the \
            command at the top of Sources/CloudKitSchemaGenerator/main.swift.
            """)
    }

    @Test func anUnknownAttributeTypeIsNamed() {
        let entity = entity("Food", [attribute("price", .decimalAttributeType)])
        expectUnsupported([entity], naming: "Food.price")
    }

    @Test func anInheritedEntityIsNamed() {
        let parent = entity("Food", [])
        let child = entity("Recipe", [])
        parent.subentities = [child]
        expectUnsupported([parent, child], naming: "Recipe")
    }

    @Test func aManyToManyRelationshipIsNamed() {
        let food = entity("Food", [])
        let tag = entity("Tag", [])
        let tags = relationship("tags", to: tag, isToMany: true)
        let foods = relationship("foods", to: food, isToMany: true)
        tags.inverseRelationship = foods
        foods.inverseRelationship = tags
        food.properties = [tags]
        tag.properties = [foods]
        expectUnsupported([food, tag], naming: "Food.tags")
    }

    @Test func aToManyRelationshipWithoutAnInverseIsNamed() {
        let food = entity("Food", [])
        let tag = entity("Tag", [])
        food.properties = [relationship("tags", to: tag, isToMany: true)]
        expectUnsupported([food, tag], naming: "Food.tags")
    }

    /// Core Data stores only the to-one side, and never a transient attribute.
    @Test func onlyStoredAttributesAndToOneRelationshipsAreFields() throws {
        let food = entity("Food", [])
        let entry = entity("FoodEntry", [])
        let entries = relationship("entries", to: entry, isToMany: true)
        let link = relationship("food", to: food, isToMany: false)
        entries.inverseRelationship = link
        link.inverseRelationship = entries
        let draft = attribute("draft", .stringAttributeType)
        draft.isTransient = true
        food.properties = [attribute("name", .stringAttributeType), draft, entries]
        entry.properties = [link]

        let model = try CloudKitSchemaRendering.cloudKitModel(from: model([food, entry]))
        let entities = Dictionary(uniqueKeysWithValues: model.entities.map { ($0.name, $0) })
        #expect(entities["Food"]?.attributes.map(\.name) == ["name"])
        #expect(entities["Food"]?.toOneRelationships == [])
        #expect(entities["FoodEntry"]?.toOneRelationships == ["food"])
    }

    // MARK: - Helpers

    private func expectUnsupported(
        _ entities: [NSEntityDescription], naming name: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let error = #expect(throws: UnsupportedModelError.self, sourceLocation: sourceLocation) {
            try CloudKitSchemaRendering.cloudKitModel(from: model(entities))
        }
        #expect(error?.description.contains(name) == true, sourceLocation: sourceLocation)
    }

    private func model(_ entities: [NSEntityDescription]) -> NSManagedObjectModel {
        let model = NSManagedObjectModel()
        model.entities = entities
        return model
    }

    private func entity(_ name: String, _ properties: [NSPropertyDescription]) -> NSEntityDescription {
        let entity = NSEntityDescription()
        entity.name = name
        entity.properties = properties
        return entity
    }

    private func attribute(_ name: String, _ type: NSAttributeType) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = type
        return attribute
    }

    private func relationship(
        _ name: String, to destination: NSEntityDescription, isToMany: Bool
    ) -> NSRelationshipDescription {
        let relationship = NSRelationshipDescription()
        relationship.name = name
        relationship.destinationEntity = destination
        relationship.minCount = 0
        relationship.maxCount = isToMany ? 0 : 1
        return relationship
    }
}

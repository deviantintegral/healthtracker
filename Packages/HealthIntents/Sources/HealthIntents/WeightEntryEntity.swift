import AppIntents
import Foundation
import HealthCore
import HealthStore
import SwiftData

/// A weight, as Siri and Shortcuts see it. Not indexed: Siri answers weight
/// questions with a query at the time of asking. Weights imported from
/// Apple Health are listed but read-only.
public struct WeightEntryEntity: AppEntity {
    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Weight", numericFormat: "\(placeholder: .int) weights")
    public static let defaultQuery = WeightEntryEntityQuery()

    public let id: String

    @Property(title: "Date")
    public var date: Date

    @Property(title: "Weight")
    public var weight: String

    @Property(title: "From Apple Health")
    public var isFromHealth: Bool

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(weight)",
            subtitle: "\(date.formatted(date: .abbreviated, time: .shortened))"
        )
    }

    @MainActor
    public init(_ entry: WeightEntry, units: SiriAnswers.Units) {
        id = EntityID.string(for: entry.persistentModelID)
        date = entry.timestamp
        weight = SiriAnswers.weight(entry.kilograms, units: units)
        isFromHealth = entry.origin == .health
    }
}

public struct WeightEntryEntityQuery: EntityQuery {
    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    @MainActor
    public func entities(for identifiers: [WeightEntryEntity.ID]) async throws -> [WeightEntryEntity] {
        let context = environment.container.mainContext
        let units = environment.units()
        return identifiers.compactMap { id in
            EntityID.identifier(from: id).flatMap { WeightEntry.withID($0, in: context) }.map { WeightEntryEntity($0, units: units) }
        }
    }

    /// The latest weights, newest first.
    @MainActor
    public func suggestedEntities() async throws -> [WeightEntryEntity] {
        var descriptor = WeightEntry.newestFirst
        descriptor.fetchLimit = 10
        let units = environment.units()
        return try environment.container.mainContext.fetch(descriptor).map { WeightEntryEntity($0, units: units) }
    }
}

import AppIntents
import CoreSpotlight
import Foundation
import HealthCore
import HealthStore
import SwiftData

/// A food in the user's library, as Siri, Shortcuts and Spotlight see it.
/// Indexed on device, so Siri can find "the granola" semantically.
public struct FoodEntity: IndexedEntity {
    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Food", numericFormat: "\(placeholder: .int) foods")
    public static let defaultQuery = FoodEntityQuery()

    public let id: String

    @Property(title: "Name")
    public var name: String

    @Property(title: "Brand")
    public var brand: String?

    @Property(title: "Servings")
    public var servings: [String]

    @Property(title: "Favourite")
    public var isFavorite: Bool

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: brand.map { LocalizedStringResource(stringLiteral: $0) })
    }

    public var attributeSet: CSSearchableItemAttributeSet {
        let attributes = defaultAttributeSet
        attributes.displayName = name
        attributes.contentDescription = ([brand].compactMap(\.self) + servings).joined(separator: " · ")
        attributes.keywords = [name] + [brand].compactMap(\.self)
        return attributes
    }

    @MainActor
    public init(_ food: Food) {
        id = EntityID.string(for: food.persistentModelID)
        name = food.name
        brand = food.brand
        servings = ServingScaler.allServings(basis: food.labelBasis, servings: food.servingSizes).map(\.name)
        isFavorite = food.isFavorite
    }
}

public struct FoodEntityQuery: EntityStringQuery {
    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    @MainActor
    public func entities(for identifiers: [FoodEntity.ID]) async throws -> [FoodEntity] {
        let context = environment.container.mainContext
        return identifiers.compactMap { id in
            EntityID.identifier(from: id).flatMap { Food.withID($0, in: context) }.map(FoodEntity.init)
        }
    }

    /// Ranked by the same rules as spoken logging: exact names first.
    @MainActor
    public func entities(matching string: String) async throws -> [FoodEntity] {
        try Self.foods(matching: string, in: environment.container.mainContext).map(FoodEntity.init)
    }

    /// Favourites, then recently logged foods.
    @MainActor
    public func suggestedEntities() async throws -> [FoodEntity] {
        try Self.suggestedFoods(in: environment.container.mainContext).map(FoodEntity.init)
    }

    @MainActor
    static func foods(matching string: String, in context: ModelContext) throws -> [Food] {
        let ranked = SpokenFoodMatcher.ranked(string, candidates: try Food.spokenCandidates(in: context))
        return ranked.compactMap { Food.withID($0.id, in: context) }
    }

    @MainActor
    static func suggestedFoods(in context: ModelContext) throws -> [Food] {
        var seen = Set<PersistentIdentifier>()
        let favorites = try context.fetch(Food.favorites)
        let recents = try Food.recents(in: context).map(\.food)
        return (favorites + recents).filter { seen.insert($0.persistentModelID).inserted }
    }
}

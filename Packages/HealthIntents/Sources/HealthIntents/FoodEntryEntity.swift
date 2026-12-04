import AppIntents
import CoreSpotlight
import Foundation
import HealthCore
import HealthStore
import SwiftData

/// A logged food, as Siri, Shortcuts and Spotlight see it. Indexed on
/// device, so Siri can find "the granola I had Tuesday". Log rows carry its
/// identifier, so "delete that" acts on the row on screen.
public struct FoodEntryEntity: IndexedEntity {
    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Logged Food", numericFormat: "\(placeholder: .int) logged foods")
    public static let defaultQuery = FoodEntryEntityQuery()

    public let id: String

    @Property(title: "Food")
    public var name: String

    @Property(title: "Amount")
    public var amount: String

    @Property(title: "Meal")
    public var meal: MealTypeAppEnum

    @Property(title: "Time")
    public var time: Date

    @Property(title: "Energy")
    public var energy: String?

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: "\(amount) · \(time.formatted(date: .abbreviated, time: .shortened))"
        )
    }

    public var attributeSet: CSSearchableItemAttributeSet {
        let attributes = defaultAttributeSet
        attributes.displayName = name
        attributes.contentDescription = [amount, energy].compactMap(\.self).joined(separator: " · ")
        attributes.contentCreationDate = time
        attributes.keywords = [name, meal.rawValue]
        return attributes
    }

    @MainActor
    public init(_ entry: FoodEntry, units: SiriAnswers.Units) {
        id = EntityID.string(for: entry.persistentModelID)
        name = entry.name
        amount = SiriAnswers.amount(entry.amount, units: units)
        meal = MealTypeAppEnum(entry.meal?.mealType ?? .snack)
        time = entry.meal?.timestamp ?? entry.createdAt
        energy = entry.nutrients[.energy].map { SiriAnswers.energy($0, units: units) }
    }
}

public struct FoodEntryEntityQuery: EntityStringQuery {
    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    @MainActor
    public func entities(for identifiers: [FoodEntryEntity.ID]) async throws -> [FoodEntryEntity] {
        let context = environment.container.mainContext
        let units = environment.units()
        return identifiers.compactMap { id in
            EntityID.identifier(from: id).flatMap { FoodEntry.withID($0, in: context) }.map { FoodEntryEntity($0, units: units) }
        }
    }

    /// Recent entries whose name contains the text, newest first.
    @MainActor
    public func entities(matching string: String) async throws -> [FoodEntryEntity] {
        let units = environment.units()
        return try environment.container.mainContext.fetch(FoodEntry.recentHistory)
            .filter { $0.meal != nil && $0.name.localizedStandardContains(string) }
            .map { FoodEntryEntity($0, units: units) }
    }

    /// Today's entries, newest first, so "the last thing I logged" is the
    /// first.
    @MainActor
    public func suggestedEntities() async throws -> [FoodEntryEntity] {
        let units = environment.units()
        return try Self.todaysEntries(in: environment.container.mainContext).map { FoodEntryEntity($0, units: units) }
    }

    @MainActor
    static func todaysEntries(in context: ModelContext, now: Date = .now, timeZone: TimeZone = .current) throws -> [FoodEntry] {
        try Meal.on(LoggedDay(date: now, timeZone: timeZone), in: context)
            .flatMap { $0.entries ?? [] }
            .sorted { $0.createdAt > $1.createdAt }
    }
}

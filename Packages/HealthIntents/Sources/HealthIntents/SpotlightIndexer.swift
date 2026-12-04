import AppIntents
import CoreSpotlight
import Foundation
import HealthCore
import HealthStore
import os
import SwiftData

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "Spotlight")

/// Where the indexer puts entities: Core Spotlight in the app, a recorder in
/// tests.
public protocol EntityIndex: Sendable {
    func index(foods: [FoodEntity], entries: [FoodEntryEntity]) async throws
    func remove(foodIDs: [String], entryIDs: [String]) async throws
    func removeAll() async throws
}

/// The on-device Spotlight index. Nothing leaves the device.
public struct SpotlightEntityIndex: EntityIndex {
    public init() {}

    public func index(foods: [FoodEntity], entries: [FoodEntryEntity]) async throws {
        let index = CSSearchableIndex.default()
        if !foods.isEmpty { try await index.indexAppEntities(foods) }
        if !entries.isEmpty { try await index.indexAppEntities(entries) }
    }

    public func remove(foodIDs: [String], entryIDs: [String]) async throws {
        let index = CSSearchableIndex.default()
        if !foodIDs.isEmpty { try await index.deleteAppEntities(identifiedBy: foodIDs, ofType: FoodEntity.self) }
        if !entryIDs.isEmpty { try await index.deleteAppEntities(identifiedBy: entryIDs, ofType: FoodEntryEntity.self) }
    }

    public func removeAll() async throws {
        try await CSSearchableIndex.default().deleteAllSearchableItems()
    }
}

/// Keeps Foods and logged foods in the Spotlight semantic index. It
/// watches every save through the app's `ModelContext`s, so every write
/// path in the app (forms, Siri, Log Again, Merge Foods, backup restore)
/// updates the index, and reindexes everything when `indexVersion`
/// changes. Weights, goals and totals aren't indexed.
///
/// Changes iCloud brings in from other devices may not post `didSave`, so
/// they can be missing until they're next edited here or the index is
/// rebuilt. A stale result does no harm: an entity whose record is gone
/// resolves to nothing.
@MainActor
public final class SpotlightIndexer {
    /// Bump to rebuild every device's index at the next launch, for example
    /// after changing what an entity indexes.
    public static let indexVersion = 1
    static let versionKey = "spotlightIndexVersion"

    private let container: ModelContainer
    private let units: @Sendable () -> SiriAnswers.Units
    private let index: any EntityIndex
    private let defaults: UserDefaults
    private var observer: (any NSObjectProtocol)?
    /// The latest index update, so tests can wait for it.
    private(set) var pending: Task<Void, Never>?

    public init(
        container: ModelContainer,
        units: @escaping @Sendable () -> SiriAnswers.Units,
        index: any EntityIndex = SpotlightEntityIndex(),
        defaults: UserDefaults = .standard
    ) {
        self.container = container
        self.units = units
        self.index = index
        self.defaults = defaults
    }

    /// Starts watching saves, and reindexes if the index version changed.
    public func start() {
        guard observer == nil else { return }
        let container = container
        observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: nil) { [weak self] notification in
            // Only this container's contexts.
            guard let context = notification.object as? ModelContext, context.container === container else { return }
            let changes = SpotlightChanges(notification.userInfo)
            guard !changes.isEmpty else { return }
            Task { @MainActor in
                self?.apply(changes)
            }
        }
        if defaults.integer(forKey: Self.versionKey) != Self.indexVersion {
            reindexAll()
        }
    }

    /// Rebuilds the index from every Food and logged food.
    public func reindexAll() {
        let context = ModelContext(container)
        let units = units()
        let foods: [FoodEntity]
        let entries: [FoodEntryEntity]
        do {
            foods = try context.fetch(FetchDescriptor<Food>()).map(FoodEntity.init)
            entries = try context.fetch(FetchDescriptor<FoodEntry>()).filter { $0.meal != nil }.map { FoodEntryEntity($0, units: units) }
        } catch {
            logger.error("Couldn't read the store to reindex: \(error, privacy: .public)")
            return
        }
        let index = index
        let defaults = defaults
        let previous = pending
        pending = Task {
            await previous?.value
            do {
                try await index.removeAll()
                try await index.index(foods: foods, entries: entries)
                defaults.set(Self.indexVersion, forKey: Self.versionKey)
            } catch {
                logger.error("Couldn't reindex: \(error, privacy: .public)")
            }
        }
    }

    /// Indexes what a save inserted or updated and removes what it deleted.
    func apply(_ changes: SpotlightChanges) {
        let context = ModelContext(container)
        let units = units()
        var foods: [FoodEntity] = []
        var entries: [FoodEntryEntity] = []
        for id in changes.foods {
            if let food = Food.withID(id, in: context) { foods.append(FoodEntity(food)) }
        }
        var entryIDs = changes.entries
        // A meal's type or time shows on its entries.
        for id in changes.meals {
            if let meal = Meal.withID(id, in: context) {
                entryIDs.formUnion((meal.entries ?? []).map(\.persistentModelID))
            }
        }
        for id in entryIDs {
            if let entry = FoodEntry.withID(id, in: context), entry.meal != nil {
                entries.append(FoodEntryEntity(entry, units: units))
            }
        }
        let removedFoods = changes.deletedFoods.map(EntityID.string(for:))
        let removedEntries = changes.deletedEntries.map(EntityID.string(for:))
        let index = index
        let previous = pending
        pending = Task {
            await previous?.value
            do {
                try await index.remove(foodIDs: removedFoods, entryIDs: removedEntries)
                try await index.index(foods: foods, entries: entries)
            } catch {
                logger.error("Couldn't update the index: \(error, privacy: .public)")
            }
        }
    }
}

/// The Foods, food entries and meals a save touched.
struct SpotlightChanges: Sendable {
    var foods: Set<PersistentIdentifier> = []
    var entries: Set<PersistentIdentifier> = []
    var meals: Set<PersistentIdentifier> = []
    var deletedFoods: Set<PersistentIdentifier> = []
    var deletedEntries: Set<PersistentIdentifier> = []

    var isEmpty: Bool {
        foods.isEmpty && entries.isEmpty && meals.isEmpty && deletedFoods.isEmpty && deletedEntries.isEmpty
    }

    private static let foodName = Schema.entityName(for: Food.self)
    private static let entryName = Schema.entityName(for: FoodEntry.self)
    private static let mealName = Schema.entityName(for: Meal.self)

    init(_ userInfo: [AnyHashable: Any]?) {
        func identifiers(_ key: ModelContext.NotificationKey) -> [PersistentIdentifier] {
            userInfo?[key.rawValue] as? [PersistentIdentifier] ?? []
        }
        for id in identifiers(.insertedIdentifiers) + identifiers(.updatedIdentifiers) {
            switch id.entityName {
            case Self.foodName: foods.insert(id)
            case Self.entryName: entries.insert(id)
            case Self.mealName: meals.insert(id)
            default: break
            }
        }
        for id in identifiers(.deletedIdentifiers) {
            switch id.entityName {
            case Self.foodName: deletedFoods.insert(id)
            case Self.entryName: deletedEntries.insert(id)
            default: break
            }
        }
        foods.subtract(deletedFoods)
        entries.subtract(deletedEntries)
    }
}

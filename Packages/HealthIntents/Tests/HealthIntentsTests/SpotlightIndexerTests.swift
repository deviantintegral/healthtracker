import Foundation
import HealthCore
import HealthStore
import SwiftData
import Testing
@testable import HealthIntents

/// Records what the indexer asks the index to do.
private final class RecordingIndex: EntityIndex, @unchecked Sendable {
    private let lock = NSLock()
    private var _indexedFoods: [String] = []
    private var _indexedEntries: [String] = []
    private var _removedFoods: [String] = []
    private var _removedEntries: [String] = []
    private var _removedAll = 0

    var indexedFoods: [String] { lock.withLock { _indexedFoods } }
    var indexedEntries: [String] { lock.withLock { _indexedEntries } }
    var removedFoods: [String] { lock.withLock { _removedFoods } }
    var removedEntries: [String] { lock.withLock { _removedEntries } }
    var removedAll: Int { lock.withLock { _removedAll } }

    func index(foods: [FoodEntity], entries: [FoodEntryEntity]) async throws {
        lock.withLock {
            _indexedFoods += foods.map(\.id)
            _indexedEntries += entries.map(\.id)
        }
    }

    func remove(foodIDs: [String], entryIDs: [String]) async throws {
        lock.withLock {
            _removedFoods += foodIDs
            _removedEntries += entryIDs
        }
    }

    func removeAll() async throws {
        lock.withLock { _removedAll += 1 }
    }
}

@MainActor
struct SpotlightIndexerTests {
    private let container: ModelContainer
    private let index = RecordingIndex()
    private let defaults: UserDefaults
    private let indexer: SpotlightIndexer

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
        let suite = "SpotlightIndexerTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        indexer = SpotlightIndexer(
            container: container,
            units: { SiriAnswers.Units(energy: .kilocalories, weight: .kilograms, locale: Locale(identifier: "en_CA")) },
            index: index,
            defaults: defaults
        )
    }

    /// Lets the save observer's task run, then waits for the index update.
    private func settle() async {
        for _ in 0..<20 { await Task.yield() }
        await indexer.pending?.value
    }

    @Test func entityIdentifiersRoundTripThroughTheStore() throws {
        let context = container.mainContext
        let food = Food(name: "Banana", nutrients: NutrientValues([.energy: 105]))
        context.insert(food)
        try context.save()
        let id = EntityID.string(for: food.persistentModelID)
        let decoded = try #require(EntityID.identifier(from: id))
        #expect(Food.withID(decoded, in: ModelContext(container))?.name == "Banana")
        // The string is the same however the identifier was obtained.
        #expect(EntityID.string(for: decoded) == id)
        #expect(EntityID.identifier(from: "not an identifier") == nil)
    }

    @Test func savesIndexAndRemoveFoodsAndEntries() async throws {
        indexer.start()
        await settle()
        // The first start rebuilds the index and records its version.
        #expect(index.removedAll == 1)
        #expect(defaults.integer(forKey: SpotlightIndexer.versionKey) == SpotlightIndexer.indexVersion)

        let context = container.mainContext
        let food = Food(name: "Banana", labelBasis: .serving(ServingSize(name: "1 medium")), nutrients: NutrientValues([.energy: 105]))
        context.insert(food)
        let meal = Meal(timestamp: .now, mealType: .snack)
        context.insert(meal)
        let entry = try FoodEntry.make(food: food, amount: .servings(1, servingName: "1 medium"))
        context.insert(entry)
        entry.meal = meal
        try context.save()
        await settle()
        let foodID = EntityID.string(for: food.persistentModelID)
        let entryID = EntityID.string(for: entry.persistentModelID)
        #expect(index.indexedFoods.contains(foodID))
        #expect(index.indexedEntries.contains(entryID))

        // An update re-indexes; a deletion removes.
        try entry.setAmount(.servings(2, servingName: "1 medium"))
        try context.save()
        await settle()
        #expect(index.indexedEntries.filter { $0 == entryID }.count == 2)

        HealthRecords.delete(entry, in: context)
        context.delete(food)
        try context.save()
        await settle()
        #expect(index.removedEntries == [entryID])
        #expect(index.removedFoods == [foodID])
    }

    @Test func anUnchangedVersionDoesNotReindex() async {
        defaults.set(SpotlightIndexer.indexVersion, forKey: SpotlightIndexer.versionKey)
        indexer.start()
        await settle()
        #expect(index.removedAll == 0)
    }
}

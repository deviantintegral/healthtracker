import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Copying bundled reference foods into the user's foods through
/// `ReferenceFoodStore`.
@MainActor
struct ReferenceFoodStoreTests {
    private let context: ModelContext

    private let apple = ReferenceFood(
        id: "cnf:1696", dataset: .cnf, name: "Apple, raw, with skin", group: "Fruits and fruit juices",
        nutrients: NutrientValues([.energy: 52, .totalCarbohydrate: 13.8, .dietaryFiber: 2.4]),
        portions: [ServingSize(name: "1 medium", grams: 182), ServingSize(name: "1 cup, sliced", grams: 109)]
    )

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    /// Runs `body` through `ModelContext.edit`, as the app does, in one undo
    /// group. Tests have no run loop to close event groups, so the group is
    /// opened and closed by hand.
    private func undoably(_ body: () throws -> Void) throws -> UndoManager {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        try context.edit(undoManager: undoManager, body)
        return undoManager
    }

    /// The stored foods, read through a new context.
    private func storedFoods() throws -> [Food] {
        try ModelContext(context.container).fetch(Food.byName)
    }

    private func stored<M: PersistentModel>(_ type: M.Type) throws -> Int {
        try ModelContext(context.container).fetchCount(FetchDescriptor<M>())
    }

    @Test func theFirstUseCopiesThePublishedFood() throws {
        let copy = ReferenceFoodStore.food(for: apple, in: context)
        try context.save()

        let food = try #require(try storedFoods().first)
        #expect(try storedFoods().count == 1)
        #expect(food.persistentModelID == copy.persistentModelID)
        #expect(food.referenceID == "cnf:1696")
        #expect(food.name == "Apple, raw, with skin")
        #expect(food.brand == nil)
        #expect(food.notes == nil)
        #expect(food.labelBasis == .per100Grams)
        #expect(food.servingSizes == apple.portions)
        #expect(food.nutrients == apple.nutrients)
        #expect(!food.isRecipe)
        #expect(!food.isFavorite)
    }

    /// A search that finds the reference food also finds its copy, which
    /// takes its place in the list.
    @Test func aCopyMatchesTheSearchesItsReferenceFoodMatches() {
        let copy = ReferenceFoodStore.food(for: apple, in: context)
        for text in ["apple", "apple raw with skin", "Skin APPLE", "raw, with"] {
            #expect(copy.matches(text), "\(text)")
        }
        #expect(!copy.matches("apple pie"))
        #expect(!copy.matches("pple raw"))
    }

    @Test func laterUsesReuseTheCopyEvenAfterItIsEdited() throws {
        let first = ReferenceFoodStore.food(for: apple, in: context)
        // Found before saving too, so two uses in one edit make one copy.
        #expect(ReferenceFoodStore.food(for: apple, in: context) === first)
        try context.save()

        // The copy is the user's: an edited copy is still reused.
        first.name = "Apple"
        try context.save()
        let again = ReferenceFoodStore.food(for: apple, in: context)
        try context.save()

        #expect(again === first)
        #expect(try storedFoods().map(\.name) == ["Apple"])
    }

    @Test func theOldestOfSeveralSyncedCopiesWins() throws {
        // Two devices copied the same reference food before syncing.
        let newer = Food(name: "Apple, newer copy")
        newer.referenceID = apple.id
        newer.createdAt = Date(timeIntervalSince1970: 1_796_000_000)
        let older = Food(name: "Apple, older copy")
        older.referenceID = apple.id
        older.createdAt = Date(timeIntervalSince1970: 1_795_000_000)
        let other = Food(name: "Pear")
        other.referenceID = "cnf:1700"
        other.createdAt = Date(timeIntervalSince1970: 1_790_000_000)
        for food in [newer, older, other] { context.insert(food) }
        try context.save()

        #expect(ReferenceFoodStore.food(for: apple, in: context) === older)
        #expect(ReferenceFoodStore.food(for: apple, in: context) === older)
        try context.save()
        #expect(try storedFoods().count == 3)
    }

    @Test func aDeletedCopyIsReplacedByAFreshOne() throws {
        let copy = ReferenceFoodStore.food(for: apple, in: context)
        let meal = Meal(mealType: .snack)
        context.insert(meal)
        let entry = try FoodEntry.make(food: copy, amount: .grams(182))
        context.insert(entry)
        entry.meal = meal
        try context.save()

        context.delete(copy)
        try context.save()
        // The logged entry keeps its snapshot.
        #expect(try stored(FoodEntry.self) == 1)

        let fresh = ReferenceFoodStore.food(for: apple, in: context)
        try context.save()
        #expect(fresh !== copy)
        #expect(try storedFoods().map(\.referenceID) == ["cnf:1696"])
    }

    @Test func copyingAndLoggingUndoInOneStep() throws {
        let meal = Meal(mealType: .snack)
        context.insert(meal)
        try context.save()

        let undoManager = try undoably {
            let copy = ReferenceFoodStore.food(for: apple, in: context)
            let entry = try FoodEntry.make(food: copy, amount: .servings(1, servingName: "1 medium"))
            context.insert(entry)
            entry.meal = meal
        }
        #expect(try stored(Food.self) == 1)
        #expect(try stored(FoodEntry.self) == 1)

        undoManager.undo()
        #expect(try stored(Food.self) == 0)
        #expect(try stored(FoodEntry.self) == 0)
        #expect(try stored(Meal.self) == 1)

        undoManager.redo()
        #expect(try storedFoods().map(\.referenceID) == ["cnf:1696"])
        #expect(try stored(FoodEntry.self) == 1)
    }
}

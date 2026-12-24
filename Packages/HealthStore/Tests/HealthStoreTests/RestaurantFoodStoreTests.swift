import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Copying a restaurant menu's items into the user's foods through
/// `RestaurantFoodStore`.
@MainActor
struct RestaurantFoodStoreTests {
    private let context: ModelContext
    private let menu: RestaurantMenu

    private let steak = RestaurantMenuItem(
        name: "Sirloin", section: "Mains", servingText: "219 g", servingGrams: 219, nutrients: [.energy: 390, .protein: 45])
    /// The same item in a newer menu, with less energy and protein.
    private let newSteak = RestaurantMenuItem(
        name: "Sirloin", section: "Mains", servingText: "219 g", servingGrams: 219, nutrients: [.energy: 360, .protein: 40])
    private let fries = RestaurantMenuItem(name: "Fries", section: "Sides", nutrients: [.energy: 450])

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
        menu = try RestaurantMenuStore.save(
            name: "Juniper Lane Grill", items: [steak, fries], source: .file(name: "menu.pdf"), in: context)
        try context.save()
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

    /// The stored records, read through a new context.
    private func stored<M: PersistentModel>(_ type: M.Type) throws -> [M] {
        try ModelContext(context.container).fetch(FetchDescriptor<M>())
    }

    private func replaceMenu(with items: [RestaurantMenuItem]) throws {
        RestaurantMenuStore.replace(items, in: menu, source: .file(name: "new.pdf"))
        try context.save()
    }

    private func status(_ item: RestaurantMenuItem) -> RestaurantFoodStore.Status {
        RestaurantFoodStore.status(of: item, in: menu, context: context)
    }

    private func isNew(_ item: RestaurantMenuItem) -> Bool {
        if case .new = status(item) { true } else { false }
    }

    private func copied(_ item: RestaurantMenuItem) -> Food? {
        if case .copied(let food) = status(item) { food } else { nil }
    }

    private func changed(_ item: RestaurantMenuItem) -> Food? {
        if case .changed(let food) = status(item) { food } else { nil }
    }

    @Test func theFirstUseCopiesTheItemAndLaterUsesReuseIt() throws {
        #expect(isNew(steak))
        let copy = RestaurantFoodStore.food(for: steak, in: menu, context: context)
        // Found before saving too, so two uses in one edit make one copy.
        #expect(RestaurantFoodStore.food(for: steak, in: menu, context: context) === copy)
        try context.save()

        let food = try #require(try stored(Food.self).first)
        #expect(try stored(Food.self).count == 1)
        #expect(food.name == "Sirloin")
        #expect(food.brand == "Juniper Lane Grill")
        #expect(food.labelBasis == .serving(ServingSize(name: "219 g", grams: 219, kind: .serving)))
        #expect(food.servingSizes.isEmpty)
        #expect(food.nutrients == NutrientValues(steak.nutrients))
        #expect(food.menuItemID == steak.itemID(menuIdentifier: menu.identifier))

        // A rename, of the food or the restaurant, doesn't lose the copy.
        copy.name = "Steak"
        try RestaurantMenuStore.rename(menu, to: "Juniper")
        try context.save()
        #expect(copied(steak) === copy)
        #expect(RestaurantFoodStore.food(for: steak, in: menu, named: "Other", context: context) === copy)
        #expect(copy.name == "Steak")

        // The same item of another restaurant is another food.
        let other = try RestaurantMenuStore.save(name: "Bistro", items: [steak], source: .file(name: "b.pdf"), in: context)
        guard case .new = RestaurantFoodStore.status(of: steak, in: other, context: context) else {
            Issue.record("Another menu’s item found this menu’s copy")
            return
        }
    }

    @Test func anEditedNameIsTrimmedAndABlankOneFallsBackToTheItems() {
        let named = RestaurantFoodStore.food(for: steak, in: menu, named: " My steak \n", context: context)
        #expect(named.name == "My steak")
        let blank = RestaurantFoodStore.food(for: fries, in: menu, named: "  ", context: context)
        #expect(blank.name == "Fries")
        // No weight is printed, so none is made up.
        #expect(blank.labelBasis == .serving(ServingSize(name: RestaurantMenuItem.defaultServingName, kind: .serving)))
        #expect(copied(fries) === blank)
    }

    @Test func updatingAChangedCopyRecalculatesItsRecipes() throws {
        let copy = RestaurantFoodStore.food(for: steak, in: menu, context: context)
        // The user's own changes: a serving name, which the recipe's amount
        // uses, and another size.
        copy.labelBasis = .serving(ServingSize(name: "1 steak", grams: 219, kind: .serving))
        let half = ServingSize(name: "half", grams: 110)
        copy.servingSizes = [half]
        #expect(copied(steak) === copy)
        let recipe = try RecipeStore.save(
            nil, name: "Steak salad", servings: 2, cookedWeightGrams: nil, photo: nil, rating: nil,
            ingredients: [RecipeIngredientDraft(food: copy, amount: .servings(1, servingName: "1 steak"))], in: context)
        try context.save()
        #expect(recipe.nutrients[.energy] == 195)

        try replaceMenu(with: [newSteak, fries])
        #expect(changed(newSteak) === copy)
        // Replacing the menu alone changes no food.
        #expect(copy.nutrients[.energy] == 390)

        let undoManager = try undoably { RestaurantFoodStore.update(copy, from: newSteak) }
        #expect(copied(newSteak) === copy)
        #expect(copy.nutrients == NutrientValues(newSteak.nutrients))
        #expect(copy.name == "Sirloin")
        #expect(copy.labelBasis == .serving(ServingSize(name: "1 steak", grams: 219, kind: .serving)))
        #expect(copy.servingSizes == [half])
        #expect(recipe.nutrients[.energy] == 180)
        #expect(RecipeStore.staleIngredients(of: recipe).isEmpty)

        undoManager.undo()
        #expect(changed(newSteak) === copy)
        #expect(recipe.nutrients[.energy] == 195)
    }

    @Test func addingAChangedItemAsNewKeepsTheOldFood() throws {
        let old = RestaurantFoodStore.food(for: steak, in: menu, context: context)
        old.modifiedAt = .distantPast
        try replaceMenu(with: [newSteak])

        let new = RestaurantFoodStore.addAsNew(newSteak, in: menu, context: context)
        try context.save()
        #expect(new !== old)
        #expect(new.menuItemID == old.menuItemID)
        #expect(copied(newSteak) === new)
        #expect(RestaurantFoodStore.food(for: newSteak, in: menu, context: context) === new)
        #expect(old.nutrients == NutrientValues(steak.nutrients))
        #expect(old.modifiedAt == .distantPast)
        #expect(try stored(Food.self).count == 2)
    }

    @Test func deletingTheMenuLeavesItsFoodUsable() throws {
        let copy = RestaurantFoodStore.food(for: steak, in: menu, context: context)
        try context.save()
        RestaurantMenuStore.delete(menu, in: context)
        try context.save()

        let entry = try FoodEntry.log(copy, amount: .grams(219), into: nil, orNewMealOf: .dinner, at: .now, in: context)
        try context.save()
        #expect(entry.name == "Sirloin")
        #expect(entry.brand == "Juniper Lane Grill")
        #expect(try stored(Food.self).count == 1)
        #expect(try stored(FoodEntry.self).count == 1)
    }

    @Test func theOldestOfSeveralSyncedCopiesWins() throws {
        // Two devices copied the same item before syncing.
        let newer = RestaurantFoodStore.addAsNew(steak, in: menu, context: context)
        newer.createdAt = Date(timeIntervalSince1970: 1_796_000_000)
        let older = RestaurantFoodStore.addAsNew(steak, in: menu, context: context)
        older.createdAt = Date(timeIntervalSince1970: 1_795_000_000)
        try context.save()

        #expect(copied(steak) === older)
        #expect(changed(newSteak) === older)

        // A deleted copy is never returned, even before saving.
        context.delete(older)
        #expect(copied(steak) === newer)
    }

    @Test func copyingAndLoggingUndoInOneStep() throws {
        let undoManager = try undoably {
            let copy = RestaurantFoodStore.food(for: steak, in: menu, context: context)
            try FoodEntry.log(
                copy, amount: .servings(1, servingName: "219 g"), into: nil, orNewMealOf: .dinner, at: .now, in: context)
        }
        #expect(try stored(Food.self).count == 1)
        #expect(try stored(FoodEntry.self).count == 1)

        undoManager.undo()
        #expect(try stored(Food.self).isEmpty)
        #expect(try stored(FoodEntry.self).isEmpty)
        #expect(try stored(Meal.self).isEmpty)
        #expect(isNew(steak))

        undoManager.redo()
        #expect(try stored(FoodEntry.self).count == 1)
        #expect(copied(steak) != nil)
    }
}

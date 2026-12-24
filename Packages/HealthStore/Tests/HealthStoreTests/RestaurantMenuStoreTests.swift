import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Saved restaurant menus: the import writes, name matching, and undo. Undo
/// checks read the store through a second context, as `ModelUndoTests` does.
@MainActor
struct RestaurantMenuStoreTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let undoManager = UndoManager()

    private let steak = RestaurantMenuItem(name: "Sirloin", servingText: "219 g", servingGrams: 219, nutrients: [.energy: 390, .protein: 45])
    private let fries = RestaurantMenuItem(name: "Fries", section: "Sides", nutrients: [.energy: 450])
    private let salad = RestaurantMenuItem(name: "Salad", nutrients: [.energy: 120])

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
        context = ModelContext(container)
        // Tests have no run loop to close event groups, so group by hand.
        undoManager.groupsByEvent = false
    }

    private func edit<Result>(_ body: () throws -> Result) rethrows -> Result {
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        return try context.edit(undoManager: undoManager, body)
    }

    private func stored<M: PersistentModel>(_ type: M.Type) throws -> [M] {
        try ModelContext(container).fetch(FetchDescriptor<M>())
    }

    private func storedMenu() throws -> RestaurantMenu {
        let menus = try stored(RestaurantMenu.self)
        try #require(menus.count == 1)
        return menus[0]
    }

    @Test func importsKeepTheirItemsSourceAndDates() throws {
        let menu = try RestaurantMenuStore.save(
            name: "  Juniper Lane Grill\n", items: [steak, fries], source: .link("https://example.com/menu"), in: context)
        #expect(menu.name == "Juniper Lane Grill")
        #expect(menu.items == [steak, fries])
        #expect(menu.sourceURL == "https://example.com/menu")
        #expect(menu.sourceFileName == nil)
        #expect(menu.importedAt == menu.modifiedAt)

        // Add to Menu updates the item with the same key where it is, and
        // the last import's source replaces the one before it.
        menu.modifiedAt = .distantPast
        menu.importedAt = .distantPast
        var newSteak = steak
        newSteak.nutrients[.energy] = 400
        RestaurantMenuStore.add([salad, newSteak], to: menu, source: .file(name: "menu.pdf"))
        #expect(menu.items == [newSteak, fries, salad])
        #expect(menu.sourceURL == nil)
        #expect(menu.sourceFileName == "menu.pdf")
        #expect(menu.modifiedAt > .distantPast)
        #expect(menu.importedAt == menu.modifiedAt)

        menu.modifiedAt = .distantPast
        menu.importedAt = .distantPast
        RestaurantMenuStore.replace([salad], in: menu, source: .link("https://example.com/new"))
        #expect(menu.items == [salad])
        #expect(menu.sourceURL == "https://example.com/new")
        #expect(menu.sourceFileName == nil)
        #expect(menu.modifiedAt > .distantPast)
        #expect(menu.importedAt == menu.modifiedAt)

        // A rename isn't an import.
        menu.modifiedAt = .distantPast
        menu.importedAt = .distantPast
        try RestaurantMenuStore.rename(menu, to: " Juniper ")
        #expect(menu.name == "Juniper")
        #expect(menu.modifiedAt > .distantPast)
        #expect(menu.importedAt == .distantPast)
    }

    @Test func anEmptyNameIsRefused() throws {
        #expect(throws: RestaurantMenuError.emptyName) {
            try RestaurantMenuStore.save(name: " \n", items: [steak], source: .file(name: "a.csv"), in: context)
        }
        #expect(try RestaurantMenuStore.menus(in: context).isEmpty)

        let menu = try RestaurantMenuStore.save(name: "Juniper", items: [], source: .file(name: "a.csv"), in: context)
        #expect(throws: RestaurantMenuError.emptyName) { try RestaurantMenuStore.rename(menu, to: "  ") }
        #expect(menu.name == "Juniper")
    }

    @Test func menusAreListedByNameAndFoundIgnoringCaseAndAccents() throws {
        func save(_ name: String, createdAt: TimeInterval) throws -> RestaurantMenu {
            let menu = try RestaurantMenuStore.save(name: name, items: [], source: .file(name: "a.csv"), in: context)
            menu.createdAt = Date(timeIntervalSince1970: createdAt)
            return menu
        }
        let newer = try save("Café Olé", createdAt: 200)
        let older = try save("Café Olé", createdAt: 100)
        let bistro = try save("bistro", createdAt: 300)
        try context.save()

        #expect(try RestaurantMenuStore.menus(in: context).map(\.syncID) == [bistro, older, newer].map(\.syncID))
        #expect(try RestaurantMenuStore.menu(named: " CAFE ole ", in: context) === older)
        #expect(try RestaurantMenuStore.menu(named: "Cafe", in: context) == nil)

        RestaurantMenuStore.delete(older, in: context)
        #expect(try RestaurantMenuStore.menu(named: "café olé", in: context) === newer)
    }

    @Test func unreadableItemsReadAsAnEmptyMenu() throws {
        let menu = try RestaurantMenuStore.save(name: "Juniper", items: [steak], source: .file(name: "a.csv"), in: context)
        menu.itemsData = Data("not JSON".utf8)
        #expect(menu.items.isEmpty)
        menu.itemsData = nil
        #expect(menu.items.isEmpty)
    }

    @Test func everyWriteUndoesAndRedoesInOneStepAndLeavesFoodsAlone() throws {
        let menu = try edit {
            try RestaurantMenuStore.save(name: "Juniper", items: [steak, fries], source: .link("https://example.com"), in: context)
        }
        let identifier = menu.identifier
        undoManager.undo()
        #expect(try stored(RestaurantMenu.self).isEmpty)
        undoManager.redo()
        #expect(try storedMenu().identifier == identifier)
        #expect(try storedMenu().items == [steak, fries])

        // A food copied from the menu, whose link must outlive the menu.
        let menuItemID = steak.itemID(menuIdentifier: identifier)
        let foodModifiedAt = Date(timeIntervalSince1970: 1_000)
        edit {
            let food = Food(name: "Sirloin", brand: "Juniper", nutrients: NutrientValues(steak.nutrients))
            food.menuItemID = menuItemID
            food.modifiedAt = foodModifiedAt
            context.insert(food)
        }
        func expectFoodUnchanged() throws {
            let foods = try stored(Food.self)
            #expect(foods.map(\.menuItemID) == [menuItemID])
            #expect(foods.map(\.modifiedAt) == [foodModifiedAt])
            #expect(foods.map(\.nutrients) == [NutrientValues(steak.nutrients)])
        }
        /// The live menu: undo re-creates a deleted one.
        func current() throws -> RestaurantMenu {
            try #require(try RestaurantMenuStore.menus(in: context).first)
        }

        try edit { RestaurantMenuStore.add([salad], to: try current(), source: .file(name: "menu.pdf")) }
        #expect(try storedMenu().items == [steak, fries, salad])
        undoManager.undo()
        #expect(try storedMenu().items == [steak, fries])
        #expect(try storedMenu().sourceURL == "https://example.com")
        #expect(try storedMenu().sourceFileName == nil)
        undoManager.redo()
        #expect(try storedMenu().items == [steak, fries, salad])
        #expect(try storedMenu().sourceFileName == "menu.pdf")

        try edit { RestaurantMenuStore.replace([salad], in: try current(), source: .file(name: "new.pdf")) }
        #expect(try storedMenu().items == [salad])
        try expectFoodUnchanged()
        undoManager.undo()
        #expect(try storedMenu().items == [steak, fries, salad])
        undoManager.redo()
        #expect(try storedMenu().items == [salad])

        try edit { try RestaurantMenuStore.rename(try current(), to: "Juniper Lane") }
        undoManager.undo()
        #expect(try storedMenu().name == "Juniper")
        undoManager.redo()
        #expect(try storedMenu().name == "Juniper Lane")

        try edit { RestaurantMenuStore.delete(try current(), in: context) }
        #expect(try stored(RestaurantMenu.self).isEmpty)
        try expectFoodUnchanged()
        // The menu comes back whole, still the one its foods link to.
        undoManager.undo()
        #expect(try storedMenu().identifier == identifier)
        #expect(try storedMenu().name == "Juniper Lane")
        #expect(try storedMenu().items == [salad])
        #expect(try storedMenu().sourceFileName == "new.pdf")
        #expect(try storedMenu().importedAt != nil)
        undoManager.redo()
        #expect(try stored(RestaurantMenu.self).isEmpty)

        // Undoing a food's deletion keeps its link too.
        try edit { context.delete(try #require(try context.fetch(Food.byName).first)) }
        #expect(try stored(Food.self).isEmpty)
        undoManager.undo()
        try expectFoodUnchanged()
    }
}

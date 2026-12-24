import Foundation
import HealthCore
import os
import SwiftData

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "RestaurantFoods")

/// Copies restaurant menu items into the user's foods. This is the only way
/// such copies are written, so using an item again finds the same food.
///
/// Nothing here saves. Wrap each write and what follows (logging an entry)
/// in one `ModelContext.edit(undoManager:_:)`, so one Undo removes both.
@MainActor
public enum RestaurantFoodStore {
    /// Whether the user's foods have a copy of a menu item.
    public enum Status {
        /// No food was copied from the item.
        case new
        /// This copy still states the item's values.
        case copied(Food)
        /// Every copy's label differs from the item: the menu has changed
        /// since, or the user edited the food. This is the newest copy.
        case changed(Food)
    }

    /// The state of `item`'s copy in the user's foods.
    ///
    /// Among several copies (made by sync, or by `addAsNew`), it is the
    /// oldest that still matches (`RestaurantMenuItem.matchesLabel`), so
    /// every device picks the same one. When none does, it is the most
    /// recently created, which `addAsNew` made after the others. A lookup
    /// error is logged and treated as no copy.
    public static func status(of item: RestaurantMenuItem, in menu: RestaurantMenu, context: ModelContext) -> Status {
        let copies = copies(of: item.itemID(menuIdentifier: menu.identifier), in: context)
        if let match = copies.first(where: { item.matchesLabel(basis: $0.labelBasis, nutrients: $0.nutrients) }) {
            return .copied(match)
        }
        return copies.last.map(Status.changed) ?? .new
    }

    /// The user's copy of `item` that still matches it, created if there is
    /// none; `name` applies only to a new copy, as in `addAsNew`.
    ///
    /// For a `.changed` item this adds a second food: to change the copy the
    /// user has, call `update` instead.
    public static func food(
        for item: RestaurantMenuItem, in menu: RestaurantMenu, named name: String? = nil, context: ModelContext
    ) -> Food {
        if case .copied(let food) = status(of: item, in: menu, context: context) {
            return food
        }
        return addAsNew(item, in: menu, named: name, context: context)
    }

    /// Copies `item` into a new food, leaving any earlier copy as it is.
    ///
    /// The food has the given `name` (trimmed; the item's when `nil` or
    /// blank), the restaurant as its brand, and the item's serving and
    /// nutrients. A serving the menu gives no weight for has none. After
    /// that it is an ordinary food the user can edit.
    @discardableResult
    public static func addAsNew(
        _ item: RestaurantMenuItem, in menu: RestaurantMenu, named name: String? = nil, context: ModelContext
    ) -> Food {
        let givenName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let food = Food(
            name: givenName.isEmpty ? item.name : givenName,
            brand: menu.name,
            labelBasis: item.labelBasis,
            nutrients: NutrientValues(item.nutrients)
        )
        food.menuItemID = item.itemID(menuIdentifier: menu.identifier)
        context.insert(food)
        return food
    }

    /// Gives a `.changed` copy the item's current values through
    /// `Food.replaceLabel`, so recipes containing it are recalculated and
    /// log entries keep their snapshots.
    ///
    /// The food keeps its name, brand, photos and other serving sizes, and
    /// what its own serving is called, because recipe ingredients refer to a
    /// serving by its name.
    public static func update(_ food: Food, from item: RestaurantMenuItem) {
        food.replaceLabel(
            basis: updatedBasis(of: food, from: item),
            servingSizes: food.servingSizes,
            nutrients: NutrientValues(item.nutrients),
            thumbnailData: nil
        )
    }

    /// The label basis `update` gives `food`, for choosing an amount to log
    /// in the same edit as the update.
    public static func updatedBasis(of food: Food, from item: RestaurantMenuItem) -> LabelBasis {
        guard case .serving(let current) = food.labelBasis, case .serving(var serving) = item.labelBasis else {
            return item.labelBasis
        }
        serving.name = current.name
        return .serving(serving)
    }

    /// The user's own foods that probably are `item` under the given `name`
    /// (the item's when `nil`), best first, to use instead of a copy. Foods
    /// copied from a menu are left out: this item's copy is what `status`
    /// finds, and another's is another food.
    public static func existingFoods(
        like item: RestaurantMenuItem, in menu: RestaurantMenu, named name: String? = nil, context: ModelContext
    ) -> [DuplicateFood] {
        let draft = FoodMatchDescription(
            name: name ?? item.name, brand: menu.name, labelBasis: item.labelBasis, nutrients: NutrientValues(item.nutrients))
        do {
            return try Food.duplicateCandidates(for: draft, in: context) { $0.menuItemID == nil }
        } catch {
            logger.error("Couldn’t look up foods like a menu item: \(error, privacy: .public)")
            return []
        }
    }

    /// The foods copied from the item `menuItemID`, oldest first.
    private static func copies(of menuItemID: String, in context: ModelContext) -> [Food] {
        let descriptor = FetchDescriptor<Food>(
            predicate: #Predicate { $0.menuItemID == menuItemID },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        do {
            return try context.fetch(descriptor).filter { !$0.isDeleted }
        } catch {
            logger.error("Couldn’t look up a menu item’s copies: \(error, privacy: .public)")
            return []
        }
    }
}

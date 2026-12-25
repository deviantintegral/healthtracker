import Foundation
import HealthCore
import HealthStore
import SwiftData

extension UITestSeed {
    /// `-seed-restaurant-menu YES`: the stub mode's Juniper Lane Grill menu,
    /// saved; a copy of its Lane Smash Burger in My Foods from an older menu,
    /// with other values; and a chicken breast, so a search for "chicken"
    /// finds My Foods, Restaurant Foods and Reference Foods.
    static let restaurantMenuArgument = "-seed-restaurant-menu"

    @MainActor
    static func seedRestaurantMenu(in context: ModelContext) {
        let items = RestaurantImportSamples.menuItems
        guard
            let menu = try? RestaurantMenuStore.save(
                name: RestaurantImportSamples.name, items: items,
                source: .link("https://example.com/nutrition"), in: context),
            let burger = items.first(where: { $0.name == "Lane Smash Burger" })
        else { return }
        let copy = RestaurantFoodStore.food(for: burger, in: menu, named: burger.name, context: context)
        copy.nutrients[.energy] = 640
        copy.nutrients[.protein] = 36
        context.insert(
            Food(
                name: "Grilled chicken breast",
                labelBasis: .per100Grams,
                nutrients: NutrientValues([.energy: 165, .protein: 31, .totalFat: 3.6])
            ))
    }
}

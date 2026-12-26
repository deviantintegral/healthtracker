/// Where a menu's food and its copy in My Foods state different values, for
/// the user to choose between them. It can't tell which side changed: the
/// menu may be newer, or the user may have edited the copy.
///
/// It agrees with `RestaurantMenuItem.matchesLabel`, which decides whether
/// the user is asked at all, and also lists nutrients only the copy has,
/// because updating the copy from the menu drops them.
public struct RestaurantMenuComparison: Hashable, Sendable {
    /// One nutrient's two values, each as stated for its own serving. Nil
    /// where a side doesn't state it.
    public struct Difference: Hashable, Sendable {
        public var nutrient: Nutrient
        public var food: Double?
        public var menu: Double?

        public init(nutrient: Nutrient, food: Double?, menu: Double?) {
            self.nutrient = nutrient
            self.food = food
            self.menu = menu
        }
    }

    /// The servings weigh or measure differently, or the copy's label isn't
    /// per serving. What the serving is called doesn't count.
    public let servingDiffers: Bool
    /// The nutrients that differ, in label order. For a copy with a label
    /// per 100 g or 100 ml, every nutrient either side states, since equal
    /// numbers there aren't equal values.
    public let nutrients: [Difference]

    /// - Parameters:
    ///   - basis: the copy's label.
    ///   - nutrients: the copy's nutrients.
    public init(item: RestaurantMenuItem, basis: LabelBasis, nutrients: NutrientValues) {
        var probe = item
        probe.nutrients = [:]
        servingDiffers = !probe.matchesLabel(basis: basis, nutrients: nutrients)
        let isPerServing = if case .serving = basis { true } else { false }
        self.nutrients = Nutrient.allCases.compactMap { nutrient in
            let food = nutrients[nutrient]
            let menu = item.nutrients[nutrient]
            guard food != nil || menu != nil else { return nil }
            if isPerServing, let menu {
                probe.nutrients = [nutrient: menu]
                if probe.matchesLabel(basis: item.labelBasis, nutrients: nutrients) { return nil }
            }
            return Difference(nutrient: nutrient, food: food, menu: menu)
        }
    }
}

extension RestaurantMenuItem {
    /// What to check in a saved item's own values: the import's checks,
    /// without those about how the menu printed the row, which isn't saved.
    public var valueFlags: [MenuItemFlag] {
        MenuItemChecks.flags(for: self, cells: [], isTableRow: false)
    }
}

/// An item's ID across menus, and how it reads as a food's label.
extension RestaurantMenuItem {
    /// The serving's name when the menu prints none.
    public static let defaultServingName = "1 serving"

    /// "<menu identifier>/<key>".
    public func itemID(menuIdentifier: String) -> String {
        "\(menuIdentifier)/\(key)"
    }

    /// Values per one serving, named as printed.
    public var labelBasis: LabelBasis {
        let printed = servingText.flatMap { $0.isEmpty ? nil : $0 }
        return .serving(
            ServingSize(
                name: printed ?? Self.defaultServingName,
                grams: servingGrams,
                milliliters: servingMilliliters,
                kind: .serving))
    }

    /// Whether a food's label still states this item's values: per serving,
    /// with the same weight and volume, and every nutrient the item has,
    /// each within 0.01. The serving's name and nutrients only the food has
    /// don't count.
    public func matchesLabel(basis: LabelBasis, nutrients: NutrientValues) -> Bool {
        guard case .serving(let serving) = basis else { return false }
        func same(_ lhs: Double?, _ rhs: Double?) -> Bool {
            guard let lhs, let rhs else { return lhs == nil && rhs == nil }
            return abs(lhs - rhs) <= 0.01
        }
        return same(serving.grams, servingGrams)
            && same(serving.milliliters, servingMilliliters)
            && self.nutrients.allSatisfy { same(nutrients[$0.key], $0.value) }
    }
}

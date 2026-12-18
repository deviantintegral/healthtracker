import Foundation

/// The four headline values of a bundled product, as Scan Food's Product
/// Found step shows them before anything is saved: per serving when the
/// product's serving has a weight or volume (scaled by `ServingScaler`, as
/// everywhere else), else per 100 g or 100 ml as the database publishes
/// them. A value the product doesn't state is `nil`, never zero.
public struct ProductNutritionPreview: Equatable, Sendable {
    public enum Basis: Equatable, Sendable {
        /// One of the label's servings, such as "1 tbsp (15 g)".
        case serving(ServingSize)
        case per100Grams
        case per100Milliliters
    }

    public var basis: Basis
    /// Kilocalories.
    public var energy: Double?
    public var fat: Double?
    public var carbohydrate: Double?
    public var protein: Double?

    public init(_ product: BarcodeProduct) {
        var factor = 1.0
        var basis: Basis = product.labelBasis == .per100Milliliters ? .per100Milliliters : .per100Grams
        if let serving = product.serving,
            let scale = try? ServingScaler.factor(
                for: .servings(1, servingName: serving.name), basis: product.labelBasis, servings: product.servingSizes),
            scale > 0
        {
            factor = scale
            basis = .serving(serving)
        }
        self.basis = basis
        let values = product.nutrients.scaled(by: factor)
        energy = values[.energy]
        fat = values[.totalFat]
        carbohydrate = values[.totalCarbohydrate]
        protein = values[.protein]
    }
}

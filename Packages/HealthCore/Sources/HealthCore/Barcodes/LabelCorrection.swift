/// What a label scan would change on a food that already exists, such as one
/// saved from a barcode database: the differences worth offering the user
/// as a correction. Nothing here changes the food; applying a correction is
/// the app's job, through `Food.replaceLabel`, and only when the user
/// chooses it.
public struct LabelCorrection: Equatable, Sendable {
    /// One nutrient whose value differs, per 100 g or 100 ml (`comparedPer`),
    /// or per the shared basis when neither converts.
    public struct NutrientDifference: Equatable, Sendable {
        public var nutrient: Nutrient
        /// The food's value; `nil` when the food doesn't state it.
        public var current: Double?
        /// The scan's value; `nil` when the scan didn't find it, so applying
        /// the scan would remove the food's value.
        public var scanned: Double?

        public init(nutrient: Nutrient, current: Double?, scanned: Double?) {
            self.nutrient = nutrient
            self.current = current
            self.scanned = scanned
        }
    }

    /// The amount both labels' values were converted to: 100 g or 100 ml.
    /// `nil` when they couldn't be related and were compared as stated,
    /// because both use the same basis.
    public var comparedPer: EntryAmount?
    /// The nutrients that differ, in `Nutrient` order.
    public var nutrients: [NutrientDifference]
    /// Serving sizes on the scanned label (its own serving first) with a
    /// weight or volume the food has none of.
    public var newServings: [ServingSize]
    /// Whether the labels couldn't be compared at all (different bases
    /// that don't convert). The whole scan is then offered as is.
    public var isIncomparable: Bool

    public init(comparedPer: EntryAmount?, nutrients: [NutrientDifference], newServings: [ServingSize], isIncomparable: Bool = false) {
        self.comparedPer = comparedPer
        self.nutrients = nutrients
        self.newServings = newServings
        self.isIncomparable = isIncomparable
    }

    /// Whether the scan agrees with the food: nothing to offer.
    public var isEmpty: Bool { nutrients.isEmpty && newServings.isEmpty && !isIncomparable }

    /// Compares a scanned label with an existing food, using the duplicate
    /// matcher's tolerances: a value counts as different only when it is
    /// further from the food's than labels' rounding explains.
    public static func compare(food: FoodMatchDescription, scanned: FoodMatchDescription) -> LabelCorrection {
        let newServings = newServingSizes(food: food, scanned: scanned)
        let comparedPer: EntryAmount?
        let current: NutrientValues
        let scan: NutrientValues
        if let (amount, left, right) = DuplicateMatcher.commonBasis(food, scanned) {
            comparedPer = amount
            current = left
            scan = right
        } else if food.labelBasis == scanned.labelBasis {
            comparedPer = nil
            current = food.nutrients
            scan = scanned.nutrients
        } else {
            return LabelCorrection(comparedPer: nil, nutrients: [], newServings: newServings, isIncomparable: !scanned.nutrients.isEmpty)
        }

        var differences: [NutrientDifference] = []
        for nutrient in Nutrient.allCases {
            let a = current[nutrient]
            let b = scan[nutrient]
            switch (a, b) {
            case (nil, nil):
                continue
            case (let a?, let b?):
                if !DuplicateMatcher.isClose(a, b, nutrient: nutrient) {
                    differences.append(NutrientDifference(nutrient: nutrient, current: a, scanned: b))
                }
            default:
                differences.append(NutrientDifference(nutrient: nutrient, current: a, scanned: b))
            }
        }
        return LabelCorrection(comparedPer: comparedPer, nutrients: differences, newServings: newServings)
    }

    /// The scan's serving sizes whose grams or millilitres match none of
    /// the food's (within 2 %). Names are ignored: "1 cup" and "250 ml"
    /// can be the same serving.
    static func newServingSizes(food: FoodMatchDescription, scanned: FoodMatchDescription) -> [ServingSize] {
        let existing = ServingScaler.allServings(basis: food.labelBasis, servings: food.servingSizes)
        return ServingScaler.allServings(basis: scanned.labelBasis, servings: scanned.servingSizes).filter { serving in
            guard serving.grams != nil || serving.milliliters != nil else { return false }
            return !existing.contains { other in
                same(serving.grams, other.grams) || same(serving.milliliters, other.milliliters)
            }
        }
    }

    private static func same(_ a: Double?, _ b: Double?) -> Bool {
        guard let a, let b, a > 0, b > 0 else { return false }
        return abs(a - b) <= 0.02 * max(a, b)
    }
}

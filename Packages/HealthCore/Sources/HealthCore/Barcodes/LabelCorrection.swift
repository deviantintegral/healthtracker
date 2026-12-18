/// What a label scan would change on a food that already exists, such as one
/// saved from a barcode database: the differences worth offering the user
/// as a correction. Nothing here changes the food; applying a correction is
/// the app's job, through `Food.replaceLabel` with `applied`, and only when
/// the user chooses it.
///
/// Applying updates only the nutrients the scan read. A nutrient the scan
/// didn't read keeps the food's value, re-expressed on the scanned label's
/// basis (see `applying(_:to:)`).
public struct LabelCorrection: Equatable, Sendable {
    /// One nutrient whose value differs, per 100 g or 100 ml (`comparedPer`),
    /// or per the shared basis when neither converts.
    public struct NutrientDifference: Equatable, Sendable {
        public var nutrient: Nutrient
        /// The food's value; `nil` when the food doesn't state it.
        public var current: Double?
        /// The scan's value; `nil` when the scan didn't read it, so applying
        /// the scan keeps the food's value (see `unread`).
        public var scanned: Double?

        public init(nutrient: Nutrient, current: Double?, scanned: Double?) {
            self.nutrient = nutrient
            self.current = current
            self.scanned = scanned
        }

        /// Whether the scan differs from the food by more than
        /// `LabelCorrection.largeChangeThreshold` of the larger value. Only
        /// when both values are known: a value the food doesn't state, or
        /// the scan didn't read, isn't a likely misread. A change this big
        /// is more often a misread than a mislabelled database entry, so
        /// the review warns about it.
        public var isLargeChange: Bool {
            guard let current, let scanned else { return false }
            return abs(scanned - current) > LabelCorrection.largeChangeThreshold * max(abs(current), abs(scanned))
        }
    }

    /// A food's label once a scan is applied.
    public struct AppliedLabel: Equatable, Sendable {
        public var basis: LabelBasis
        public var servingSizes: [ServingSize]
        public var nutrients: NutrientValues

        public init(basis: LabelBasis, servingSizes: [ServingSize], nutrients: NutrientValues) {
            self.basis = basis
            self.servingSizes = servingSizes
            self.nutrients = nutrients
        }
    }

    /// How far a scanned value may differ from the saved one, as a fraction
    /// of the larger of the two, before the review flags it as a likely
    /// misread (see `NutrientDifference.isLargeChange`).
    public static let largeChangeThreshold = 0.2

    /// The amount both labels' values were converted to: 100 g or 100 ml.
    /// `nil` when they couldn't be related and were compared as stated,
    /// because both use the same basis.
    public var comparedPer: EntryAmount?
    /// The nutrients the scan read that differ from the food's (or that the
    /// food doesn't state), in `Nutrient` order.
    public var nutrients: [NutrientDifference]
    /// Nutrients the food states that the scan didn't read, in `Nutrient`
    /// order, with the food's value per `comparedPer` and no scanned value.
    /// Applying keeps them. Empty when the labels are incomparable.
    public var unread: [NutrientDifference]
    /// Nutrients both labels state whose values agree, in `Nutrient` order.
    /// The evidence that the scan read the label: a scan that read nothing
    /// differs in nothing either.
    public var agreed: [Nutrient]
    /// Serving sizes on the scanned label (its own serving first) with a
    /// weight or volume the food has none of.
    public var newServings: [ServingSize]
    /// Whether the labels couldn't be compared at all (different bases
    /// that don't convert). The whole scan is then offered as is.
    public var isIncomparable: Bool
    /// The food's label after applying the scan, or `nil` when the scan
    /// can't be applied without losing values: the food has nutrients the
    /// scan didn't read, and the scanned basis can't be related to the
    /// food's to re-express them.
    public var applied: AppliedLabel?

    public init(
        comparedPer: EntryAmount?,
        nutrients: [NutrientDifference],
        unread: [NutrientDifference] = [],
        agreed: [Nutrient] = [],
        newServings: [ServingSize],
        isIncomparable: Bool = false,
        applied: AppliedLabel? = nil
    ) {
        self.comparedPer = comparedPer
        self.nutrients = nutrients
        self.unread = unread
        self.agreed = agreed
        self.newServings = newServings
        self.isIncomparable = isIncomparable
        self.applied = applied
    }

    /// Whether the scan agrees with the food: nothing to offer. Nutrients
    /// the scan didn't read don't count, because applying keeps them.
    public var isEmpty: Bool { nutrients.isEmpty && newServings.isEmpty && !isIncomparable }

    /// Whether To Review drops this check without asking: applying the scan
    /// would change nothing, and the scan read the label's energy and it
    /// agrees with the food's. Without that, a scan that read little or
    /// nothing (a blurred photo) would also "match", and clearing it would
    /// tell the user a label was checked when it wasn't. The one definition
    /// of that rule, shared by every caller that clears checks.
    public var clearsByItself: Bool { isEmpty && agreed.contains(.energy) }

    /// Whether Apply has something to change and can change it.
    public var canApply: Bool { !isEmpty && applied != nil }

    /// Compares a scanned label with an existing food, using the duplicate
    /// matcher's tolerances: a value counts as different only when it is
    /// further from the food's than labels' rounding explains.
    public static func compare(food: FoodMatchDescription, scanned: FoodMatchDescription) -> LabelCorrection {
        let newServings = newServingSizes(food: food, scanned: scanned)
        let applied = applying(scanned, to: food)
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
            return LabelCorrection(
                comparedPer: nil, nutrients: [], newServings: newServings,
                isIncomparable: !scanned.nutrients.isEmpty, applied: applied
            )
        }

        var differences: [NutrientDifference] = []
        var unread: [NutrientDifference] = []
        var agreed: [Nutrient] = []
        for nutrient in Nutrient.allCases {
            switch (current[nutrient], scan[nutrient]) {
            case (nil, nil):
                continue
            case (let a?, let b?):
                if DuplicateMatcher.isClose(a, b, nutrient: nutrient) {
                    agreed.append(nutrient)
                } else {
                    differences.append(NutrientDifference(nutrient: nutrient, current: a, scanned: b))
                }
            case (let a?, nil):
                unread.append(NutrientDifference(nutrient: nutrient, current: a, scanned: nil))
            case (nil, let b?):
                differences.append(NutrientDifference(nutrient: nutrient, current: nil, scanned: b))
            }
        }
        return LabelCorrection(
            comparedPer: comparedPer, nutrients: differences, unread: unread, agreed: agreed,
            newServings: newServings, applied: applied
        )
    }

    /// The food's label with the scan applied:
    /// - the scanned label's basis;
    /// - every serving size the food had (including its old basis serving,
    ///   when that was a serving), then the label's new ones;
    /// - the scanned nutrients, plus every nutrient the scan didn't read at
    ///   the food's value converted to the scanned basis: 6 g of fibre per
    ///   100 g is kept as 1.8 g on a label per 30 g serving.
    ///
    /// Returns `nil` when unread nutrients need converting and the bases
    /// can't be related (a serving with no weight or volume that the food
    /// can't convert, and no serving of the same name). With no unread
    /// nutrients, the scan applies as read.
    public static func applying(_ scanned: FoodMatchDescription, to food: FoodMatchDescription) -> AppliedLabel? {
        var nutrients = scanned.nutrients
        let unread = food.nutrients.knownNutrients.filter { scanned.nutrients[$0] == nil }
        if !unread.isEmpty {
            guard let factor = factor(of: scanned.labelBasis, on: food) else { return nil }
            for nutrient in unread {
                nutrients[nutrient] = food.nutrients[nutrient].map { $0 * factor }
            }
        }

        let kept = ServingScaler.allServings(basis: food.labelBasis, servings: food.servingSizes)
        var basis = scanned.labelBasis
        var servings: [ServingSize] = []
        var names: Set<String> = []
        if case .serving(var base) = basis {
            // A label serving with no weight or volume takes them from the
            // food's serving of the same name, so the food can still be
            // logged by weight or volume.
            if base.grams == nil, base.milliliters == nil, let same = kept.first(where: { $0.name == base.name }) {
                base.grams = same.grams
                base.milliliters = same.milliliters
                basis = .serving(base)
            }
            // The new basis serving isn't listed again; the label's
            // serving wins over the food's of the same name.
            names.insert(base.name)
        }
        for serving in kept + newServingSizes(food: food, scanned: scanned) where names.insert(serving.name).inserted {
            servings.append(serving)
        }
        return AppliedLabel(basis: basis, servingSizes: servings, nutrients: nutrients)
    }

    /// How many of the food's label basis one of `basis` is: the factor
    /// that turns the food's values into values per `basis`. Tries the
    /// basis's weight, then its volume, then a food serving of the same
    /// name.
    static func factor(of basis: LabelBasis, on food: FoodMatchDescription) -> Double? {
        if basis == food.labelBasis { return 1 }
        let amounts: [EntryAmount] = switch basis {
        case .per100Grams:
            [.grams(100)]
        case .per100Milliliters:
            [.milliliters(100)]
        case .serving(let serving):
            [
                serving.grams.flatMap { $0 > 0 ? EntryAmount.grams($0) : nil },
                serving.milliliters.flatMap { $0 > 0 ? EntryAmount.milliliters($0) : nil },
                EntryAmount.servings(1, servingName: serving.name),
            ].compactMap { $0 }
        }
        for amount in amounts {
            if let factor = try? ServingScaler.factor(for: amount, basis: food.labelBasis, servings: food.servingSizes),
               factor.isFinite, factor > 0 {
                return factor
            }
        }
        return nil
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

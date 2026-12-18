import Foundation

/// One way to give an amount: grams, millilitres, or a number of one of the
/// food's named sizes ("Serving (30 g)", "1 cup (244 g)").
public enum AmountUnit: Hashable, Sendable {
    case grams
    case milliliters
    case serving(String)

    /// The amount `quantity` of this unit makes.
    public func amount(_ quantity: Double) -> EntryAmount {
        switch self {
        case .grams: .grams(quantity)
        case .milliliters: .milliliters(quantity)
        case .serving(let name): .servings(quantity, servingName: name)
        }
    }

    /// The unit and quantity that make up `amount`.
    public static func values(for amount: EntryAmount) -> (AmountUnit, Double) {
        switch amount {
        case .grams(let grams): (.grams, grams)
        case .milliliters(let ml): (.milliliters, ml)
        case .servings(let count, let name): (.serving(name), count)
        }
    }
}

/// What the amount screen offers for a label, and the amount it starts
/// with. Amounts are given in grams, millilitres (where the label or a
/// measured size relates them) or any of the food's named sizes, and are
/// stored in the unit they were given in.
public struct AmountRules: Hashable, Sendable {
    public var basis: LabelBasis
    public var servings: [ServingSize]
    /// The food's name, for telling a drink (`isLiquid`).
    public var foodName: String?

    public init(basis: LabelBasis, servings: [ServingSize], foodName: String? = nil) {
        self.basis = basis
        self.servings = servings
        self.foodName = foodName
    }

    /// A named size as the unit picker shows it.
    public struct NamedUnit: Hashable, Sendable {
        public enum Kind: Hashable, Sendable {
            /// The label's serving: "Serving (30 g)".
            case serving
            /// The package: "Package (500 g)".
            case package
            /// Any other size, under its own name: "1 cup (244 g)".
            case other
        }

        public var kind: Kind
        public var name: String
        /// Its weight (preferred) or volume, or `nil` with neither.
        public var measure: EntryAmount?

        public init(kind: Kind, name: String, measure: EntryAmount?) {
            self.kind = kind
            self.name = name
            self.measure = measure
        }
    }

    private var allServings: [ServingSize] {
        ServingScaler.allServings(basis: basis, servings: servings)
    }

    private var baseName: String? {
        if case .serving(let base) = basis { return base.name }
        return nil
    }

    private func scales(_ amount: EntryAmount) -> Bool {
        ServingScaler.canScale(amount, basis: basis, servings: servings)
    }

    private var gramsScale: Bool { scales(.grams(1)) }
    private var millilitersScale: Bool { scales(.milliliters(1)) }

    private static func positive(_ value: Double?) -> Double? {
        guard let value, value > 0 else { return nil }
        return value
    }

    private func kind(of size: ServingSize) -> NamedUnit.Kind {
        if size.name == baseName || size.kind == .serving { return .serving }
        if size.kind == .package { return .package }
        return .other
    }

    /// The named sizes that can be logged: the serving, then the package,
    /// then the others in stored order. A size named only by a metric amount
    /// ("250 ml", "100 g") is left to that unit when it's offered, unless
    /// it's the label's serving or the package. FNDDS's add-in amounts
    /// ("Guideline amount per fl oz of beverage") aren't portions of the
    /// food, so they aren't offered; an amount logged in one still scales.
    private var namedSizes: [ServingSize] {
        let grams = gramsScale
        let milliliters = millilitersScale
        let offered = allServings.filter { size in
            guard scales(.servings(1, servingName: size.name)) else { return false }
            guard kind(of: size) == .other else { return true }
            guard !PortionText.isGuidelineAmount(size.name) else { return false }
            switch Self.metricUnit(ofName: size.name) {
            case .grams?: return !grams
            case .milliliters?: return !milliliters
            default: return true
            }
        }
        return [NamedUnit.Kind.serving, .package, .other].flatMap { rank in offered.filter { kind(of: $0) == rank } }
    }

    /// `.grams` for a name like "100 g", `.milliliters` for "250 ml", else `nil`.
    private static func metricUnit(ofName name: String) -> AmountUnit? {
        let text = name.trimmingCharacters(in: .whitespaces).lowercased()
        let number = text.prefix { $0.isNumber || $0 == "." || $0 == "," }
        guard !number.isEmpty else { return nil }
        let unit = text.dropFirst(number.count).trimmingCharacters(in: .whitespaces)
        switch unit {
        case "g": return .grams
        case "ml": return .milliliters
        default: return nil
        }
    }

    /// The units the amount screen offers: grams and millilitres where they
    /// scale, then the named sizes.
    public var units: [AmountUnit] {
        var units: [AmountUnit] = []
        if gramsScale { units.append(.grams) }
        if millilitersScale { units.append(.milliliters) }
        return units + namedSizes.map { .serving($0.name) }
    }

    /// How the picker names a size, or `nil` for grams, millilitres or a
    /// name the food doesn't have.
    public func namedUnit(for unit: AmountUnit) -> NamedUnit? {
        guard case .serving(let name) = unit, let size = allServings.first(where: { $0.name == name }) else { return nil }
        let measure: EntryAmount? = if let grams = Self.positive(size.grams) {
            .grams(grams)
        } else if let ml = Self.positive(size.milliliters) {
            .milliliters(ml)
        } else {
            nil
        }
        return NamedUnit(kind: kind(of: size), name: size.name, measure: measure)
    }

    // MARK: Liquids

    /// Words in a name that mean a drink.
    static let drinkWords: Set<String> = [
        "milk", "juice", "beverage", "beverages", "drink", "drinks", "water", "coffee", "tea", "soda", "cola",
        "beer", "wine", "liqueur", "alcohol", "cocktail", "smoothie", "shake", "milkshake", "kefir", "nectar",
        "lemonade", "broth", "soup", "kombucha", "fluid",
    ]

    /// Words that mean the food is dry, even if it makes a drink.
    static let dryWords: Set<String> = ["powder", "powdered", "dry", "dried", "mix", "flakes"]

    /// Whether the food is a drink people measure by volume: millilitres
    /// scale, the first part of its name (before any comma) has a drink
    /// word, and no part has a dry word. "Milk, fluid, 2%" and "Orange
    /// juice" are drinks; "Cheese, ricotta, whole milk" and "Tuna, canned
    /// in water" aren't.
    public var isLiquid: Bool {
        guard millilitersScale, let foodName else { return false }
        func words(_ text: some StringProtocol) -> Set<String> {
            Set(text.lowercased().split { !$0.isLetter }.map(String.init))
        }
        let head = foodName.split(separator: ",", maxSplits: 1).first ?? ""
        return !words(head).isDisjoint(with: Self.drinkWords) && words(foodName).isDisjoint(with: Self.dryWords)
    }

    // MARK: Defaults and editing

    /// The amount to start with: the last amount, in the unit it was logged
    /// in, while it still scales; else one of the label's serving; else
    /// 100 ml for a per-100 ml label or a drink; else 100 g; else 100 ml;
    /// else one of the first named size; else `nil`.
    public func defaultAmount(lastAmount: EntryAmount?) -> EntryAmount? {
        if let lastAmount, scales(lastAmount) { return lastAmount }
        let labelServing = baseName ?? allServings.first { $0.kind == .serving }?.name
        if let labelServing, scales(.servings(1, servingName: labelServing)) {
            return .servings(1, servingName: labelServing)
        }
        if millilitersScale, basis == .per100Milliliters || isLiquid { return .milliliters(100) }
        if gramsScale { return .grams(100) }
        if millilitersScale { return .milliliters(100) }
        return namedSizes.first.map { .servings(1, servingName: $0.name) }
    }

    /// The quantity to show after the user picks `unit`: one of a named
    /// size; the current amount in grams or millilitres, to the nearest
    /// whole number from 10 up and to two decimals below (the field's
    /// precision); or `nil` to keep the number shown, when there's nothing
    /// to convert.
    public func quantity(switching amount: EntryAmount?, to unit: AmountUnit) -> Double? {
        if case .serving = unit { return 1 }
        guard let amount,
              let factor = try? ServingScaler.factor(for: amount, basis: basis, servings: servings),
              let perUnit = try? ServingScaler.factor(for: unit.amount(1), basis: basis, servings: servings),
              perUnit > 0
        else { return nil }
        let exact = factor / perUnit
        let quantity = exact >= 10 ? exact.rounded() : (exact * 100).rounded() / 100
        return quantity > 0 ? quantity : nil
    }

    /// The next multiple of ½ above (`up`) or below `quantity`, never less
    /// than ½; a quantity of ½ or less doesn't go down. With no quantity, 1
    /// going up and ½ going down.
    public static func halfStep(from quantity: Double?, up: Bool) -> Double {
        guard let quantity else { return up ? 1 : 0.5 }
        if !up, quantity <= 0.5 { return quantity }
        let halves = quantity * 2
        let next = up ? (halves + 1e-9).rounded(.down) + 1 : (halves - 1e-9).rounded(.up) - 1
        return max(next / 2, 0.5)
    }
}

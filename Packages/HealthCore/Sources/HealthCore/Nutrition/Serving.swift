/// A named portion, optionally with its weight or volume, such as
/// "1 cup (250 ml)" or "2 biscuits (30 g)".
public struct ServingSize: Codable, Hashable, Sendable {
    public var name: String
    public var grams: Double?
    public var milliliters: Double?
    /// Whether this is the label's serving or a package. Nil for sizes the
    /// user made or that were stored before kinds existed.
    public var kind: Kind?

    public enum Kind: String, Codable, Hashable, Sendable {
        case serving
        case package
    }

    public init(name: String, grams: Double? = nil, milliliters: Double? = nil, kind: Kind? = nil) {
        self.name = name
        self.grams = grams
        self.milliliters = milliliters
        self.kind = kind
    }
}

/// What a label's numbers refer to. North American labels state values per
/// serving; EU and UK labels per 100 g or 100 ml.
public enum LabelBasis: Codable, Hashable, Sendable {
    case serving(ServingSize)
    case per100Grams
    case per100Milliliters
}

/// How much of a food was eaten.
public enum EntryAmount: Codable, Hashable, Sendable {
    /// A number of servings of a named serving size.
    case servings(Double, servingName: String)
    case grams(Double)
    case milliliters(Double)
}

public enum ScalingError: Error, Equatable, Sendable {
    /// The amount can't be related to the label basis, for example grams
    /// against a per-serving label with no serving weight.
    case notConvertible
    /// The amount names a serving size the food doesn't have.
    case unknownServing(String)
}

/// Converts an eaten amount into a factor that multiplies the label's values.
public enum ServingScaler {
    /// - Parameters:
    ///   - amount: what was eaten.
    ///   - basis: what the label's values refer to.
    ///   - servings: the food's other named serving sizes.
    public static func factor(for amount: EntryAmount, basis: LabelBasis, servings: [ServingSize]) throws(ScalingError) -> Double {
        switch basis {
        case .serving(let base):
            switch amount {
            case .servings(let count, let name):
                if name == base.name { return count }
                let serving = try lookup(name, basis: basis, servings: servings)
                if let grams = serving.grams, let baseGrams = base.grams, baseGrams > 0 {
                    return count * grams / baseGrams
                }
                if let ml = serving.milliliters, let baseMl = base.milliliters, baseMl > 0 {
                    return count * ml / baseMl
                }
                throw .notConvertible
            case .grams(let grams):
                guard let baseGrams = base.grams, baseGrams > 0 else { throw .notConvertible }
                return grams / baseGrams
            case .milliliters(let ml):
                guard let baseMl = base.milliliters, baseMl > 0 else { throw .notConvertible }
                return ml / baseMl
            }
        case .per100Grams:
            switch amount {
            case .grams(let grams):
                return grams / 100
            case .servings(let count, let name):
                guard let grams = try lookup(name, basis: basis, servings: servings).grams else { throw .notConvertible }
                return count * grams / 100
            case .milliliters:
                throw .notConvertible
            }
        case .per100Milliliters:
            switch amount {
            case .milliliters(let ml):
                return ml / 100
            case .servings(let count, let name):
                guard let ml = try lookup(name, basis: basis, servings: servings).milliliters else { throw .notConvertible }
                return count * ml / 100
            case .grams:
                throw .notConvertible
            }
        }
    }

    /// Whether `amount`'s kind (servings of that size, grams or millilitres)
    /// can be logged for this food at all.
    public static func canScale(_ amount: EntryAmount, basis: LabelBasis, servings: [ServingSize]) -> Bool {
        (try? factor(for: amount, basis: basis, servings: servings)) != nil
    }

    /// Every serving size an entry can name: the label's own serving first,
    /// then the others.
    public static func allServings(basis: LabelBasis, servings: [ServingSize]) -> [ServingSize] {
        if case .serving(let base) = basis {
            return [base] + servings.filter { $0.name != base.name }
        }
        return servings
    }

    private static func lookup(_ name: String, basis: LabelBasis, servings: [ServingSize]) throws(ScalingError) -> ServingSize {
        guard let serving = allServings(basis: basis, servings: servings).first(where: { $0.name == name }) else {
            throw .unknownServing(name)
        }
        return serving
    }
}

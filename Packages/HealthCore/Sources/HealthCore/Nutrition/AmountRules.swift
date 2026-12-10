/// One way to give an amount: grams, millilitres, or servings of a named
/// size that has neither a weight nor a volume.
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

/// A named size the amount screen offers as one tap, in grams or
/// millilitres.
public struct AmountPreset: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case serving
        case package
        /// A size without a kind, shown under its own name.
        case other(String)
    }

    public var kind: Kind
    /// Always `.grams` or `.milliliters`.
    public var amount: EntryAmount

    public init(kind: Kind, amount: EntryAmount) {
        self.kind = kind
        self.amount = amount
    }
}

/// What the amount screen offers for a label, and the amount it starts
/// with. Amounts are logged in grams or millilitres where the label allows;
/// servings are kept for sizes with no weight or volume.
public struct AmountRules: Hashable, Sendable {
    public var basis: LabelBasis
    public var servings: [ServingSize]

    public init(basis: LabelBasis, servings: [ServingSize]) {
        self.basis = basis
        self.servings = servings
    }

    private var allServings: [ServingSize] {
        ServingScaler.allServings(basis: basis, servings: servings)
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

    /// The sizes with neither a weight nor a volume that can still be logged.
    private var unweightedServings: [ServingSize] {
        allServings.filter {
            Self.positive($0.grams) == nil && Self.positive($0.milliliters) == nil
                && scales(.servings(1, servingName: $0.name))
        }
    }

    /// The units the amount screen offers: grams and millilitres where they
    /// scale, then every serving with no weight or volume.
    public var units: [AmountUnit] {
        var units: [AmountUnit] = []
        if gramsScale { units.append(.grams) }
        if millilitersScale { units.append(.milliliters) }
        return units + unweightedServings.map { .serving($0.name) }
    }

    /// A size as grams (preferred) or millilitres, or `nil` with neither.
    private func measured(_ size: ServingSize) -> EntryAmount? {
        if gramsScale, let grams = Self.positive(size.grams) { return .grams(grams) }
        if millilitersScale, let ml = Self.positive(size.milliliters) { return .milliliters(ml) }
        return nil
    }

    /// The named sizes with a weight or volume: the serving, then the
    /// package, then the others in stored order, without repeated amounts.
    public var presets: [AmountPreset] {
        var base: String?
        if case .serving(let serving) = basis { base = serving.name }
        let found: [(rank: Int, preset: AmountPreset)] = allServings.compactMap { size in
            guard let amount = measured(size) else { return nil }
            let kind: AmountPreset.Kind
            if size.name == base || size.kind == .serving {
                kind = .serving
            } else if size.kind == .package {
                kind = .package
            } else {
                kind = .other(size.name)
            }
            let rank = switch kind {
            case .serving: 0
            case .package: 1
            case .other: 2
            }
            return (rank, AmountPreset(kind: kind, amount: amount))
        }
        var seen: Set<EntryAmount> = []
        var result: [AmountPreset] = []
        for rank in 0...2 {
            for item in found where item.rank == rank && seen.insert(item.preset.amount).inserted {
                result.append(item.preset)
            }
        }
        return result
    }

    /// `amount` in grams (preferred) or millilitres when it's servings of a
    /// size with a weight or volume; otherwise unchanged.
    public func converted(_ amount: EntryAmount) -> EntryAmount {
        guard case .servings(let count, let name) = amount,
              let size = allServings.first(where: { $0.name == name })
        else { return amount }
        if gramsScale, let grams = Self.positive(size.grams) { return .grams(count * grams) }
        if millilitersScale, let ml = Self.positive(size.milliliters) { return .milliliters(count * ml) }
        return amount
    }

    /// Whether two amounts come to the same thing once converted, such as
    /// 2 × "1 cup (30 g)" and 60 g.
    public func isSameAmount(_ a: EntryAmount, _ b: EntryAmount) -> Bool {
        converted(a) == converted(b)
    }

    /// The amount to start with: the last amount (converted) while it still
    /// scales, else the label's serving, else 100 g or 100 ml, else one of
    /// the first serving with no weight, else `nil`.
    public func defaultAmount(lastAmount: EntryAmount?) -> EntryAmount? {
        if let lastAmount {
            let last = converted(lastAmount)
            if scales(last) { return last }
        }
        var labelServing: ServingSize?
        if case .serving(let serving) = basis {
            labelServing = serving
        } else {
            labelServing = allServings.first { $0.kind == .serving }
        }
        if let labelServing, let amount = measured(labelServing) { return amount }
        if gramsScale { return .grams(100) }
        if millilitersScale { return .milliliters(100) }
        return unweightedServings.first.map { .servings(1, servingName: $0.name) }
    }
}

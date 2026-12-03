/// Nutrient amounts in canonical units (see `Nutrient.unit`).
///
/// A missing nutrient means "unknown", not zero. Encodes as a dictionary
/// keyed by `Nutrient.rawValue`; unknown keys are dropped when decoding, so
/// data written by a newer app version still decodes.
public struct NutrientValues: Equatable, Sendable {
    public private(set) var amounts: [Nutrient: Double]

    public init(_ amounts: [Nutrient: Double] = [:]) {
        self.amounts = amounts
    }

    public subscript(nutrient: Nutrient) -> Double? {
        get { amounts[nutrient] }
        set { amounts[nutrient] = newValue }
    }

    public var isEmpty: Bool { amounts.isEmpty }

    /// Nutrients with a known amount, in label order.
    public var knownNutrients: [Nutrient] { Nutrient.allCases.filter { amounts[$0] != nil } }

    public func scaled(by factor: Double) -> NutrientValues {
        NutrientValues(amounts.mapValues { $0 * factor })
    }

    /// Sums known amounts. A nutrient is unknown in the result only when it
    /// is unknown on both sides; use `DailyNutrition` to track gaps.
    public static func + (lhs: NutrientValues, rhs: NutrientValues) -> NutrientValues {
        NutrientValues(lhs.amounts.merging(rhs.amounts, uniquingKeysWith: +))
    }
}

extension NutrientValues: Codable {
    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode([String: Double].self)
        var amounts: [Nutrient: Double] = [:]
        for (key, value) in raw {
            if let nutrient = Nutrient(rawValue: key) {
                amounts[nutrient] = value
            }
        }
        self.init(amounts)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(Dictionary(uniqueKeysWithValues: amounts.map { ($0.key.rawValue, $0.value) }))
    }
}

/// Units for displaying and entering energy. Storage is always kcal.
public enum EnergyUnit: String, CaseIterable, Codable, Sendable {
    case kilocalories = "kcal"
    case kilojoules = "kJ"

    public static let kilojoulesPerKilocalorie = 4.184

    public func kilocalories(from value: Double) -> Double {
        switch self {
        case .kilocalories: value
        case .kilojoules: value / Self.kilojoulesPerKilocalorie
        }
    }

    public func value(fromKilocalories kilocalories: Double) -> Double {
        switch self {
        case .kilocalories: kilocalories
        case .kilojoules: kilocalories * Self.kilojoulesPerKilocalorie
        }
    }
}

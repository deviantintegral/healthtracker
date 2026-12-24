import Foundation

/// A unit a column states, in its header or in a row of units under it.
public enum MenuColumnUnit: String, Codable, Hashable, Sendable {
    case grams, milligrams, micrograms, kilocalories, kilojoules, milliliters, percent

    init(_ unit: NutrientUnit) {
        self = switch unit {
        case .grams: .grams
        case .milligrams: .milligrams
        case .micrograms: .micrograms
        case .kilocalories: .kilocalories
        }
    }

    /// `value`, stated in this unit, in `nutrient`'s own unit. Nil when the
    /// two can't be converted, such as a percentage or grams of energy.
    ///
    /// A column with no stated unit is already in the nutrient's own unit, so
    /// it needs no conversion.
    public func amount(_ value: Double, for nutrient: Nutrient) -> Double? {
        if self == Self(nutrient.unit) { return value }
        if nutrient.unit == .kilocalories {
            return switch self {
            case .kilocalories: value
            case .kilojoules: EnergyUnit.kilojoules.kilocalories(from: value)
            default: nil
            }
        }
        let mass: LabelUnit? = switch self {
        case .grams: .grams
        case .milligrams: .milligrams
        case .micrograms: .micrograms
        default: nil
        }
        return mass?.grams.map { value * $0 / nutrient.unit.grams }
    }
}

/// Works out what a menu table's column holds from its header.
public enum MenuColumnMatcher {
    /// Short forms only table headers use, where width is scarce. Elsewhere
    /// they're too ambiguous for `NutrientNameMatcher`.
    private static let abbreviations: [String: String] = [
        "sat": "saturated", "chol": "cholesterol", "carb": "carbohydrate", "carbo": "carbohydrate",
        "prot": "protein", "cal": "calories", "cals": "calories", "fib": "fiber",
        "transfat": "trans fat", "satfat": "saturated fat",
    ]

    private static let servingWords: Set<String> = ["serving", "portion", "weight", "poids"]

    private static let itemNameHeaders: Set<[String]> = [
        ["item"], ["items"], ["item", "name"], ["menu", "item"], ["menu", "items"], ["name"], ["aliment"], ["aliments"],
        ["produit"], ["produits"], ["product"], ["products"], ["food"], ["foods"], ["description"], ["plat"], ["plats"],
    ]

    /// `header` is the column's whole header: stacked lines already joined and
    /// split words rejoined.
    public static func role(forHeader header: String) -> MenuColumnRole {
        let words = foldedWords(header)
        let isPercent = header.contains("%")
        let namesDailyValue = words.contains("dv") || words.contains("vq")
            || contains(words, phrase: ["daily", "value"]) || contains(words, phrase: ["valeur", "quotidienne"])
        if isPercent, namesDailyValue { return .percentDailyValue }

        let expanded = words.map { abbreviations[$0] ?? $0 }
        var match = NutrientNameMatcher.match(expanded.joined(separator: " "))
        // French tables head total fat "Gras"; the label matcher knows only
        // the longer "matières grasses".
        if match == .unknown, words.contains("gras") { match = .nutrient(.totalFat) }
        // A narrow column can break a word without a hyphen: "Cholestér ol".
        if match == .unknown {
            for (first, rest) in zip(words, words.dropFirst()) where first.count >= 5 && rest.count <= 3 {
                match = NutrientNameMatcher.match(first + rest)
                if match != .unknown { break }
            }
        }

        switch match {
        case .nutrient(let nutrient):
            // A percentage of a nutrient is never an amount of it.
            if isPercent { return .percentDailyValue }
            // International units can't be converted, and reading them as the
            // nutrient's own unit would be wrong many times over.
            if words.contains("iu") || words.contains("ui") { return .notUsed }
            // No food holds grams of cholesterol, so the unit is a misprint and
            // the values can't be trusted to be in either.
            if nutrient == .cholesterol, unit(forHeader: header) == .grams { return .notUsed }
            return .nutrient(nutrient)
        case .salt, .ignored:
            return .notUsed
        case .unknown:
            if words.contains(where: servingWords.contains) { return .servingSize }
            if itemNameHeaders.contains(words) { return .itemName }
            return .notUsed
        }
    }

    /// The unit `header` states, such as "(mg)", or nil.
    public static func unit(forHeader header: String) -> MenuColumnUnit? {
        if header.contains("%") { return .percent }
        let tokens = header.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        if tokens.contains("ml") { return .milliliters }
        let units = tokens.compactMap(LabelUnit.init)
        // kcal wins when a header states both, as on a label.
        if tokens.contains("kcal") { return .kilocalories }
        if units.contains(.kilojoules) { return .kilojoules }
        return switch units.first {
        case .grams?: .grams
        case .milligrams?: .milligrams
        case .micrograms?: .micrograms
        case .kilocalories?: .kilocalories
        default: nil
        }
    }

    /// Whether a cell holds only a unit: "(mg)", "g", "kcal".
    static func isUnit(_ text: String) -> Bool {
        let bare = text.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: .init(charactersIn: "()[]"))
        return LabelUnit(bare) != nil || bare.lowercased() == "ml" || bare.lowercased() == "% dv"
    }
}

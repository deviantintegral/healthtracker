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

    /// Carbohydrate less fibre and the like, which isn't total carbohydrate.
    private static let netWords: Set<String> = [
        "net", "nets", "nette", "nettes", "digestible", "available", "assimilable", "assimilables",
    ]
    private static let addedWords: Set<String> = ["added", "ajoute", "ajoutes"]
    /// Sugar alcohols aren't sugars.
    private static let alcoholWords: Set<String> = [
        "alcohol", "alcohols", "alcool", "alcools", "polyol", "polyols", "polyalcool", "polyalcools",
    ]

    /// What a header says about its column.
    struct Reading {
        var role: MenuColumnRole
        /// Whether a rule decided the column can't be used, unlike a header
        /// no rule knows, which may still be suggested a nutrient.
        var isRefused = false
        /// Whether the header names a nutrient, even one that's refused.
        var namesNutrient = false

        /// - Parameter namesNutrient: whether the header is a nutrition
        ///   table's all the same.
        static func refused(namesNutrient: Bool) -> Reading {
            Reading(role: .notUsed, isRefused: true, namesNutrient: namesNutrient)
        }
    }

    /// `header` is the column's whole header: stacked lines already joined and
    /// split words rejoined.
    public static func role(forHeader header: String) -> MenuColumnRole {
        reading(forHeader: header).role
    }

    static func reading(forHeader header: String) -> Reading {
        let words = foldedWords(header)
        let isPercent = header.contains("%")
        if namesDailyValue(words) { return Reading(role: .percentDailyValue) }
        // "Weight Watchers Points" is no weight.
        if words.contains(where: { $0.hasSuffix("points") || $0 == "watchers" }) { return .refused(namesNutrient: false) }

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
            if isPercent { return Reading(role: .percentDailyValue) }
            if namesSeveral(header) || isAnotherQuantity(words, than: nutrient) { return .refused(namesNutrient: true) }
            // International units can't be converted, and reading them as the
            // nutrient's own unit would be wrong many times over.
            if words.contains("iu") || words.contains("ui") { return .refused(namesNutrient: true) }
            // No food holds grams of cholesterol, so the unit is a misprint and
            // the values can't be trusted to be in either.
            if nutrient == .cholesterol, unit(forHeader: header) == .grams { return .refused(namesNutrient: true) }
            return Reading(role: .nutrient(nutrient), namesNutrient: true)
        case .salt, .ignored:
            return .refused(namesNutrient: true)
        case .unknown:
            if words.contains(where: alcoholWords.contains) { return .refused(namesNutrient: false) }
            if words.contains(where: servingWords.contains) { return Reading(role: .servingSize) }
            if itemNameHeaders.contains(words) { return Reading(role: .itemName) }
            return Reading(role: .notUsed)
        }
    }

    private static func namesDailyValue(_ words: [String]) -> Bool {
        words.contains("dv") || words.contains("vq")
            || contains(words, phrase: ["daily", "value"]) || contains(words, phrase: ["valeur", "quotidienne"])
    }

    /// Whether text says that what's under it is percentages, and of no
    /// nutrient in particular: "% Daily Value".
    static func isPercentTitle(_ text: String) -> Bool {
        let words = foldedWords(text)
        guard text.contains("%") || namesDailyValue(words) else { return false }
        return !text.contains(/\d\s*%/)
            && NutrientNameMatcher.matches(in: words.map { abbreviations[$0] ?? $0 }).isEmpty
    }

    /// "Net Carbs", "Sugar Alcohol" and "Sugars, added" name less than the
    /// nutrient they're matched to.
    private static func isAnotherQuantity(_ words: [String], than nutrient: Nutrient) -> Bool {
        switch nutrient {
        case .totalCarbohydrate: words.contains { netWords.contains($0) || alcoholWords.contains($0) }
        case .totalSugars: words.contains { addedWords.contains($0) || alcoholWords.contains($0) }
        default: false
        }
    }

    /// Whether a header names two nutrients: "Saturated + Trans Fat", "Total
    /// Fat / Sat Fat". One nutrient in two languages is still one.
    private static func namesSeveral(_ header: String) -> Bool {
        let joined = header.replacing(/[\/+&|]/, with: " and ")
        var names: [NutrientNameMatcher.Match] = []
        for part in foldedWords(joined).split(whereSeparator: { ["and", "et", "or", "ou"].contains($0) }) {
            let words = part.map { abbreviations[$0] ?? $0 }
            var found = NutrientNameMatcher.matches(in: words)
            // "Saturated Fat" names one fat, "Total Fat Sat Fat" two.
            let fats: [NutrientNameMatcher.Match] = [.nutrient(.saturatedFat), .nutrient(.transFat),
                .nutrient(.polyunsaturatedFat), .nutrient(.monounsaturatedFat)]
            if found.contains(where: fats.contains), !contains(words, phrase: ["total", "fat"]),
               !contains(words, phrase: ["lipides", "totaux"]) {
                found.removeAll { $0 == .nutrient(.totalFat) }
            }
            // "Carbohydrate of which sugars" is sugars.
            if found.contains(.nutrient(.totalSugars)), words.contains("which") || words.contains("dont") {
                found.removeAll { $0 == .nutrient(.totalCarbohydrate) }
            }
            names += found.filter { !names.contains($0) }
        }
        return names.count > 1
    }

    /// The unit `header` states, such as "(mg)", or nil.
    public static func unit(forHeader header: String) -> MenuColumnUnit? {
        if header.contains("%") || namesDailyValue(foldedWords(header)) { return .percent }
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

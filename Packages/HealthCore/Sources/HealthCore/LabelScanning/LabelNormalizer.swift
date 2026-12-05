import Foundation

/// A scanned label in the app's value types.
public struct NormalizedLabel: Equatable, Codable, Sendable {
    public var name: String
    public var brand: String?
    public var netQuantity: String?
    /// Nil when the label's basis couldn't be read.
    public var basis: LabelBasis?
    public var servingSizes: [ServingSize]
    /// Amounts in canonical units (see `Nutrient.unit`).
    public var nutrients: NutrientValues
    /// Names of rows that couldn't be mapped to a nutrient or unit.
    public var unmappedRows: [String]
    public var uncertainFields: [String]

    public init(
        name: String, brand: String? = nil, netQuantity: String? = nil, basis: LabelBasis?,
        servingSizes: [ServingSize] = [], nutrients: NutrientValues, unmappedRows: [String] = [], uncertainFields: [String] = []
    ) {
        self.name = name
        self.brand = brand
        self.netQuantity = netQuantity
        self.basis = basis
        self.servingSizes = servingSizes
        self.nutrients = nutrients
        self.unmappedRows = unmappedRows
        self.uncertainFields = uncertainFields
    }
}

/// Turns a model's raw reading into the app's value types.
public enum LabelNormalizer {
    /// Milligrams of sodium per gram of salt (salt is 40 % sodium).
    static let sodiumMilligramsPerGramOfSalt = 400.0

    public static func normalize(_ label: ScannedLabel) -> NormalizedLabel {
        var nutrients = NutrientValues()
        var unmapped: [String] = []
        var kilojoules: Double?
        var salt: Double?

        for row in label.nutrients {
            let (number, inlineUnit) = splitAmount(row.amount)
            let unitText = row.unit.trimmingCharacters(in: .whitespaces).isEmpty ? inlineUnit : row.unit
            let unit = unitText.isEmpty ? nil : LabelUnit(unitText)
            // %DV columns aren't amounts.
            if unit == .percent { continue }
            guard let amount = LabelNumber.parse(number), unitText.isEmpty || unit != nil else {
                unmapped.append(row.name)
                continue
            }

            switch NutrientNameMatcher.match(row.name) {
            case .ignored:
                continue
            case .unknown:
                unmapped.append(row.name)
            case .salt:
                guard let grams = grams(amount, unit, default: .grams) else { unmapped.append(row.name); continue }
                salt = salt ?? grams
            case .nutrient(.energy):
                switch unit {
                case nil, .kilocalories?:
                    if nutrients[.energy] == nil { nutrients[.energy] = amount }
                case .kilojoules?:
                    kilojoules = kilojoules ?? amount
                default:
                    unmapped.append(row.name)
                }
            case .nutrient(let nutrient):
                guard let grams = grams(amount, unit, default: nutrient.unit) else { unmapped.append(row.name); continue }
                if nutrients[nutrient] == nil { nutrients[nutrient] = grams / nutrient.unit.grams }
            }
        }
        // kcal wins when a label states both.
        if nutrients[.energy] == nil, let kilojoules {
            nutrients[.energy] = EnergyUnit.kilojoules.kilocalories(from: kilojoules)
        }
        if nutrients[.sodium] == nil, let salt {
            nutrients[.sodium] = salt * sodiumMilligramsPerGramOfSalt
        }

        let basis = label.basis.flatMap(LabelBasisParser.parse)
        var baseServingName: String?
        if case .serving(let serving)? = basis { baseServingName = serving.name }
        let servings = label.otherServings.compactMap(LabelBasisParser.servingSize).filter { $0.name != baseServingName }

        return NormalizedLabel(
            name: label.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            brand: nonEmpty(label.brand),
            netQuantity: nonEmpty(label.netQuantity),
            basis: basis,
            servingSizes: servings,
            nutrients: nutrients,
            unmappedRows: unmapped,
            uncertainFields: label.uncertainFields
        )
    }

    /// Splits "0.2 g" or "4g" into its number and unit.
    private static func splitAmount(_ amount: String) -> (number: String, unit: String) {
        guard let index = amount.firstIndex(where: { $0.isLetter || $0 == "%" || $0 == "µ" || $0 == "μ" }) else {
            return (amount, "")
        }
        return (String(amount[..<index]), String(amount[index...]).trimmingCharacters(in: .whitespaces))
    }

    /// The amount in grams, or nil when `unit` isn't a mass.
    private static func grams(_ amount: Double, _ unit: LabelUnit?, default defaultUnit: NutrientUnit) -> Double? {
        guard let unit else { return amount * defaultUnit.grams }
        return unit.grams.map { amount * $0 }
    }

    private static func nonEmpty(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

/// Guesses whether OCR text comes from a nutrition panel rather than a
/// product front, by counting nutrition keywords.
public enum NutritionPanelDetector {
    private static let keywords = [
        "nutrition facts", "valeur nutritive", "nutrition information", "calories", "energy", "fat", "lipides",
        "carbohydrate", "glucides", "protein", "proteines", "sodium", "salt", "daily value", "per 100",
    ]

    public static func isLikelyPanel(text: String) -> Bool {
        let words = foldedWords(text)
        let hits = keywords.filter { contains(words, phrase: foldedWords($0)) }.count
        return hits >= 3
    }
}

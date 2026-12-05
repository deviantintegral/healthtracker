import Foundation
import HealthCore

/// Which source nutrients become which `Nutrient`, and how their units
/// convert.
public enum NutrientMapping {
    /// USDA `nutrient_nbr` and CNF `Nutrient_Code` share these numbers.
    public static let sharedCodes: [String: Nutrient] = [
        "208": .energy,
        "204": .totalFat,
        "606": .saturatedFat,
        "605": .transFat,
        "646": .polyunsaturatedFat,
        "645": .monounsaturatedFat,
        "601": .cholesterol,
        "307": .sodium,
        "306": .potassium,
        "205": .totalCarbohydrate,
        "291": .dietaryFiber,
        "269": .totalSugars,
        "539": .addedSugars,
        "203": .protein,
        "320": .vitaminA,
        "401": .vitaminC,
        "328": .vitaminD,
        "301": .calcium,
        "303": .iron,
    ]

    /// USDA numbers used only when the primary one is missing, in order.
    /// Foundation Foods often have no 208 Energy, only Atwater Specific
    /// (958) or General (957) energy, and report total sugars as 269.3.
    /// These are published values, not calculations.
    public static let fdcFallbacks: [Nutrient: [String]] = [
        .energy: ["958", "957"],
        .totalSugars: ["269.3"],
    ]

    /// CoFID column codes. CHO is available carbohydrate (it excludes
    /// fibre) and is stored as published, as a UK label's "Carbohydrate"
    /// is. Retinol equivalents aren't RAE, so vitamin A isn't mapped.
    public static let cofidCodes: [String: Nutrient] = [
        "KCALS": .energy,
        "PROT": .protein,
        "FAT": .totalFat,
        "CHO": .totalCarbohydrate,
        "TOTSUG": .totalSugars,
        "AOACFIB": .dietaryFiber,
        "SATFOD": .saturatedFat,
        "MONOFOD": .monounsaturatedFat,
        "POLYFOD": .polyunsaturatedFat,
        "FODTRANS": .transFat,
        "CHOL": .cholesterol,
        "NA": .sodium,
        "K": .potassium,
        "CA": .calcium,
        "FE": .iron,
        "VITD": .vitaminD,
        "VITC": .vitaminC,
    ]

    /// Reads a unit name as a source writes it ("g", "Milligram", "µg",
    /// "UG", "kcal", "kilocalorie").
    public static func unit(named name: String) -> NutrientUnit? {
        switch name.trimmingCharacters(in: .whitespaces).lowercased() {
        case "g", "gram", "grams": .grams
        case "mg", "milligram", "milligrams": .milligrams
        case "µg", "μg", "ug", "mcg", "microgram", "micrograms": .micrograms
        case "kcal", "kilocalorie", "kilocalories": .kilocalories
        default: nil
        }
    }

    /// `value` in `nutrient`'s canonical unit. Mass units convert by an
    /// exact power of ten (through `Decimal`, so no binary rounding is
    /// introduced); anything else throws.
    public static func canonical(_ value: Double, unit: NutrientUnit, for nutrient: Nutrient, code: String) throws -> Double {
        if unit == nutrient.unit { return value }
        guard let from = massExponent(unit), let to = massExponent(nutrient.unit),
              let decimal = Decimal(string: NumberText.format(value))
        else { throw SourceError.unexpectedUnit(code: code, unit: unit.rawValue) }
        let exponent = from - to
        var scaled = decimal
        for _ in 0..<abs(exponent) {
            scaled = exponent > 0 ? scaled * 10 : scaled / 10
        }
        guard let result = Double(NSDecimalNumber(decimal: scaled).stringValue) else {
            throw SourceError.badValue(NSDecimalNumber(decimal: scaled).stringValue)
        }
        return result
    }

    /// Powers of ten relative to a microgram.
    private static func massExponent(_ unit: NutrientUnit) -> Int? {
        switch unit {
        case .grams: 6
        case .milligrams: 3
        case .micrograms: 0
        case .kilocalories: nil
        }
    }
}

/// Formats numbers the way the catalogue stores them: the shortest decimal
/// that reads back as the same `Double`, with no trailing ".0", so a
/// published "9.544150000" is written as 9.54415 and "182" as 182.
public enum NumberText {
    public static func format(_ value: Double) -> String {
        if value == value.rounded(), abs(value) < 1e15 {
            return String(Int64(value))
        }
        return "\(value)"
    }

    /// Reads a published number, allowing surrounding spaces.
    public static func parse(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        return Double(trimmed)
    }
}

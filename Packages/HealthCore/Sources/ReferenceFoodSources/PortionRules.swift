import Foundation
import HealthCore

/// Which of a source row's portions become servings, and which state a
/// volume. Every row ships; this only drops portion names that mean nothing
/// to a person.
public enum PortionRules {
    /// Portions that add nothing over entering grams: reference amounts
    /// (RACC, NLEA serving) and 100 g.
    public static func isDroppedPortion(name: String) -> Bool {
        let words = SearchText.words(in: name)
        if words.contains("racc") || words.contains("nlea") { return true }
        return words == ["100", "g"] || words == ["100g"] || words == ["1", "100", "g"] || words == ["100", "grams"]
    }

    /// Millilitres in a US customary unit, at its US definition.
    private static let usCustomary: [String: Double] = [
        "cup": 236.5882365, "cups": 236.5882365,
        "fl oz": 29.5735295625,
        "tbsp": 14.78676478125, "tablespoon": 14.78676478125, "tablespoons": 14.78676478125,
        "tsp": 4.92892159375, "teaspoon": 4.92892159375, "teaspoons": 4.92892159375,
        "pint": 473.176473, "pints": 473.176473,
        "quart": 946.352946, "quarts": 946.352946,
    ]

    /// The volume a portion's name states, when the name is only a volume:
    /// "250 ml", "15 ml" and, with `usCustomary` (USDA's data), "1 cup",
    /// "0.5 cup", "1 fl oz", "1 tbsp" or "1 cup (8 fl oz)". Its gram weight is
    /// then the source's own measure of that volume, so millilitres convert
    /// through it without a guessed density. Customary units use their US
    /// definitions (1 cup = 236.588 ml), which define a volume, not a density.
    ///
    /// A qualified measure ("250 ml chopped", "1 cup, diced"), a container
    /// ("1 can (284 ml)"), "amount to make 250ml" or "Guideline amount per
    /// fl oz of beverage" isn't the volume of the food as eaten, so it has
    /// none. Rounded to three decimals.
    public static func milliliters(inName name: String, usCustomary: Bool) -> Double? {
        var text = name.trimmingCharacters(in: .whitespaces).lowercased()
        if usCustomary, text.hasSuffix(" cup (8 fl oz)") {
            text = String(text.dropLast(" (8 fl oz)".count))
        }
        let number = text.prefix { $0.isNumber || $0 == "." }
        guard !number.isEmpty, let quantity = Double(number), quantity > 0 else { return nil }
        let unit = text.dropFirst(number.count).trimmingCharacters(in: .whitespaces)
        let perUnit: Double? = if unit == "ml" {
            1
        } else if usCustomary {
            Self.usCustomary[unit]
        } else {
            nil
        }
        guard let perUnit else { return nil }
        return (quantity * perUnit * 1000).rounded() / 1000
    }
}

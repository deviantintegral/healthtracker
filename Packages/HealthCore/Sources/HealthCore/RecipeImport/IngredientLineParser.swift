import Foundation

/// An ingredient line split into its quantity, unit and food words, such as
/// 2, "cup" and "flour" for "2 cups flour, sifted".
public struct ParsedIngredientLine: Equatable, Sendable {
    /// The line as written.
    public var text: String
    /// `nil` when the line has none ("salt and pepper").
    public var quantity: Double?
    /// A canonical unit (`IngredientUnit`), such as "g", "cup" or
    /// "clove". `nil` when the line counts the food itself ("2 eggs").
    public var unit: String?
    /// The food words as written, without the amount, notes after a comma
    /// or anything in parentheses, such as "all-purpose flour".
    public var food: String

    public init(text: String, quantity: Double?, unit: String?, food: String) {
        self.text = text
        self.quantity = quantity
        self.unit = unit
        self.food = food
    }
}

/// Units an ingredient line may use: weights and volumes with fixed
/// conversions, and counted units ("clove", "can") that only a food's own
/// serving names can resolve.
public enum IngredientUnit {
    /// Grams per unit.
    static let weights: [String: Double] = [
        "g": 1, "kg": 1000, "oz": 28.349523, "lb": 453.59237,
    ]

    /// Millilitres per unit. Cups and spoons are metric (250, 15 and 5 mL),
    /// as Canadian recipes and the Canadian Nutrient File's portions use;
    /// a US cup (237 mL) is about 5% less.
    static let volumes: [String: Double] = [
        "ml": 1, "l": 1000, "cup": 250, "tbsp": 15, "tsp": 5,
        "floz": 29.57353, "pint": 473.17647, "quart": 946.35295,
    ]

    static let counted: Set<String> = [
        "can", "tin", "clove", "slice", "pinch", "dash", "package", "packet", "stick", "bunch", "sprig",
        "handful", "head", "jar", "bottle", "piece", "sheet", "stalk", "leaf", "envelope", "scoop", "drop",
        "fillet", "ear", "knob", "bag", "box", "container", "carton", "rib", "wedge", "strip",
    ]

    private static let aliases: [String: String] = [
        "gram": "g", "gramme": "g", "gr": "g", "gm": "g", "grams": "g",
        "kilogram": "kg", "kilo": "kg", "kgs": "kg",
        "millilitre": "ml", "milliliter": "ml", "mls": "ml",
        "litre": "l", "liter": "l", "lt": "l",
        "cup": "cup", "c": "cup",
        "tablespoon": "tbsp", "tbs": "tbsp", "tbl": "tbsp", "tbsp": "tbsp", "tb": "tbsp",
        "teaspoon": "tsp", "tsp": "tsp", "ts": "tsp",
        "ounce": "oz", "oz": "oz",
        "pound": "lb", "lb": "lb", "lbs": "lb",
        "pt": "pint", "qt": "quart",
        "pkg": "package", "pc": "piece", "pce": "piece", "leave": "leaf", "leaves": "leaf",
    ]

    /// The canonical unit for a word, such as "tbsp" for "Tablespoons" or
    /// "clove" for "cloves". `nil` for a word that isn't a unit.
    static func canonical(_ word: String) -> String? {
        let lower = word.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard !lower.isEmpty else { return nil }
        for candidate in [lower, SpokenText.singular(lower)] {
            if let alias = aliases[candidate] { return alias }
            if weights[candidate] != nil || volumes[candidate] != nil || counted.contains(candidate) { return candidate }
        }
        return nil
    }

    static func isMetric(_ unit: String) -> Bool {
        ["g", "kg", "ml", "l"].contains(unit)
    }
}

/// Splits written ingredient lines ("1 1/2 cups (190 g) all-purpose flour,
/// sifted") into quantity, unit and food words. Handles integers,
/// decimals (with a point or a comma), fractions ("1/2", "1 1/2", "½"),
/// ranges ("2–3", the lower number), number words, metric and US units
/// with abbreviations and plurals, metric amounts in parentheses (which win
/// over cups and ounces), and notes after a comma.
public enum IngredientLineParser {
    /// `nil` for section headers ("For the sauce:") and lines with no
    /// food words.
    public static func parse(_ line: String) -> ParsedIngredientLine? {
        let original = line.trimmingCharacters(in: .whitespacesAndNewlines)
        var text = original.trimmingCharacters(in: CharacterSet(charactersIn: "-–—•*·▢☐□▪◦ \t"))
        guard !text.isEmpty, !isHeader(text) else { return nil }

        // A metric amount in parentheses: "1 cup (125 g) flour".
        var metric: (quantity: Double, unit: String)?
        for group in parenthesised(text) {
            let inner = tokens(normalizedNumbers(group))
            if let (quantity, rest) = leadingQuantity(inner), let word = rest.first,
               let unit = IngredientUnit.canonical(word), IngredientUnit.isMetric(unit) {
                metric = (quantity, unit)
                break
            }
        }
        text = text.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\[[^\]]*\]"#, with: " ", options: .regularExpression)

        var words = tokens(normalizedNumbers(text))
        var quantity: Double?
        var unit: String?
        if let (value, rest) = leadingQuantity(words) {
            quantity = value
            words = rest
            if let first = words.first, let canonical = IngredientUnit.canonical(first), words.count > 1 {
                unit = canonical
                words.removeFirst()
                // "fl oz"
                if canonical == "oz", words.first?.lowercased() == "fl" { unit = "floz" }
            } else if words.count > 1, words.first?.lowercased() == "fl",
                      words.dropFirst().first.flatMap(IngredientUnit.canonical) == "oz" {
                unit = "floz"
                words.removeFirst(2)
            }
        } else if let first = words.first?.lowercased(), first == "a" || first == "an",
                  words.count > 2, let canonical = IngredientUnit.canonical(words[1]) {
            // "a pinch of salt"
            quantity = 1
            unit = canonical
            words.removeFirst(2)
        }
        if quantity != nil, words.first?.lowercased() == "of" { words.removeFirst() }

        if let metric, unit.map(IngredientUnit.isMetric) != true {
            quantity = metric.quantity
            unit = metric.unit
        }

        var food = words.joined(separator: " ")
        if let comma = food.firstIndex(of: ",") { food = String(food[..<comma]) }
        food = food
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-–—*"))
        guard food.contains(where: \.isLetter) else { return nil }
        return ParsedIngredientLine(text: original, quantity: quantity, unit: unit, food: food)
    }

    /// Lines in plain text (OCR or a page without a recipe block) that look
    /// like ingredients, for when the model can't run: lines that start
    /// with a quantity and name a food. When the text has an "Ingredients"
    /// heading, only the lines after it, up to a method heading, are read.
    /// Numbered steps ("1. Preheat the oven") are skipped.
    public static func ingredientLines(in text: String) -> [String] {
        var lines = text.components(separatedBy: .newlines)
        if let heading = lines.firstIndex(where: RecipeHeadings.isIngredientsHeading) {
            lines = Array(lines[(heading + 1)...])
            if let end = lines.firstIndex(where: { RecipeHeadings.isMethodHeading($0) || RecipeHeadings.isAfterMethodHeading($0) }) {
                lines = Array(lines[..<end])
            }
        }
        return lines
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { line in
                guard line.range(of: #"^\d+\s*[.)]\s"#, options: .regularExpression) == nil,
                      let parsed = parse(line)
                else { return false }
                return parsed.quantity != nil
            }
    }

    /// The yield in plain text, such as "Serves 4" or "Makes 12 cookies":
    /// the first short line with one.
    public static func yieldLine(in text: String) -> String? {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { line in
                line.count <= 60
                    && line.range(of: #"(?i)\b(serves|servings?|yield|yields|makes|portions)\b"#, options: .regularExpression) != nil
                    && RecipeYield.parse(line) != nil
            }
    }

    // MARK: - Pieces

    /// "For the sauce:", "Sauce:", "FILLING".
    private static func isHeader(_ line: String) -> Bool {
        if line.hasSuffix(":") { return true }
        let lower = line.lowercased()
        if lower.hasPrefix("for the ") && !lower.contains(where: \.isNumber) { return true }
        if RecipeHeadings.isIngredientsHeading(line) || RecipeHeadings.isMethodHeading(line) { return true }
        return false
    }

    private static func parenthesised(_ text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: #"\(([^)]*)\)"#) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        }
    }

    /// Unicode fractions as decimals ("1½" is "1 0.5"), decimal commas as
    /// points, digits split from letters ("200g" is "200 g") and ranges
    /// spaced ("2-3" is "2 - 3").
    static func normalizedNumbers(_ text: String) -> String {
        var expanded = ""
        for character in text {
            if let fraction = SpokenText.fractions[character] {
                expanded += " \(fraction) "
            } else if character == "⁄" {
                expanded += "/"
            } else {
                expanded.append(character)
            }
        }
        return expanded
            // "1,000 g" is a thousands separator; "1,5 kg" a decimal comma.
            .replacingOccurrences(of: #"(\d),(\d{3})(?!\d)"#, with: "$1$2", options: .regularExpression)
            .replacingOccurrences(of: #"(\d),(\d)"#, with: "$1.$2", options: .regularExpression)
            .replacingOccurrences(of: #"(\d)\s*([-–—])\s*(\d)"#, with: "$1 $2 $3", options: .regularExpression)
            .replacingOccurrences(of: #"(\d)([A-Za-z])"#, with: "$1 $2", options: .regularExpression)
    }

    private static func tokens(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// A leading quantity: a number, a mixed number ("1 1/2", "1 0.5"), a
    /// number word, with a range's upper bound skipped ("2 - 3", "2 to 3").
    private static func leadingQuantity(_ words: [String]) -> (Double, [String])? {
        guard let first = words.first, let value = number(first) else { return nil }
        var quantity = value
        var rest = Array(words.dropFirst())
        if value == value.rounded(), let next = rest.first, let fraction = number(next), fraction > 0, fraction < 1,
           next.contains("/") || next.hasPrefix("0.") {
            quantity += fraction
            rest.removeFirst()
        }
        if let separator = rest.first?.lowercased(), ["-", "–", "—", "to", "or"].contains(separator),
           rest.count > 1, number(rest[1]) != nil {
            rest.removeFirst(2)
            // "2 - 2 1/2"
            if let next = rest.first, next.contains("/"), number(next).map({ $0 < 1 }) == true { rest.removeFirst() }
        }
        guard quantity > 0 else { return nil }
        return (quantity, rest)
    }

    private static func number(_ word: String) -> Double? {
        let lower = word.lowercased()
        guard lower.first?.isNumber == true || lower.first?.isLetter == true else { return nil }
        return SpokenText.number(lower)
    }
}

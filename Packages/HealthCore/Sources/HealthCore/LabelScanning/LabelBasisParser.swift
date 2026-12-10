/// Reads what a label's values refer to from phrases such as
/// "Per 2/3 cup (55 g)", "pour 100 g" or "Serving Size 1 cup (250 mL)".
public enum LabelBasisParser {
    public static func parse(_ text: String) -> LabelBasis? {
        // Bilingual labels repeat the phrase per language, on separate lines
        // or split by " / ". The first language that parses wins, but a
        // serving without an amount takes the amount from a later part, as
        // in "Per 1/2 cup / par 1/2 tasse (125 mL)".
        let parts = text.split(whereSeparator: \.isNewline).flatMap { $0.split(separator: " / ") }
        let parsed = parts.compactMap { parsePart(String($0)) }
        guard case .serving(var serving)? = parsed.first, serving.grams == nil, serving.milliliters == nil else {
            return parsed.first
        }
        for case .serving(let other) in parsed.dropFirst() where other.grams != nil || other.milliliters != nil {
            serving.grams = other.grams
            serving.milliliters = other.milliliters
            break
        }
        return .serving(serving)
    }

    /// A serving size phrase without a leading "per", for example
    /// "1 biscuit (12 g)". Nil for per-100 phrases or empty text.
    public static func servingSize(_ text: String) -> ServingSize? {
        if case .serving(let serving)? = parse(text) { return serving }
        return nil
    }

    private static func parsePart(_ part: String) -> LabelBasis? {
        let prefix = /^\s*(?:(?:typical values|nutrition facts|amount|serving size|serving|portion|per|pour|par|for)\b\s*:?\s*)*/
            .ignoresCase()
        let rest = part.replacing(prefix, with: "", maxReplacements: 1).trimmingCharacters(in: .whitespaces)
        guard !rest.isEmpty else { return nil }

        if let match = rest.wholeMatch(of: /100\s*(g|ml)/.ignoresCase()) {
            return match.1.lowercased() == "g" ? .per100Grams : .per100Milliliters
        }
        if let match = rest.wholeMatch(of: /(.*?)\s*\(\s*([\d.,]+)\s*(g|ml)\s*\)\s*/.ignoresCase()),
           let amount = LabelNumber.parse(String(match.2)) {
            let name = match.1.trimmingCharacters(in: .whitespaces)
            return .serving(serving(name: name.isEmpty ? "\(match.2) \(match.3)" : name, amount: amount, unit: String(match.3)))
        }
        if let match = rest.wholeMatch(of: /([\d.,]+)\s*(g|ml)/.ignoresCase()), let amount = LabelNumber.parse(String(match.1)) {
            return .serving(serving(name: rest, amount: amount, unit: String(match.2)))
        }
        return .serving(ServingSize(name: rest, kind: .serving))
    }

    private static func serving(name: String, amount: Double, unit: String) -> ServingSize {
        unit.lowercased() == "g"
            ? ServingSize(name: name, grams: amount, kind: .serving)
            : ServingSize(name: name, milliliters: amount, kind: .serving)
    }
}

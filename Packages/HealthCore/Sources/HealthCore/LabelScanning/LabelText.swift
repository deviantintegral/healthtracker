import Foundation

/// Parses numbers as labels print them.
public enum LabelNumber {
    private static let unicodeFractions: [Character: Double] = [
        "½": 1.0 / 2, "⅓": 1.0 / 3, "⅔": 2.0 / 3, "¼": 1.0 / 4, "¾": 3.0 / 4, "⅕": 1.0 / 5, "⅛": 1.0 / 8,
    ]

    /// Accepts decimal points or commas ("2,5"), grouped thousands ("1 234",
    /// "1,234"), fractions ("2/3", "1 1/2", "½") and an upper bound ("<1",
    /// read as 1). Returns nil for anything else.
    public static func parse(_ text: String) -> Double? {
        var text = text
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("<") {
            text = String(text.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        guard !text.isEmpty else { return nil }

        if let last = text.last, let fraction = unicodeFractions[last] {
            let whole = text.dropLast().trimmingCharacters(in: .whitespaces)
            if whole.isEmpty { return fraction }
            return decimal(whole).map { $0 + fraction }
        }
        if let match = text.wholeMatch(of: /(\d+)\s+(\d+)\/(\d+)/),
           let whole = Double(match.1), let fraction = fraction(match.2, match.3) {
            return whole + fraction
        }
        if let match = text.wholeMatch(of: /(\d+)\/(\d+)/) {
            return fraction(match.1, match.2)
        }
        return decimal(text)
    }

    private static func fraction(_ numerator: Substring, _ denominator: Substring) -> Double? {
        guard let n = Double(numerator), let d = Double(denominator), d != 0 else { return nil }
        return n / d
    }

    private static func decimal(_ text: String) -> Double? {
        var text = text
        if text.wholeMatch(of: /[1-9]\d{0,2}( \d{3})+/) != nil {
            text = text.replacingOccurrences(of: " ", with: "")
        } else if text.wholeMatch(of: /[1-9]\d{0,2}(,\d{3})+/) != nil {
            // Exactly three digits after each comma, and a leading group
            // that isn't 0: thousands, as in "1,234 mg". Otherwise a comma
            // is a decimal comma, as in "0,125 g".
            text = text.replacingOccurrences(of: ",", with: "")
        } else {
            text = text.replacingOccurrences(of: ",", with: ".")
        }
        guard text.wholeMatch(of: /\d+(\.\d+)?|\.\d+/) != nil else { return nil }
        return Double(text)
    }
}

/// Units a label row can be stated in.
enum LabelUnit: Equatable {
    case grams, milligrams, micrograms, kilocalories, kilojoules, percent

    init?(_ text: String) {
        switch text.trimmingCharacters(in: .whitespaces).lowercased() {
        case "g", "gr", "gram", "grams", "gramme", "grammes": self = .grams
        case "mg": self = .milligrams
        case "µg", "μg", "mcg", "ug": self = .micrograms
        case "kcal", "cal", "cals", "calorie", "calories", "kcals": self = .kilocalories
        case "kj": self = .kilojoules
        case "%": self = .percent
        default: return nil
        }
    }

    /// Grams per unit, for masses.
    var grams: Double? {
        switch self {
        case .grams: 1
        case .milligrams: 1e-3
        case .micrograms: 1e-6
        default: nil
        }
    }
}

extension NutrientUnit {
    var grams: Double {
        switch self {
        case .grams: 1
        case .milligrams: 1e-3
        case .micrograms: 1e-6
        case .kilocalories: .nan
        }
    }
}

/// Lowercase, without accents or punctuation, words separated by single
/// spaces: "Oméga-3 / Lipides" becomes "omega 3 lipides".
func foldedWords(_ text: String) -> [String] {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en"))
        .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        .map(String.init)
}

/// Whether `phrase`'s words appear consecutively in `words`.
func contains(_ words: [String], phrase: [String]) -> Bool {
    guard !phrase.isEmpty, words.count >= phrase.count else { return false }
    return (0...(words.count - phrase.count)).contains { start in
        Array(words[start..<(start + phrase.count)]) == phrase
    }
}

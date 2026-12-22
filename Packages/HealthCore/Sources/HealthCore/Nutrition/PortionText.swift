import Foundation

/// How a named size reads: a source's portion name tidied for display, a
/// logged number of it ("2 slices · 70 g"), and its name in the unit picker.
///
/// Names are only changed where they're shown. The stored name stays the
/// source's (or the user's) own, because amounts refer to a size by it.
///
/// The plural rule is English only, as the names are: the sources publish
/// English names, and the app isn't translated yet.
public enum PortionText {
    // MARK: Tidying

    /// Whether the name is one of FNDDS's add-in amounts ("Guideline amount
    /// per fl oz of beverage", "Guideline amount on regular sandwich"): how
    /// much of the food goes with something else, not a portion of it.
    public static func isGuidelineAmount(_ name: String) -> Bool {
        name.lowercased().contains("guideline amount")
    }

    /// A portion name as it's shown: CNF's "amount to make 250ml" reads
    /// "Makes 250 ml", and a number run into its unit is spaced ("350g"
    /// to "350 g"). Any other name is only trimmed.
    public static func tidied(_ name: String) -> String {
        var text = name.trimmingCharacters(in: .whitespaces)
        let prefix = "amount to make "
        if text.lowercased().hasPrefix(prefix) {
            text = "Makes " + text.dropFirst(prefix.count)
        }
        return spacingMetricUnits(in: text)
    }

    /// "250ml" to "250 ml" and "75g" to "75 g", where the unit ends the word.
    private static func spacingMetricUnits(in text: String) -> String {
        var result = ""
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            result.append(character)
            index = text.index(after: index)
            guard character.isNumber else { continue }
            let rest = text[index...].lowercased()
            for unit in ["ml", "g"] where rest.hasPrefix(unit) {
                let after = rest.dropFirst(unit.count).first
                if after == nil || after?.isLetter == false {
                    result.append(" ")
                }
                break
            }
        }
        return result
    }

    // MARK: Logged amounts

    /// `count` of a named size as lists show it: "¾ cup · 175 g" for one of
    /// "¾ cup (175 g)", "2 slices · 70 g" for two of "1 slice" weighing
    /// 35 g, "1.5 servings · 45 g". One of a size keeps its name as written.
    /// For any other count the size's number is multiplied out and its
    /// counted word made plural, and detail in brackets, which describes
    /// one of it ("1 cup (8 fl oz)", "1 medium fruit (7cm dia)"), is left
    /// out. The weight (else volume) is `size`'s, else the one the name
    /// states in brackets, for `count` of it.
    ///
    /// A name that can't be counted that way ("Makes 250 ml", "355 ml can",
    /// "1 serving 1 cup", "1/16 pizza" where the total isn't a common
    /// fraction) reads as its name for one and "2 × name" otherwise.
    public static func servings(
        _ count: Double,
        of name: String,
        size: ServingSize? = nil,
        separator: String = " · ",
        locale: Locale = .current
    ) -> String {
        let parsed = Parsed(tidied(name))
        var text: String
        if count == 1 {
            // As written, with a number if the name has none ("1 serving").
            text = parsed.quantity == nil && parsed.countableHead != nil ? "1 \(parsed.name)" : parsed.name
        } else if let head = parsed.countableHead, let rest = parsed.restForSeveral,
                  let number = quantityText(count * (parsed.quantity ?? 1), asFraction: parsed.quantityIsFraction, locale: locale) {
            text = "\(number) \(pluralized(head, for: rounded(count * (parsed.quantity ?? 1))))\(rest)"
        } else {
            text = "\(decimal(count, locale: locale)) × \(parsed.name)"
        }
        if let measure = measure(count: count, parsed: parsed, size: size, locale: locale) {
            text += separator + measure
        }
        return text
    }

    /// The weight or volume of `count` of the size, unless the name is that
    /// measure already ("140 g").
    private static func measure(count: Double, parsed: Parsed, size: ServingSize?, locale: Locale) -> String? {
        let one: EntryAmount? = if let grams = size?.grams, grams > 0 {
            .grams(grams)
        } else if let ml = size?.milliliters, ml > 0 {
            .milliliters(ml)
        } else {
            parsed.statedMeasure
        }
        switch one {
        case .grams(let grams)?:
            return parsed.firstHeadWord == "g" ? nil : "\(measureNumber(grams * count, locale: locale)) g"
        case .milliliters(let ml)?:
            return parsed.firstHeadWord == "ml" ? nil : "\(measureNumber(ml * count, locale: locale)) ml"
        default:
            return nil
        }
    }

    // MARK: Unit picker

    /// A size with no weight or volume as the unit picker names it for the
    /// quantity typed: "slice" for one of "1 slice", "slices" for two. A
    /// name with its own number other than one ("2 cookies", "½ cup"), or
    /// one that can't be counted, is only tidied.
    public static func unit(_ name: String, quantity: Double?) -> String {
        let parsed = Parsed(tidied(name))
        guard let head = parsed.countableHead, parsed.quantity == nil || parsed.quantity == 1 else { return parsed.name }
        let several = rounded(quantity ?? 1) != 1
        guard let rest = several ? parsed.restForSeveral : parsed.rest else { return parsed.name }
        return pluralized(head, for: rounded(quantity ?? 1)) + rest
    }

    // MARK: Natural portions

    /// Whether a reference portion is one item of the food as people eat it
    /// ("1 medium", "1 slice", "1 large egg"): a single counted thing, not
    /// a weight, volume or dimension, a container or a whole dish, an
    /// amount to prepare or a yield.
    static func isNaturalPortion(_ name: String) -> Bool {
        let lowered = name.lowercased()
        guard !isGuidelineAmount(name),
              !["amount", "yield", "refuse", "food guide", "as purchased"].contains(where: lowered.contains)
        else { return false }
        let parsed = Parsed(tidied(name))
        guard parsed.quantity == 1, let head = parsed.countableHead else { return false }
        let words = head.lowercased().split { !$0.isLetter }.map(String.init)
        guard let first = words.first, !measureWords.contains(first) else { return false }
        return Set(words).isDisjoint(with: sharedOrWholeWords)
    }

    /// A natural portion for a list: its number and name without bracketed
    /// detail, then its weight: "1 medium fruit (182 g)".
    public static func natural(_ size: ServingSize, locale: Locale = .current) -> String {
        let parsed = Parsed(tidied(size.name))
        let rest = parsed.rest.prefix { $0 != "(" && $0 != "=" }.trimmingCharacters(in: .whitespaces)
        var text = parsed.leading + rest
        if text.isEmpty { text = parsed.name }
        guard let grams = size.grams, grams > 0 else { return text }
        return "\(text) (\(measureNumber(grams, locale: locale)) g)"
    }

    /// A size with its weight, else volume, for a list of sizes:
    /// "1 package (64 g)". Only its name when it has neither, or the name
    /// already states it.
    public static func withMeasure(_ size: ServingSize, locale: Locale = .current) -> String {
        let name = tidied(size.name)
        let measure: String
        if let grams = size.grams, grams > 0 {
            measure = "\(measureNumber(grams, locale: locale)) g"
        } else if let ml = size.milliliters, ml > 0 {
            measure = "\(measureNumber(ml, locale: locale)) ml"
        } else {
            return name
        }
        return name.contains(measure) ? name : "\(name) (\(measure))"
    }

    /// Units of weight, volume and length that start a measured portion.
    private static let measureWords: Set<String> = [
        "g", "kg", "ml", "l", "oz", "lb", "fl", "cup", "cups", "tbsp", "tablespoon", "tsp", "teaspoon",
        "pint", "quart", "gallon", "liter", "litre", "dash", "pinch", "cubic", "surface", "inch", "cm",
    ]

    /// Containers and whole dishes, which are often several portions.
    private static let sharedOrWholeWords: Set<String> = [
        "package", "pkg", "jar", "can", "container", "bottle", "box", "carton", "tub", "loaf", "pie", "cake",
        "pizza", "crust", "bird", "chicken", "turkey", "duck", "lobster", "roast", "whole", "recipe", "batch",
        "bunch", "head",
    ]

    // MARK: Parsing

    /// A tidied name split into its number, the words to count, and the
    /// rest: "1 medium fruit (7cm dia)" is 1, "medium fruit" and
    /// " (7cm dia)"; "¾ cup (175 g)" is ¾, "cup" and a stated 175 g.
    private struct Parsed {
        /// The name without a trailing bracketed weight or volume.
        var name: String
        /// The number the name starts with, or `nil` with none.
        var quantity: Double?
        var quantityIsFraction = false
        /// The words after the number, up to a comma, bracket or equals sign.
        var head = ""
        /// From that comma or bracket on, with its leading space.
        var rest = ""
        /// "(175 g)" at the end of the name, or CNF's "= 75 g".
        var statedMeasure: EntryAmount?

        init(_ tidied: String) {
            name = tidied
            stripStatedMeasure()
            var remainder = Substring(name)
            if let (value, isFraction, after) = Self.leadingQuantity(of: remainder) {
                quantity = value
                quantityIsFraction = isFraction
                remainder = after
            }
            let end = remainder.firstIndex { $0 == "," || $0 == "(" || $0 == "=" } ?? remainder.endIndex
            head = remainder[..<end].trimmingCharacters(in: .whitespaces)
            let tail = remainder[end...]
            rest = tail.isEmpty ? "" : (tail.first == "," ? "" : " ") + tail
        }

        /// The number and words before any bracket: "1 medium fruit".
        var leading: String {
            let end = name.firstIndex { $0 == "," || $0 == "(" || $0 == "=" } ?? name.endIndex
            return name[..<end].trimmingCharacters(in: .whitespaces)
        }

        /// What follows the counted words when there are several: the
        /// qualifier before any bracket or equals sign (", sliced"), since
        /// bracketed detail describes one of the size. `nil` when that
        /// qualifier has a number of its own ("1 sub, 6 inch"), which
        /// can't be multiplied.
        var restForSeveral: String? {
            let kept = rest.prefix { $0 != "(" && $0 != "=" }
            guard !kept.contains(where: \.isNumber) else { return nil }
            var text = String(kept)
            while text.last == " " { text.removeLast() }
            return text
        }

        var firstHeadWord: String? {
            head.split(separator: " ").first.map { $0.lowercased() }
        }

        /// The head when the size can be multiplied out and made plural:
        /// it has words, none with a digit ("1 serving 1 cup"), isn't a
        /// qualified measure ("355 ml can", "100 ml slices") and isn't an
        /// amount to prepare ("Makes 250 ml") or an add-in amount.
        var countableHead: String? {
            guard !head.isEmpty, !head.contains(where: \.isNumber) else { return nil }
            let words = head.split(separator: " ")
            if let first = firstHeadWord, ["g", "kg", "ml", "l", "oz", "lb", "fl"].contains(first) {
                // "250 ml", "1 oz" and "1 fl oz" multiply; "355 ml can" doesn't.
                let unitWords = first == "fl" ? 2 : 1
                guard words.count <= unitWords else { return nil }
            }
            if quantity == nil, name.hasPrefix("Makes ") || PortionText.isGuidelineAmount(name) { return nil }
            return head
        }

        /// Takes "(175 g)" or "= 75 g" off the end of the name.
        private mutating func stripStatedMeasure() {
            let open: String.Index
            let inner: Substring
            if name.hasSuffix(")"), let bracket = name.lastIndex(of: "(") {
                open = bracket
                inner = name[name.index(after: bracket)...].dropLast()
            } else if let equals = name.lastIndex(of: "=") {
                open = equals
                inner = name[name.index(after: equals)...]
            } else {
                return
            }
            let text = inner.trimmingCharacters(in: .whitespaces).lowercased()
            let number = text.prefix { $0.isNumber || $0 == "." }
            guard let value = Double(number), value > 0 else { return }
            let before = name[..<open].trimmingCharacters(in: .whitespaces)
            guard !before.isEmpty else { return }
            switch text.dropFirst(number.count).trimmingCharacters(in: .whitespaces) {
            case "g": statedMeasure = .grams(value)
            case "ml": statedMeasure = .milliliters(value)
            default: return
            }
            name = before
        }

        private static let fractions: [Character: Double] = [
            "½": 1.0 / 2, "⅓": 1.0 / 3, "⅔": 2.0 / 3, "¼": 1.0 / 4, "¾": 3.0 / 4,
            "⅛": 1.0 / 8, "⅜": 3.0 / 8, "⅝": 5.0 / 8, "⅞": 7.0 / 8,
        ]

        /// A number at the start, followed by a space or the end: "1",
        /// "0.5", "1/2", "1 1/2", "½" or "1½".
        private static func leadingQuantity(of text: Substring) -> (Double, Bool, Substring)? {
            var rest = text
            var value: Double?
            var isFraction = false
            let digits = rest.prefix { $0.isASCII && ($0.isNumber || $0 == ".") }
            if !digits.isEmpty {
                guard let whole = Double(digits) else { return nil }
                value = whole
                rest = rest.dropFirst(digits.count)
                if rest.first == "/" {
                    let denominator = rest.dropFirst().prefix { $0.isASCII && $0.isNumber }
                    guard let divisor = Double(denominator), divisor > 0 else { return nil }
                    value = whole / divisor
                    isFraction = true
                    rest = rest.dropFirst(denominator.count + 1)
                } else {
                    // "1 1/2" and "1 ½".
                    let afterSpace = rest.first == " " ? rest.dropFirst() : rest
                    let numerator = afterSpace.prefix { $0.isASCII && $0.isNumber }
                    let slashed = afterSpace.dropFirst(numerator.count)
                    if !numerator.isEmpty, slashed.first == "/", let top = Double(numerator) {
                        let denominator = slashed.dropFirst().prefix { $0.isASCII && $0.isNumber }
                        if let divisor = Double(denominator), divisor > 0 {
                            value = whole + top / divisor
                            isFraction = true
                            rest = slashed.dropFirst(denominator.count + 1)
                        }
                    } else if let glyph = afterSpace.first, let part = fractions[glyph] {
                        value = whole + part
                        isFraction = true
                        rest = afterSpace.dropFirst()
                    }
                }
            } else if let glyph = rest.first, let part = fractions[glyph] {
                value = part
                isFraction = true
                rest = rest.dropFirst()
            }
            guard let value, value > 0, rest.isEmpty || rest.first == " " else { return nil }
            return (value, isFraction, rest)
        }
    }

    // MARK: Plurals

    /// Words that read the same for one and several: unit symbols, and the
    /// adjectives sources use as sizes ("2 medium", "2 extra large").
    private static let invariantWords: Set<String> = [
        "g", "kg", "ml", "l", "oz", "lb", "tbsp", "tsp", "cm", "mm", "dia",
        "small", "medium", "large", "regular", "miniature", "mini", "jumbo", "thin", "thick", "whole", "each",
        "size", "sized", "shrimp", "long", "wide", "high",
    ]

    private static let irregularPlurals: [String: String] = [
        "loaf": "loaves", "leaf": "leaves", "half": "halves", "potato": "potatoes", "tomato": "tomatoes",
    ]

    /// Words that end the counted part of a phrase: "fruit without peel"
    /// counts fruits, "wedge of medium fruit" wedges.
    private static let prepositions: Set<String> = ["of", "with", "without", "in", "on", "per", "for", "from"]

    /// Volume words that are counted themselves when more words follow:
    /// "cup mini chips" is "cups mini chips".
    private static let volumeWords: Set<String> = ["cup", "tablespoon", "teaspoon", "pint", "quart", "gallon", "liter", "litre"]

    /// `phrase` made plural for more than one: "slice" to "slices", "medium
    /// fruit" to "medium fruits", "sandwich" to "sandwiches", "patty" to
    /// "patties", "slice or ring" to "slices or rings", "fruit without
    /// peel" to "fruits without peel". A word that is already plural
    /// ("slices"), a symbol, a size adjective ("2 medium") or a trailing
    /// brand name is left alone. English only.
    static func pluralized(_ phrase: String, for quantity: Double) -> String {
        guard quantity > 1 else { return phrase }
        var words = phrase.split(separator: " ").map(String.init)
        guard !words.isEmpty else { return phrase }
        let end = words.indices.dropFirst().first { prepositions.contains(words[$0].lowercased()) } ?? words.endIndex
        let last = end - 1
        if last > 0, volumeWords.contains(words[0].lowercased()) {
            words[0] = plural(of: words[0])
        } else if last == 0 || words[last].first?.isUppercase != true {
            words[last] = plural(of: words[last])
            if let or = words[..<last].lastIndex(where: { $0.lowercased() == "or" }), or > 0 {
                words[or - 1] = plural(of: words[or - 1])
            }
        }
        return words.joined(separator: " ")
    }

    /// The plural of one word, or of each side of a slash ("piece/slice").
    private static func plural(of word: String) -> String {
        guard !word.contains("/") else {
            return word.split(separator: "/", omittingEmptySubsequences: false).map { plural(of: String($0)) }.joined(separator: "/")
        }
        let lowered = word.lowercased()
        guard let last = lowered.last, last.isASCII, last.isLetter, !invariantWords.contains(lowered), !lowered.hasSuffix("fish") else {
            return word
        }
        // "NFS" and other abbreviations.
        if word.count > 1, word == word.uppercased() { return word }
        if let irregular = irregularPlurals[lowered] { return word.first?.isUppercase == true ? irregular.capitalized : irregular }
        if ["ss", "ch", "sh", "x", "z"].contains(where: lowered.hasSuffix) { return word + "es" }
        if last == "s" { return word }
        if last == "y", lowered.count > 1, !"aeiou".contains(lowered[lowered.index(lowered.endIndex, offsetBy: -2)]) {
            return word.dropLast() + "ies"
        }
        return word + "s"
    }

    // MARK: Numbers

    private static let fractionGlyphs: [(Double, String)] = [
        (1.0 / 8, "⅛"), (1.0 / 4, "¼"), (1.0 / 3, "⅓"), (3.0 / 8, "⅜"), (1.0 / 2, "½"), (5.0 / 8, "⅝"), (2.0 / 3, "⅔"),
        (3.0 / 4, "¾"), (7.0 / 8, "⅞"),
    ]

    /// A number of a size: "2", "1.5", or "1½" when the name wrote its own
    /// number as a fraction. `nil` when such a total isn't a whole number
    /// or a common fraction: a rounded decimal ("0.06 pizza") would
    /// misstate it.
    private static func quantityText(_ value: Double, asFraction: Bool, locale: Locale) -> String? {
        guard value > 0 else { return nil }
        guard asFraction else { return decimal(value, locale: locale) }
        let whole = value.rounded(.down)
        let part = value - whole
        if part < 0.004 { return whole > 0 ? decimal(whole, locale: locale) : nil }
        if part > 0.996 { return decimal(whole + 1, locale: locale) }
        guard let glyph = fractionGlyphs.first(where: { abs($0.0 - part) < 0.004 })?.1 else { return nil }
        return whole == 0 ? glyph : decimal(whole, locale: locale) + glyph
    }

    /// To the two decimals shown, so the plural agrees with the number.
    private static func rounded(_ value: Double) -> Double {
        (value * 100).rounded() / 100
    }

    private static func decimal(_ value: Double, locale: Locale) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).locale(locale))
    }

    /// A weight or volume: whole from 10 up, to one decimal below.
    private static func measureNumber(_ value: Double, locale: Locale) -> String {
        value.formatted(.number.precision(.fractionLength(value >= 10 ? 0...0 : 0...1)).locale(locale))
    }
}

extension ReferenceFood {
    /// One item of the food as people eat it, for showing its energy in
    /// lists ("1 medium fruit", 182 g): the first portion that is a single
    /// counted thing with a weight, preferring a medium or regular one.
    /// `nil` when the source has only measures (cups, millilitres, ounces).
    public var naturalPortion: ServingSize? {
        let natural = portions.filter { ($0.grams ?? 0) > 0 && PortionText.isNaturalPortion($0.name) }
        let usual = natural.first { size in
            let words = Set(size.name.lowercased().split { !$0.isLetter }.map(String.init))
            return words.contains("medium") || words.contains("regular")
        }
        return usual ?? natural.first
    }

    /// The energy in `portion` of the food, from its per-100 g value, or
    /// `nil` when the source doesn't state energy or the portion has no
    /// weight.
    public func kilocalories(in portion: ServingSize) -> Double? {
        guard let energy = nutrients[.energy], let grams = portion.grams, grams > 0 else { return nil }
        return energy * grams / 100
    }
}

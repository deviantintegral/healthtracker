import Foundation

/// Parses a spoken item that states its own energy ("2 slices of pizza at
/// 260 calories each", "a coffee, 90 calories", "300 calories") into a quick
/// calories entry. An item with no stand-alone energy phrase isn't one and
/// goes to `SpokenFoodMatcher` unchanged. Like the matcher, it never guesses:
/// more than one serving with no "each" or "total" is `unclear`, to ask.
public enum SpokenQuickCalories {
    /// What the stated energy covers.
    public enum Basis: Hashable, Sendable {
        case perServing
        case total
        /// More than one serving and no marker.
        case unclear
    }

    public struct Parsed: Hashable, Sendable {
        /// Capitalised on its first letter; `nil` when none was said.
        public var name: String?
        public var servings: Double
        /// "slice" in "2 slices of pizza"; "serving" when none was said.
        public var servingName: String
        /// The energy as spoken (per serving or in total, see `basis`),
        /// converted to kilocalories.
        public var energyKilocalories: Double
        public var basis: Basis

        public init(name: String?, servings: Double, servingName: String, energyKilocalories: Double, basis: Basis) {
            self.name = name
            self.servings = servings
            self.servingName = servingName
            self.energyKilocalories = energyKilocalories
            self.basis = basis
        }

        /// The entry for `basis` (default: the one heard). A total is divided
        /// by the servings. `nil` while the basis is `unclear`. The result
        /// isn't checked: use `QuickCalories.isValid`.
        public func quickCalories(resolving basis: Basis? = nil) -> QuickCalories? {
            let energy: Double
            switch basis ?? self.basis {
            case .perServing: energy = energyKilocalories
            case .total: energy = servings > 0 ? energyKilocalories / servings : energyKilocalories
            case .unclear: return nil
            }
            return QuickCalories(name: name, energyKilocalories: energy, servings: servings, servingName: servingName)
        }
    }

    private static let kilocalorieWords: Set<String> = ["calorie", "calory", "cal", "kcal", "kilocalorie", "kilocalory"]
    private static let kilojouleWords: Set<String> = ["kilojoule", "kj"]
    /// Weights and volumes: a spoken amount in one of them is the whole
    /// amount eaten, never a count of servings.
    private static let measuredUnits: Set<String> = Set(SpokenText.measures.keys).union(["oz", "lb", "pound"])
    private static let joiners: Set<String> = ["at", "for", "with", "of", "and", "is", "was", "that", "it"]

    public static func parse(_ item: String) -> Parsed? {
        let tokens = tokenize(item)
        let words = tokens.map(\.word)

        // The energy phrase: a number and an energy word with nothing but
        // markers after it. "100 calorie pack" has more name after it.
        guard let index = words.indices.first(where: { $0 > 0 && energyKilocalories(words[$0]) != nil && SpokenText.number(words[$0 - 1]) != nil }),
              let factor = energyKilocalories(words[index]),
              let value = SpokenText.number(words[index - 1])
        else { return nil }
        var basis: Basis?
        var saidPer = false
        var tail = Array(words[(index + 1)...])
        while let first = tail.first {
            switch first {
            case "each", "apiece": basis = .perServing
            case "total", "altogether": basis = .total
            case "in" where tail.dropFirst().first == "total": basis = .total; tail.removeFirst()
            case "per" where tail.count > 1: basis = .perServing; saidPer = true; tail.removeAll()
            default: return nil
            }
            if !tail.isEmpty { tail.removeFirst() }
        }

        var head = Array(tokens[..<(index - 1)])
        while let last = head.last?.word, joiners.contains(last) || last == "a" || last == "an" || last == "the" {
            if last == "at", basis == nil { basis = .perServing }
            head.removeLast()
        }
        if head.last?.word == "total" {
            basis = basis ?? .total
            head.removeLast()
            while let last = head.last?.word, joiners.contains(last) || last == "a" || last == "in" { head.removeLast() }
        }

        let (quantity, rest) = SpokenText.leadingQuantity(head.map(\.word))
        var servings = quantity ?? 1
        let restTokens = Array(head.suffix(rest.count))
        var servingName = QuickCalories.defaultServingName
        var nameTokens = restTokens
        if quantity != nil, let unit = restTokens.first, measuredUnits.contains(SpokenText.canonicalUnit(unit.word)) {
            // "100 g of rice at 130 calories": a weight or volume isn't a
            // count of servings, so the energy is for the whole amount. With
            // "per 100 g" it's for some other amount, which isn't worked
            // out: the item goes to the matcher instead.
            guard !saidPer else { return nil }
            servings = 1
            basis = .perServing
            nameTokens = Array(restTokens.dropFirst())
            if nameTokens.first?.word == "of" { nameTokens.removeFirst() }
        } else if quantity != nil, let of = restTokens.firstIndex(where: { $0.word == "of" }), of > 0 {
            servingName = restTokens[..<of].map(\.word).joined(separator: " ")
            nameTokens = Array(restTokens[(of + 1)...])
        }
        while let first = nameTokens.first, SpokenText.articles.contains(first.word) { nameTokens.removeFirst() }
        while let last = nameTokens.last, joiners.contains(last.word) { nameTokens.removeLast() }

        let name = nameTokens.filter(\.isFirstOfRaw).map(\.raw).joined(separator: " ")

        return Parsed(
            name: name.isEmpty ? nil : name.prefix(1).uppercased() + name.dropFirst(),
            servings: servings,
            servingName: servingName,
            energyKilocalories: value * factor,
            basis: basis ?? (servings == 1 ? .perServing : .unclear)
        )
    }

    // MARK: - Tokens

    private struct Token {
        var word: String
        /// The word as spoken, with its case and plural.
        var raw: String
        var isFirstOfRaw: Bool
    }

    /// Normalised words, each remembering the chunk it came from so the
    /// name keeps what was said ("Tacos", "KFC burger").
    private static func tokenize(_ item: String) -> [Token] {
        let joined = item.replacingOccurrences(of: #"(?<=\d),(?=\d{3})"#, with: "", options: .regularExpression)
        var tokens: [Token] = []
        for chunk in joined.split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == ";" }) {
            let raw = chunk.trimmingCharacters(in: CharacterSet.punctuationCharacters.subtracting(CharacterSet(charactersIn: "'’")))
            for (offset, word) in SpokenText.words(String(chunk)).enumerated() {
                tokens.append(Token(word: word, raw: raw, isFirstOfRaw: offset == 0))
            }
        }
        return tokens
    }

    /// Kilocalories per one of the spoken energy unit, or `nil` for a word
    /// that isn't one.
    private static func energyKilocalories(_ word: String) -> Double? {
        if kilocalorieWords.contains(word) { return 1 }
        if kilojouleWords.contains(word) { return 1 / EnergyUnit.kilojoulesPerKilocalorie }
        return nil
    }
}

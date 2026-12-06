import Foundation

// Matches what someone said to Siri ("a medium apple", "two slices of
// toast") against their Foods. The rule is deliberately cautious: only an
// exact name match with one winner is ever logged without asking, and an
// amount that fits none of the food's servings or its basis is asked for,
// never guessed.

/// A Food as the spoken matcher sees it.
public struct SpokenFoodCandidate<ID: Hashable & Sendable>: Hashable, Sendable {
    public var id: ID
    public var name: String
    public var brand: String?
    public var basis: LabelBasis
    public var servingSizes: [ServingSize]
    public var isFavorite: Bool
    public var lastLoggedAt: Date?
    public var lastAmount: EntryAmount?

    public init(
        id: ID,
        name: String,
        brand: String?,
        basis: LabelBasis,
        servingSizes: [ServingSize],
        isFavorite: Bool,
        lastLoggedAt: Date?,
        lastAmount: EntryAmount?
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.basis = basis
        self.servingSizes = servingSizes
        self.isFavorite = isFavorite
        self.lastLoggedAt = lastLoggedAt
        self.lastAmount = lastAmount
    }
}

public enum SpokenFoodMatch<ID: Hashable & Sendable>: Hashable, Sendable {
    /// One food, certain, with the amount to log.
    case single(ID, EntryAmount)
    /// One food, certain, but the amount must be asked for. The servings
    /// are `ServingScaler.allServings` for the food.
    case needsAmount(ID, [ServingSize])
    /// Candidates to choose from, best first, at most `maxCandidates`.
    case several([ID])
    case none
}

public enum SpokenFoodMatcher {
    public static let maxCandidates = 5

    public static func match<ID>(food: String, amount: String?, candidates: [SpokenFoodCandidate<ID>]) -> SpokenFoodMatch<ID> {
        let phrase = SpokenText.dropLeadingArticles(SpokenText.words(food))
        let scored = candidates.enumerated().map { Scored(candidate: $0.element, index: $0.offset, tier: tier(phrase, $0.element)) }
        let best = scored.map(\.tier).max() ?? 0

        if best > 0 {
            let winners = sortedTies(scored.filter { $0.tier == best })
            if best == Tier.exact, winners.count == 1 {
                return resolve(winners[0].candidate, spokenAmount: amount)
            }
            return .several(winners.prefix(maxCandidates).map(\.candidate.id))
        }

        guard amount == nil else { return .none }
        return split(SpokenText.words(food), candidates: candidates)
    }

    /// Candidates ranked for a free-text search (entity string query): every
    /// tier, best first, ties by favourite then recency then name.
    public static func ranked<ID>(_ phrase: String, candidates: [SpokenFoodCandidate<ID>]) -> [SpokenFoodCandidate<ID>] {
        let words = SpokenText.dropLeadingArticles(SpokenText.words(phrase))
        let scored = candidates.enumerated()
            .map { Scored(candidate: $0.element, index: $0.offset, tier: tier(words, $0.element)) }
            .filter { $0.tier > 0 }
        return scored.sorted { $0.tier != $1.tier ? $0.tier > $1.tier : breaksTie($0, $1) }.map(\.candidate)
    }

    /// Resolves a spoken amount for one food; nil when it fits nothing (or
    /// nothing was said and there is no default).
    public static func amount(_ spoken: String?, basis: LabelBasis, servingSizes: [ServingSize], lastAmount: EntryAmount?) -> EntryAmount? {
        let servings = ServingScaler.allServings(basis: basis, servings: servingSizes)
        let words = SpokenText.words(spoken ?? "")
        guard !words.isEmpty else {
            if let last = AmountPrefill.initialAmount(lastAmount: lastAmount, basis: basis, servingSizes: servingSizes) {
                return last
            }
            return servings.first.map { .servings(1, servingName: $0.name) }
        }

        let (parsed, rest) = SpokenText.leadingQuantity(words)
        let quantity = parsed ?? 1
        guard quantity > 0 else { return nil }
        let unit = rest.map(SpokenText.canonicalUnit)

        let candidate: EntryAmount?
        if unit.isEmpty {
            // "two": that many of the label's own serving.
            candidate = servings.first.map { .servings(quantity, servingName: $0.name) }
        } else if unit.count == 1, let measure = SpokenText.measures[unit[0]] {
            candidate = measure(quantity)
        } else if let serving = matchingServing(unit, in: servings) {
            candidate = .servings(quantity / serving.quantity, servingName: serving.serving.name)
        } else if unit == ["serving"] || unit == ["portion"], let first = servings.first {
            candidate = .servings(quantity, servingName: first.name)
        } else {
            candidate = nil
        }

        guard let candidate, ServingScaler.canScale(candidate, basis: basis, servings: servingSizes) else { return nil }
        return candidate
    }

    /// The amount words in a spoken item once the user has picked which
    /// food it meant: the words before the first word of the food's name or
    /// brand, without a trailing "of" ("two slices of toast" → "two slice").
    /// `nil` when the item starts with the food.
    public static func amountPhrase<ID>(in item: String, for candidate: SpokenFoodCandidate<ID>) -> String? {
        let foodWords = Set(nameWords(candidate) + brandWords(candidate))
        var words = Array(SpokenText.words(item).prefix { !foodWords.contains($0) })
        if words.last == "of" { words.removeLast() }
        return words.isEmpty ? nil : words.joined(separator: " ")
    }

    /// A spoken change to a logged amount ("make it two", "150 grams").
    /// A bare number keeps the current unit: "two" after "1 × 1 slice" is
    /// two slices, and "200" after "150 g" is 200 g. Anything else is
    /// resolved like a new amount. `nil` when it fits nothing.
    public static func changedAmount(_ spoken: String, current: EntryAmount, basis: LabelBasis, servingSizes: [ServingSize]) -> EntryAmount? {
        let words = SpokenText.words(spoken)
        let (parsed, rest) = SpokenText.leadingQuantity(words)
        guard let quantity = parsed, rest.isEmpty else {
            return words.isEmpty ? nil : amount(spoken, basis: basis, servingSizes: servingSizes, lastAmount: nil)
        }
        guard quantity > 0 else { return nil }
        let candidate: EntryAmount = switch current {
        case .servings(_, let name): .servings(quantity, servingName: name)
        case .grams: .grams(quantity)
        case .milliliters: .milliliters(quantity)
        }
        return ServingScaler.canScale(candidate, basis: basis, servings: servingSizes) ? candidate : nil
    }

    // MARK: - Matching

    private enum Tier {
        static let exact = 3
        static let prefix = 2
        static let word = 1
    }

    private struct Scored<ID: Hashable & Sendable> {
        var candidate: SpokenFoodCandidate<ID>
        var index: Int
        var tier: Int
    }

    private static func tier<ID>(_ phrase: [String], _ candidate: SpokenFoodCandidate<ID>) -> Int {
        guard !phrase.isEmpty else { return 0 }
        let name = nameWords(candidate)
        let brand = brandWords(candidate)
        if phrase == name || (!brand.isEmpty && (phrase == name + brand || phrase == brand + name)) {
            return Tier.exact
        }
        if name.starts(with: phrase) {
            return Tier.prefix
        }
        let all = Set(name + brand)
        if phrase.allSatisfy(all.contains) {
            return Tier.word
        }
        return 0
    }

    /// Orders matches of equal strength: favourites, then most recently
    /// logged, then name, then input order.
    private static func sortedTies<ID>(_ scored: [Scored<ID>]) -> [Scored<ID>] {
        scored.sorted(by: breaksTie)
    }

    private static func breaksTie<ID>(_ a: Scored<ID>, _ b: Scored<ID>) -> Bool {
        if a.candidate.isFavorite != b.candidate.isFavorite { return a.candidate.isFavorite }
        let aDate = a.candidate.lastLoggedAt ?? .distantPast
        let bDate = b.candidate.lastLoggedAt ?? .distantPast
        if aDate != bDate { return aDate > bDate }
        let aName = nameWords(a.candidate).joined(separator: " ")
        let bName = nameWords(b.candidate).joined(separator: " ")
        if aName != bName { return aName < bName }
        return a.index < b.index
    }

    private static func resolve<ID>(_ candidate: SpokenFoodCandidate<ID>, spokenAmount: String?) -> SpokenFoodMatch<ID> {
        if let amount = amount(spokenAmount, basis: candidate.basis, servingSizes: candidate.servingSizes, lastAmount: candidate.lastAmount) {
            return .single(candidate.id, amount)
        }
        return .needsAmount(candidate.id, ServingScaler.allServings(basis: candidate.basis, servings: candidate.servingSizes))
    }

    /// "two slices of toast": a food whose name ends the phrase, with an
    /// amount before it. The leading words count as an amount only if they
    /// start with a quantity or name one of the food's servings, so "apple
    /// pie" isn't read as an "apple" of Pie.
    private static func split<ID>(_ phrase: [String], candidates: [SpokenFoodCandidate<ID>]) -> SpokenFoodMatch<ID> {
        var splits: [(scored: Scored<ID>, amount: String, length: Int)] = []
        for (index, candidate) in candidates.enumerated() {
            let name = nameWords(candidate)
            let brand = brandWords(candidate)
            var endings = [name]
            if !brand.isEmpty { endings += [name + brand, brand + name] }
            let longest = endings
                .filter { !$0.isEmpty && $0.count < phrase.count && phrase.suffix($0.count).elementsEqual($0) }
                .map(\.count)
                .max()
            guard let longest else { continue }
            var amountWords = Array(phrase.dropLast(longest))
            if amountWords.last == "of" { amountWords.removeLast() }
            guard !amountWords.isEmpty else { continue }
            let spoken = amountWords.joined(separator: " ")
            let leading = SpokenText.leadingQuantity(amountWords)
            // "two eggs and toast" isn't an amount of toast: a second food
            // left in the amount would be dropped without a word.
            guard !leading.rest.contains("and") else { continue }
            let saysQuantity = leading.quantity != nil
            let namesServing = amount(spoken, basis: candidate.basis, servingSizes: candidate.servingSizes, lastAmount: nil) != nil
            guard saysQuantity || namesServing else { continue }
            splits.append((Scored(candidate: candidate, index: index, tier: Tier.exact), spoken, longest))
        }

        if splits.count == 1 {
            return resolve(splits[0].scored.candidate, spokenAmount: splits[0].amount)
        }
        guard !splits.isEmpty else { return .none }
        // Longer food names matched more of what was said.
        let ranked = splits.sorted { $0.length != $1.length ? $0.length > $1.length : breaksTie($0.scored, $1.scored) }
        return .several(ranked.prefix(maxCandidates).map(\.scored.candidate.id))
    }

    private static func nameWords<ID>(_ candidate: SpokenFoodCandidate<ID>) -> [String] {
        SpokenText.dropLeadingArticles(SpokenText.words(candidate.name))
    }

    private static func brandWords<ID>(_ candidate: SpokenFoodCandidate<ID>) -> [String] {
        SpokenText.dropLeadingArticles(SpokenText.words(candidate.brand ?? ""))
    }

    // MARK: - Servings

    /// The serving whose words contain every spoken unit word, preferring
    /// one whose words are exactly those, with its own leading quantity
    /// ("½ cup" is 0.5).
    static func matchingServing(_ unit: [String], in servings: [ServingSize]) -> (serving: ServingSize, quantity: Double)? {
        let parsed = servings.map { serving -> (ServingSize, Double, [String]) in
            let (quantity, rest) = SpokenText.leadingQuantity(SpokenText.words(withoutParentheses(serving.name)))
            return (serving, quantity ?? 1, rest.map(SpokenText.canonicalUnit))
        }
        let unitSet = Set(unit)
        let matches = parsed.filter { $0.1 > 0 && !$0.2.isEmpty && unitSet.isSubset(of: Set($0.2)) }
        guard let best = matches.first(where: { Set($0.2) == unitSet }) ?? matches.first else { return nil }
        return (best.0, best.1)
    }

    static func withoutParentheses(_ name: String) -> String {
        name.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
    }
}

/// Normalisation shared by food names, brands, serving names and what was
/// said.
enum SpokenText {
    static let articles: Set<String> = ["a", "an", "the", "some", "my"]

    /// Unicode vulgar fractions as decimals. Shared with the recipe
    /// ingredient line parser.
    static let fractions: [Character: String] = [
        "½": "0.5", "¼": "0.25", "¾": "0.75", "⅓": "0.333333", "⅔": "0.666667",
        "⅛": "0.125", "⅜": "0.375", "⅝": "0.625", "⅞": "0.875", "⅕": "0.2", "⅙": "0.166667",
    ]

    private static let numberWords: [String: Double] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6,
        "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12,
    ]

    private static let synonyms: [String: String] = [
        "tablespoon": "tbsp", "tb": "tbsp", "tbl": "tbsp",
        "teaspoon": "tsp",
        "ounce": "oz",
        "piece": "pc",
        // Recipes are logged by the serving ("a portion of chili").
        "portion": "serving",
    ]

    /// Units measured rather than counted, by their singular spoken form.
    static let measures: [String: @Sendable (Double) -> EntryAmount] = [
        "g": { .grams($0) }, "gram": { .grams($0) }, "gramme": { .grams($0) },
        "kg": { .grams($0 * 1000) }, "kilogram": { .grams($0 * 1000) },
        "ml": { .milliliters($0) }, "millilitre": { .milliliters($0) }, "milliliter": { .milliliters($0) },
        "l": { .milliliters($0 * 1000) }, "litre": { .milliliters($0 * 1000) }, "liter": { .milliliters($0 * 1000) },
    ]

    /// Lowercased, accent-free, singular words. Punctuation separates words,
    /// apostrophes are dropped ("dempster's" is "dempsters", then
    /// "dempster"), decimal points and fraction slashes between digits are
    /// kept, and digits are split from letters ("150g").
    static func words(_ text: String) -> [String] {
        var expanded = ""
        for character in text {
            if let fraction = fractions[character] {
                expanded += " \(fraction) "
            } else {
                expanded.append(character)
            }
        }
        let folded = expanded.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
        let characters = Array(folded)

        var words: [String] = []
        var current = ""
        func flush() {
            if !current.isEmpty { words.append(current) }
            current = ""
        }
        for (i, character) in characters.enumerated() {
            if character == "'" || character == "’" { continue }
            if character == "." || character == "/" {
                let before = i > 0 && characters[i - 1].isNumber
                let after = i + 1 < characters.count && characters[i + 1].isNumber
                if before && after { current.append(character) } else { flush() }
                continue
            }
            guard character.isLetter || character.isNumber else {
                flush()
                continue
            }
            if let last = current.last, last.isNumber != character.isNumber, last != ".", last != "/" {
                flush()
            }
            current.append(character)
        }
        flush()
        return words.map(singular)
    }

    static func dropLeadingArticles(_ words: [String]) -> [String] {
        Array(words.drop(while: articles.contains))
    }

    static func singular(_ word: String) -> String {
        guard word.count > 2, word.last == "s", word.first?.isLetter == true else { return word }
        if word.hasSuffix("ies") { return String(word.dropLast(3)) + "y" }
        if word.hasSuffix("oes") { return String(word.dropLast(2)) }
        if ["ches", "shes", "xes", "sses"].contains(where: word.hasSuffix) { return String(word.dropLast(2)) }
        if word.hasSuffix("ss") { return word }
        return String(word.dropLast())
    }

    static func canonicalUnit(_ word: String) -> String {
        synonyms[word] ?? word
    }

    /// A leading spoken quantity ("2", "1.5", "½", "two", "a", "half a",
    /// "one and a half", "a quarter of a") and the words after it.
    static func leadingQuantity(_ words: [String]) -> (quantity: Double?, rest: [String]) {
        var rest = words[...]
        var quantity: Double?

        func take(_ word: String) -> Bool {
            guard rest.first == word else { return false }
            rest.removeFirst()
            return true
        }
        func takeArticle() -> Bool { take("a") || take("an") }

        if take("half") {
            quantity = 0.5
        } else if take("quarter") {
            quantity = 0.25
        } else if let first = rest.first, let value = number(first) {
            rest.removeFirst()
            quantity = value
            if take("half") {
                quantity = value * 0.5
            } else if take("quarter") {
                quantity = value * 0.25
            } else if rest.starts(with: ["and", "a", "half"]) {
                rest.removeFirst(3)
                quantity = value + 0.5
            } else if value == value.rounded(), let next = rest.first, let fraction = number(next), fraction > 0, fraction < 1 {
                rest.removeFirst()
                quantity = value + fraction
            }
        } else if takeArticle() {
            quantity = 1
            if take("half") {
                quantity = 0.5
            } else if take("quarter") {
                quantity = 0.25
            }
        }

        if quantity != nil {
            _ = take("of")
            _ = takeArticle()
        }
        return (quantity, Array(rest))
    }

    /// A number word ("two"), digits ("1.5") or a fraction ("1/2").
    static func number(_ word: String) -> Double? {
        if let value = numberWords[word] { return value }
        if word.contains("/") {
            let parts = word.split(separator: "/")
            guard parts.count == 2, let n = Double(parts[0]), let d = Double(parts[1]), d > 0 else { return nil }
            return n / d
        }
        guard word.first?.isNumber == true else { return nil }
        return Double(word)
    }
}

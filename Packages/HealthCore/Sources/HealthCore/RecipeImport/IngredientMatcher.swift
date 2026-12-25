import Foundation

// Matches an imported recipe's ingredient lines against the user's Foods
// and the bundled reference foods. Like Siri's matcher it is deliberately
// cautious: a line is filled in only when one food is the single best
// exact match and the line's amount resolves against that food's basis,
// serving sizes or portions. Everything else is left for the user, with
// the line's food words as the picker's starting search.

/// A food an ingredient line may match.
public struct IngredientCandidate<ID: Hashable & Sendable>: Hashable, Sendable {
    public var id: ID
    public var name: String
    public var brand: String?
    public var basis: LabelBasis
    public var servingSizes: [ServingSize]
    /// 0 for the user's own Foods (including their copies of reference
    /// foods); reference foods by their source's rank for the region,
    /// from 1. Lower ranks win.
    public var rank: Int
    /// Reference foods match on their name's first comma segment ("Butter"
    /// for "Butter, salted"), the user's Foods on the whole name.
    public var isReference: Bool

    public init(id: ID, name: String, brand: String? = nil, basis: LabelBasis, servingSizes: [ServingSize], rank: Int, isReference: Bool) {
        self.id = id
        self.name = name
        self.brand = brand
        self.basis = basis
        self.servingSizes = servingSizes
        self.rank = rank
        self.isReference = isReference
    }
}

public enum IngredientMatch<ID: Hashable & Sendable>: Hashable, Sendable {
    /// One food, with the amount the line gives.
    case resolved(ID, EntryAmount)
    /// The user chooses the food (and perhaps the amount).
    case unresolved
}

/// The food a line the matcher left for the user is most likely about, for
/// a one-tap button. Never applied without the user's tap.
public struct IngredientSuggestion<ID: Hashable & Sendable>: Hashable, Sendable {
    public var id: ID
    /// The line's amount, or `nil` when it has none or it doesn't fit the
    /// food: the user then enters it.
    public var amount: EntryAmount?

    public init(id: ID, amount: EntryAmount?) {
        self.id = id
        self.amount = amount
    }
}

public enum IngredientMatcher {
    /// Words that describe how much or how an ingredient is prepared, not
    /// which food it is. They are dropped when the whole phrase matches no
    /// food ("2 large eggs" matches "Egg").
    static let descriptors: Set<String> = [
        "large", "medium", "small", "extra", "fresh", "freshly", "chopped", "minced", "diced", "sliced",
        "grated", "shredded", "finely", "roughly", "coarsely", "thinly", "melted", "softened", "beaten",
        "peeled", "crushed", "packed", "heaping", "heaped", "level", "sifted", "cold", "warm", "room",
        "temperature", "about", "approximately", "optional", "divided",
    ]

    /// - Parameters:
    ///   - isUncertain: the model was unsure of the line. Such lines are
    ///     never resolved.
    ///   - candidates: the user's Foods and the reference foods a search
    ///     for `searchQuery(for:)` found.
    public static func match<ID>(_ line: ParsedIngredientLine, isUncertain: Bool, candidates: [IngredientCandidate<ID>]) -> IngredientMatch<ID> {
        guard !isUncertain, line.quantity != nil else { return .unresolved }
        let phrase = phraseWords(line.food)
        guard !phrase.isEmpty else { return .unresolved }

        var exact = candidates.filter { isExact(phrase, $0) }
        if exact.isEmpty {
            let stripped = foodWords(phrase)
            if stripped != phrase {
                exact = candidates.filter { isExact(stripped, $0) }
            }
        }
        guard let bestRank = exact.map(\.rank).min() else { return .unresolved }
        let best = exact.filter { $0.rank == bestRank }
        guard best.count == 1, let food = best.first,
              let amount = amount(for: line, basis: food.basis, servingSizes: food.servingSizes)
        else { return .unresolved }
        return .resolved(food.id, amount)
    }

    /// The best candidate for a line `match` left unresolved, or `nil` when
    /// no candidate's name has all of the line's food words. Exact names
    /// come first (as written, then without descriptors), then names that
    /// contain the food words ("Garlic powder" for "garlic"). Among equals
    /// the lower rank wins, then the candidates' own order.
    ///
    /// Unlike in `match`, the user's own "Lentils, cooked" is an exact name
    /// for "lentils", as a reference food's is: otherwise "Lentils, flour"
    /// from the reference foods would come before it.
    ///
    /// - Parameter candidates: as for `match`.
    public static func suggestion<ID>(for line: ParsedIngredientLine, candidates: [IngredientCandidate<ID>]) -> IngredientSuggestion<ID>? {
        let phrase = phraseWords(line.food)
        guard !phrase.isEmpty else { return nil }
        let stripped = foodWords(phrase)

        func tier(_ candidate: IngredientCandidate<ID>) -> Int? {
            var candidate = candidate
            for (order, words) in [phrase, stripped].enumerated() {
                candidate.isReference = false
                if isExact(words, candidate) { return order }
                candidate.isReference = true
                if isExact(words, candidate) { return order }
            }
            return Set(stripped).isSubset(of: phraseWords(candidate.name)) ? 2 : nil
        }
        let best = candidates.enumerated()
            .compactMap { index, candidate in tier(candidate).map { (order: ($0, candidate.rank, index), candidate: candidate) } }
            .min { $0.order < $1.order }?.candidate
        return best.map { food in
            IngredientSuggestion(id: food.id, amount: amount(for: line, basis: food.basis, servingSizes: food.servingSizes))
        }
    }

    /// Whether a line says nothing measurable ("Salt and pepper, to taste",
    /// "Oil for frying"), so an import keeps it in the method instead of
    /// asking for its food.
    ///
    /// Only when that is certain. A line that has an amount the parser
    /// didn't read ("Juice of a lemon", "Butter, 100 g", "Half an onion",
    /// "Small onion, diced", "Scant cup sugar") still needs a food: moving
    /// it would leave its nutrition out of the recipe. So a word that may
    /// be an amount, anywhere in the line, keeps it in the ingredients.
    public static func hasNoAmount(_ line: ParsedIngredientLine) -> Bool {
        guard line.quantity == nil else { return false }
        return !SpokenText.words(line.text).contains { word in
            amountWords.contains(word) || word.contains(where: \.isNumber)
                || SpokenText.number(word) != nil || IngredientUnit.canonical(word) != nil
        }
    }

    /// Words that count or size something without a number or a unit.
    private static let amountWords: Set<String> = [
        "a", "an", "half", "third", "quarter", "dozen", "couple", "few", "several", "small", "medium", "large",
    ]

    /// The line's amount for one food, or `nil` when it doesn't fit: grams
    /// and ounces against a weight, millilitres and spoons against a
    /// volume or a named or millilitre portion ("1 cup", "250 ml"), counted
    /// units against a serving with that word ("1 clove"), and a bare count
    /// against a per-serving label's own serving. Volumes are never turned
    /// into weights with a guessed density.
    public static func amount(for line: ParsedIngredientLine, basis: LabelBasis, servingSizes: [ServingSize]) -> EntryAmount? {
        guard let quantity = line.quantity, quantity > 0 else { return nil }
        func fits(_ amount: EntryAmount) -> EntryAmount? {
            ServingScaler.canScale(amount, basis: basis, servings: servingSizes) ? amount : nil
        }
        let servings = ServingScaler.allServings(basis: basis, servings: servingSizes)

        guard let unit = line.unit else {
            // A bare count ("3 bananas") is a count of the food's serving
            // only when that serving is counted too ("1 medium", "2
            // cookies"), never a weight or volume ("100 g").
            guard case .serving(let base) = basis else { return nil }
            let (baseQuantity, baseWords) = SpokenText.leadingQuantity(SpokenText.words(SpokenFoodMatcher.withoutParentheses(base.name)))
            let measured = baseWords.contains { word in
                IngredientUnit.canonical(word).map { IngredientUnit.weights[$0] != nil || IngredientUnit.volumes[$0] != nil } ?? false
            }
            guard !measured else { return nil }
            let perServing = baseQuantity.flatMap { $0 > 0 ? $0 : nil } ?? 1
            return fits(.servings(quantity / perServing, servingName: base.name))
        }
        let grams = IngredientUnit.weights[unit].map { $0 * quantity }
        let milliliters = IngredientUnit.volumes[unit].map { $0 * quantity }
        // Metric amounts stay as written ("200 g", not "20 × 10 g").
        if IngredientUnit.isMetric(unit) {
            if let grams, let amount = fits(.grams(grams)) { return amount }
            if let milliliters, let amount = fits(.milliliters(milliliters)) { return amount }
        }
        // A serving named with the unit, such as "1 cup" or "2 cloves".
        if let named = SpokenFoodMatcher.matchingServing([unit], in: servings),
           let amount = fits(.servings(quantity / named.quantity, servingName: named.serving.name)) {
            return amount
        }
        if let grams {
            return fits(.grams(grams))
        }
        if let milliliters {
            if let amount = fits(.milliliters(milliliters)) { return amount }
            // A portion measured in millilitres, such as "15 ml" or "250 ml".
            for serving in servings {
                let (portion, rest) = SpokenText.leadingQuantity(SpokenText.words(SpokenFoodMatcher.withoutParentheses(serving.name)))
                guard let portion, portion > 0, rest == ["ml"] else { continue }
                if let amount = fits(.servings(milliliters / portion, servingName: serving.name)) { return amount }
            }
        }
        return nil
    }

    /// Words for searching the reference foods and for the picker's
    /// starting search: the food words, singular, without descriptors
    /// ("large eggs" gives "egg").
    public static func searchQuery(for line: ParsedIngredientLine) -> String {
        foodWords(phraseWords(line.food)).joined(separator: " ")
    }

    /// `phrase` without descriptors, or all of it when it has nothing else.
    private static func foodWords(_ phrase: [String]) -> [String] {
        let stripped = phrase.filter { !descriptors.contains($0) }
        return stripped.isEmpty ? phrase : stripped
    }

    private static func phraseWords(_ text: String) -> [String] {
        SpokenText.dropLeadingArticles(SpokenText.words(text))
    }

    private static func isExact<ID>(_ phrase: [String], _ candidate: IngredientCandidate<ID>) -> Bool {
        if candidate.isReference {
            let segments = candidate.name.split(separator: ",", omittingEmptySubsequences: true)
            guard let first = segments.first else { return false }
            return phrase == phraseWords(String(first)) || phrase == phraseWords(candidate.name.replacingOccurrences(of: ",", with: " "))
        }
        let name = phraseWords(candidate.name)
        let brand = phraseWords(candidate.brand ?? "")
        return phrase == name || (!brand.isEmpty && (phrase == brand + name || phrase == name + brand))
    }
}

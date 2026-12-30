/// Maps a nutrition table row's name, in English or French, to a nutrient.
public enum NutrientNameMatcher {
    public enum Match: Equatable, Sendable {
        case nutrient(Nutrient)
        /// Salt (EU/UK labels), converted to sodium.
        case salt
        /// A real nutrient the app doesn't track, such as omega-3. Dropped
        /// without a flag.
        case ignored
        case unknown
    }

    /// Checked in order, so specific names come before general ones
    /// ("saturated" before "fat", "added sugars" before "sugars").
    private static let phrases: [(Match, [String])] = [
        // "Calories from Fat" on older US labels is energy, not fat, and
        // not a value the app stores.
        (.ignored, ["calories from", "energy from", "calories provenant"]),
        (.nutrient(.addedSugars), ["added sugars", "added sugar", "sucres ajoutes"]),
        (.nutrient(.polyunsaturatedFat), ["polyunsaturated", "polyunsaturates", "polyinsatures"]),
        (.nutrient(.monounsaturatedFat), ["monounsaturated", "monounsaturates", "monoinsatures"]),
        (.nutrient(.saturatedFat), ["saturated", "saturates", "satures"]),
        (.nutrient(.transFat), ["trans"]),
        (.ignored, ["omega"]),
        (.nutrient(.dietaryFiber), ["fibre", "fibres", "fiber", "fibers"]),
        (.nutrient(.totalSugars), ["sugars", "sugar", "sucres"]),
        (.nutrient(.totalCarbohydrate), ["carbohydrate", "carbohydrates", "glucides", "carbs"]),
        (.nutrient(.totalFat), ["fat", "lipides", "matieres grasses"]),
        (.nutrient(.protein), ["protein", "proteins", "proteines"]),
        (.nutrient(.cholesterol), ["cholesterol"]),
        (.nutrient(.sodium), ["sodium"]),
        (.salt, ["salt", "sel"]),
        (.nutrient(.potassium), ["potassium"]),
        (.nutrient(.calcium), ["calcium"]),
        (.nutrient(.iron), ["iron", "fer"]),
        (.nutrient(.vitaminA), ["vitamin a", "vitamine a"]),
        (.nutrient(.vitaminC), ["vitamin c", "vitamine c"]),
        (.nutrient(.vitaminD), ["vitamin d", "vitamine d"]),
        (.nutrient(.energy), ["calories", "calorie", "energy", "energie"]),
    ]

    /// `phrases` as `foldedWords` gives them, folded once: folding is slow.
    private static let foldedPhrases = phrases.map { ($0.0, $0.1.map(foldedWords)) }

    public static func match(_ name: String) -> Match {
        let words = foldedWords(name)
        for (match, candidates) in foldedPhrases {
            for candidate in candidates where contains(words, phrase: candidate) {
                return match
            }
        }
        return .unknown
    }

    /// Every different thing folded `words` name. A word belongs to the first
    /// name that has it, so "saturated fat" also names fat, but "added
    /// sugars" doesn't name sugars again.
    static func matches(in words: [String]) -> [Match] {
        var words = words
        var found: [Match] = []
        for (match, candidates) in foldedPhrases {
            for phrase in candidates {
                while let start = words.indices.first(where: { words[$0...].starts(with: phrase) }) {
                    // Keeps the words around it apart.
                    words.replaceSubrange(start..<(start + phrase.count), with: [""])
                    if !found.contains(match) { found.append(match) }
                }
            }
        }
        return found
    }

    /// Words that can follow a name: "Sucres totaux", "Fibres alimentaires".
    private static let qualifiers: Set<String> = ["total", "totaux", "totale", "totales", "alimentaire", "alimentaires"]

    /// Words that can come before a name: "Dietary Fiber", "of which sugars",
    /// "dont sucres".
    private static let leadIns: Set<String> = ["dietary", "of", "which", "dont"]

    /// Whether folded `words` end in a name of `match`, so that an amount
    /// after them follows the name, with only its own words before it.
    /// "Lipides saturés" ends in one of saturated fat's; "calcium enriched"
    /// doesn't end in any, and "soluble fiber" starts with another row's word.
    static func ends(_ words: [String], inNameOf match: Match) -> Bool {
        var words = words[...]
        while let last = words.last, qualifiers.contains(last) { words.removeLast() }
        // A specific nutrient's name can end in the general one: "Trans Fat".
        let general: Match? = switch match {
        case .nutrient(.saturatedFat), .nutrient(.transFat), .nutrient(.polyunsaturatedFat), .nutrient(.monounsaturatedFat):
            .nutrient(.totalFat)
        case .nutrient(.addedSugars): .nutrient(.totalSugars)
        default: nil
        }
        let names = phrases.filter { $0.0 == match || $0.0 == general }.flatMap(\.1).map(foldedWords)
        let own = Set(names.joined()).union(qualifiers).union(leadIns)
        return names.contains { name in
            words.suffix(name.count).elementsEqual(name) && words.dropLast(name.count).allSatisfy(own.contains)
        }
    }

    /// Each nutrient's names of one word, folded.
    static let oneWordNames: [String: Nutrient] = {
        var names: [String: Nutrient] = [:]
        for case (.nutrient(let nutrient), let phrases) in foldedPhrases {
            for phrase in phrases where phrase.count == 1 { names[phrase[0]] = nutrient }
        }
        return names
    }()

    /// Each nutrient's one-word names long enough to recognise when OCR has
    /// damaged one letter.
    static var longNames: [(Nutrient, String)] {
        phrases.flatMap { match, names -> [(Nutrient, String)] in
            guard case .nutrient(let nutrient) = match else { return [] }
            return names.filter { $0.count >= 6 && !$0.contains(" ") }.map { (nutrient, $0) }
        }
    }
}

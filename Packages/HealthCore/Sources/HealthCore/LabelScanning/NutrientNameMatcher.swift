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

    public static func match(_ name: String) -> Match {
        let words = foldedWords(name)
        for (match, candidates) in phrases {
            for candidate in candidates where contains(words, phrase: foldedWords(candidate)) {
                return match
            }
        }
        return .unknown
    }
}

extension Nutrient {
    /// Whether the food form always shows this nutrient: the ones a
    /// Nutrition Facts panel prints. The others wait under More Nutrients.
    /// No `default`, so a new nutrient has to choose.
    public var isAlwaysShownInFoodForm: Bool {
        switch self {
        case .energy, .totalFat, .saturatedFat, .transFat, .cholesterol, .sodium, .potassium,
             .totalCarbohydrate, .dietaryFiber, .totalSugars, .protein, .calcium, .iron:
            true
        case .polyunsaturatedFat, .monounsaturatedFat, .addedSugars, .vitaminA, .vitaminC, .vitaminD:
            false
        }
    }
}

/// How the food form lays its nutrients out: the always-shown ones in label
/// order, then the rest under More Nutrients.
public enum FoodFormNutrients {
    public static let alwaysShown = Nutrient.allCases.filter(\.isAlwaysShownInFoodForm)
    /// The nutrients under More Nutrients, in label order.
    public static let more = Nutrient.allCases.filter { !$0.isAlwaysShownInFoodForm }

    /// Whether More Nutrients is open when the form opens: when one of its
    /// nutrients has a value or a flag, so neither is ever hidden.
    public static func opensMore(values: NutrientValues, flags: [LabelFlag]) -> Bool {
        more.contains { nutrient in
            values[nutrient] != nil || flags.contains { $0.field == .nutrient(nutrient) }
        }
    }
}

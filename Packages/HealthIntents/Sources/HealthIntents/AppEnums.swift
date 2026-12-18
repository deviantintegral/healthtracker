import AppIntents
import HealthCore

/// A meal type, as Siri and Shortcuts offer it.
public enum MealTypeAppEnum: String, AppEnum {
    case breakfast
    case lunch
    case dinner
    case snack

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Meal"
    public static let caseDisplayRepresentations: [MealTypeAppEnum: DisplayRepresentation] = [
        .breakfast: "Breakfast",
        .lunch: "Lunch",
        .dinner: "Dinner",
        .snack: "Snack",
    ]

    public init(_ mealType: MealType) {
        self = switch mealType {
        case .breakfast: .breakfast
        case .lunch: .lunch
        case .dinner: .dinner
        case .snack: .snack
        }
    }

    public var mealType: MealType {
        switch self {
        case .breakfast: .breakfast
        case .lunch: .lunch
        case .dinner: .dinner
        case .snack: .snack
        }
    }
}

/// A nutrient Siri can total, mirroring HealthCore's `Nutrient`.
public enum NutrientAppEnum: String, AppEnum {
    case energy
    case totalFat
    case saturatedFat
    case transFat
    case polyunsaturatedFat
    case monounsaturatedFat
    case cholesterol
    case sodium
    case potassium
    case totalCarbohydrate
    case dietaryFiber
    case totalSugars
    case addedSugars
    case protein
    case vitaminA
    case vitaminC
    case vitaminD
    case calcium
    case iron

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Nutrient"
    public static let caseDisplayRepresentations: [NutrientAppEnum: DisplayRepresentation] = [
        .energy: DisplayRepresentation(title: "Calories", synonyms: ["Energy", "Kilojoules"]),
        .totalFat: DisplayRepresentation(title: "Fat", synonyms: ["Total fat"]),
        .saturatedFat: "Saturated Fat",
        .transFat: "Trans Fat",
        .polyunsaturatedFat: "Polyunsaturated Fat",
        .monounsaturatedFat: "Monounsaturated Fat",
        .cholesterol: "Cholesterol",
        .sodium: DisplayRepresentation(title: "Sodium", synonyms: ["Salt"]),
        .potassium: "Potassium",
        .totalCarbohydrate: DisplayRepresentation(title: "Carbohydrate", synonyms: ["Carbs", "Carbohydrates"]),
        .dietaryFiber: DisplayRepresentation(title: "Fibre", synonyms: ["Fiber"]),
        .totalSugars: DisplayRepresentation(title: "Sugars", synonyms: ["Sugar"]),
        .addedSugars: "Added Sugars",
        .protein: "Protein",
        .vitaminA: "Vitamin A",
        .vitaminC: "Vitamin C",
        .vitaminD: "Vitamin D",
        .calcium: "Calcium",
        .iron: "Iron",
    ]

    /// Raw values match `Nutrient`'s, which a test checks.
    public var nutrient: Nutrient {
        Nutrient(rawValue: rawValue) ?? .energy
    }
}

/// What a trend question is about.
public enum TrendKindAppEnum: String, AppEnum {
    case weight
    case calories

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Trend"
    public static let caseDisplayRepresentations: [TrendKindAppEnum: DisplayRepresentation] = [
        .weight: "Weight",
        .calories: DisplayRepresentation(title: "Calories", synonyms: ["Energy"]),
    ]
}

/// A Trends range, mirroring HealthCore's `TrendRange`.
public enum TrendRangeAppEnum: String, AppEnum {
    case week
    case month
    case sixMonths
    case year
    case all

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Range"
    public static let caseDisplayRepresentations: [TrendRangeAppEnum: DisplayRepresentation] = [
        .week: DisplayRepresentation(title: "Week", synonyms: ["Past week", "7 days"]),
        .month: DisplayRepresentation(title: "Month", synonyms: ["Past month", "30 days"]),
        .sixMonths: DisplayRepresentation(title: "6 Months", synonyms: ["Six months", "Half a year"]),
        .year: DisplayRepresentation(title: "Year", synonyms: ["Past year", "12 months"]),
        .all: DisplayRepresentation(title: "All", synonyms: ["All time", "Whole history"]),
    ]

    /// Raw values match `TrendRange`'s, which a test checks.
    public var range: TrendRange {
        TrendRange(rawValue: rawValue) ?? .week
    }
}

/// Whether spoken calories for several servings are for each one or for
/// all of them, the answer to "Is that 260 calories each, or in total?".
public enum QuickCaloriesBasisAppEnum: String, AppEnum {
    case each
    case inTotal

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Each or In Total"
    public static let caseDisplayRepresentations: [QuickCaloriesBasisAppEnum: DisplayRepresentation] = [
        .each: DisplayRepresentation(title: "Each", synonyms: ["Apiece", "Per serving", "Each one"]),
        .inTotal: DisplayRepresentation(title: "In Total", synonyms: ["Total", "Altogether", "All together"]),
    ]

    public var basis: SpokenQuickCalories.Basis {
        switch self {
        case .each: .perServing
        case .inTotal: .total
        }
    }
}

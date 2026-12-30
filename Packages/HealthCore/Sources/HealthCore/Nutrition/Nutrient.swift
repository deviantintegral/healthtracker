import Foundation

/// The unit each nutrient is stored in.
public enum NutrientUnit: String, Codable, Sendable {
    case kilocalories = "kcal"
    case grams = "g"
    case milligrams = "mg"
    case micrograms = "µg"
}

/// The nutrients on a standard nutrition label, in label order.
///
/// Raw values are stable storage keys: never rename one. Add a nutrient by
/// adding a case; stored data needs no schema change. The food form's layout
/// is in `FoodFormNutrients`.
public enum Nutrient: String, CaseIterable, Codable, Sendable, Identifiable {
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

    public var id: Self { self }

    /// The canonical unit amounts are stored in. Energy is always kcal.
    public var unit: NutrientUnit {
        switch self {
        case .energy:
            .kilocalories
        case .totalFat, .saturatedFat, .transFat, .polyunsaturatedFat, .monounsaturatedFat,
             .totalCarbohydrate, .dietaryFiber, .totalSugars, .addedSugars, .protein:
            .grams
        case .cholesterol, .sodium, .potassium, .vitaminC, .calcium, .iron:
            .milligrams
        case .vitaminA, .vitaminD:
            .micrograms
        }
    }

    /// An amount in this nutrient's unit, to at most one decimal: "12.5 g".
    /// The app shows energy with `EnergyUnit.format(kilocalories:)` instead.
    public func format(_ amount: Double, locale: Locale = .current) -> String {
        "\(amount.formatted(.number.precision(.fractionLength(0...1)).locale(locale))) \(unit.rawValue)"
    }

    /// English label name. The app localizes it for display.
    public var name: String {
        switch self {
        case .energy: "Energy"
        case .totalFat: "Fat"
        case .saturatedFat: "Saturated Fat"
        case .transFat: "Trans Fat"
        case .polyunsaturatedFat: "Polyunsaturated Fat"
        case .monounsaturatedFat: "Monounsaturated Fat"
        case .cholesterol: "Cholesterol"
        case .sodium: "Sodium"
        case .potassium: "Potassium"
        case .totalCarbohydrate: "Carbohydrate"
        case .dietaryFiber: "Fibre"
        case .totalSugars: "Sugars"
        case .addedSugars: "Added Sugars"
        case .protein: "Protein"
        case .vitaminA: "Vitamin A"
        case .vitaminC: "Vitamin C"
        case .vitaminD: "Vitamin D"
        case .calcium: "Calcium"
        case .iron: "Iron"
        }
    }

    /// Nesting depth on a label: 1 for sub-items such as saturated fat,
    /// 2 for added sugars (under sugars).
    public var labelIndent: Int {
        switch self {
        case .saturatedFat, .transFat, .polyunsaturatedFat, .monounsaturatedFat, .dietaryFiber, .totalSugars: 1
        case .addedSugars: 2
        default: 0
        }
    }

    /// The HealthKit dietary quantity type identifier, as a string so this
    /// package doesn't import HealthKit. `nil` when HealthKit has no type.
    public var healthKitIdentifier: String? {
        switch self {
        case .energy: "HKQuantityTypeIdentifierDietaryEnergyConsumed"
        case .totalFat: "HKQuantityTypeIdentifierDietaryFatTotal"
        case .saturatedFat: "HKQuantityTypeIdentifierDietaryFatSaturated"
        case .transFat: nil
        case .polyunsaturatedFat: "HKQuantityTypeIdentifierDietaryFatPolyunsaturated"
        case .monounsaturatedFat: "HKQuantityTypeIdentifierDietaryFatMonounsaturated"
        case .cholesterol: "HKQuantityTypeIdentifierDietaryCholesterol"
        case .sodium: "HKQuantityTypeIdentifierDietarySodium"
        case .potassium: "HKQuantityTypeIdentifierDietaryPotassium"
        case .totalCarbohydrate: "HKQuantityTypeIdentifierDietaryCarbohydrates"
        case .dietaryFiber: "HKQuantityTypeIdentifierDietaryFiber"
        case .totalSugars: "HKQuantityTypeIdentifierDietarySugar"
        case .addedSugars: nil
        case .protein: "HKQuantityTypeIdentifierDietaryProtein"
        case .vitaminA: "HKQuantityTypeIdentifierDietaryVitaminA"
        case .vitaminC: "HKQuantityTypeIdentifierDietaryVitaminC"
        case .vitaminD: "HKQuantityTypeIdentifierDietaryVitaminD"
        case .calcium: "HKQuantityTypeIdentifierDietaryCalcium"
        case .iron: "HKQuantityTypeIdentifierDietaryIron"
        }
    }
}

import Foundation
import HealthCore

/// Maps USDA FoodData Central JSON downloads (Foundation Foods and SR
/// Legacy) to reference foods.
public enum FDCMapper {
    public struct Food: Decodable, Sendable {
        public var fdcId: Int
        public var description: String
        public var foodCategory: Category?
        public var foodNutrients: [FoodNutrient]
        public var foodPortions: [Portion]?
    }

    public struct Category: Decodable, Sendable {
        public var description: String
    }

    public struct FoodNutrient: Decodable, Sendable {
        public var nutrient: NutrientInfo?
        public var amount: Double?
    }

    public struct NutrientInfo: Decodable, Sendable {
        public var number: String?
        public var unitName: String?
    }

    public struct Portion: Decodable, Sendable {
        public var amount: Double?
        public var value: Double?
        public var modifier: String?
        public var gramWeight: Double?
        public var measureUnit: MeasureUnit?
    }

    public struct MeasureUnit: Decodable, Sendable {
        public var name: String?
        public var abbreviation: String?
    }

    /// Decodes a download's foods. The file has one top-level key, such as
    /// `FoundationFoods` or `SRLegacyFoods`.
    public static func decode(_ data: Data) throws -> [Food] {
        let file = try JSONDecoder().decode([String: [Food]].self, from: data)
        guard file.count == 1, let foods = file.values.first else { throw SourceError.badValue("FoodData Central file keys \(file.keys.sorted())") }
        return foods
    }

    /// The food's category, for the generator's counts.
    public static func group(of food: Food) -> String { food.foodCategory?.description ?? "" }

    /// The reference food for a row, or `nil` when it has no name or no
    /// energy value.
    public static func map(_ food: Food, dataset: ReferenceDataset) throws -> ReferenceFood? {
        guard !food.description.isEmpty else { return nil }
        let category = group(of: food)
        let nutrients = try nutrients(of: food.foodNutrients)
        guard nutrients[.energy] != nil else { return nil }
        return ReferenceFood(
            id: "fdc:\(food.fdcId)",
            dataset: dataset,
            name: food.description,
            group: category,
            nutrients: nutrients,
            portions: portions(of: food)
        )
    }

    /// Nutrients per 100 g in app values. Every FoodData Central download
    /// (Foundation Foods, SR Legacy and Survey) uses these numbers.
    static func nutrients(of foodNutrients: [FoodNutrient]) throws -> NutrientValues {
        var byNumber: [String: (Double, String)] = [:]
        for item in foodNutrients {
            guard let number = item.nutrient?.number, let amount = item.amount, byNumber[number] == nil else { continue }
            byNumber[number] = (amount, item.nutrient?.unitName ?? "")
        }
        var values = NutrientValues()
        for nutrient in Nutrient.allCases {
            let primary = NutrientMapping.sharedCodes.filter { $0.value == nutrient }.map(\.key)
            let candidates = primary + (NutrientMapping.fdcFallbacks[nutrient] ?? [])
            guard let code = candidates.first(where: { byNumber[$0] != nil }), let (amount, unitName) = byNumber[code] else { continue }
            guard let unit = NutrientMapping.unit(named: unitName) else { throw SourceError.unexpectedUnit(code: code, unit: unitName) }
            values[nutrient] = try NutrientMapping.canonical(amount, unit: unit, for: nutrient, code: code)
        }
        return values
    }

    /// Household measures with gram weights, such as "1 medium (3" dia)".
    static func portions(of food: Food) -> [ServingSize] {
        var seen = Set<String>()
        var result: [ServingSize] = []
        for portion in food.foodPortions ?? [] {
            guard let grams = portion.gramWeight, grams > 0 else { continue }
            let amount = portion.amount ?? portion.value ?? 1
            let unit = portion.measureUnit?.name.flatMap { $0 == "undetermined" ? nil : (portion.measureUnit?.abbreviation ?? $0) }
            let modifier = portion.modifier?.trimmingCharacters(in: .whitespaces) ?? ""
            var name = NumberText.format(amount)
            if let unit, !unit.isEmpty {
                name += " \(unit)"
                if !modifier.isEmpty { name += ", \(modifier)" }
            } else if !modifier.isEmpty {
                name += " \(modifier)"
            } else {
                continue
            }
            if unit == "g", amount == 100 { continue }
            guard !PortionRules.isDroppedPortion(name: name), seen.insert(name).inserted else { continue }
            result.append(ServingSize(name: name, grams: grams, milliliters: PortionRules.milliliters(inName: name, usCustomary: true)))
        }
        return result
    }
}

import Foundation
import HealthCore

/// Maps USDA FoodData Central's Survey Foods download (FNDDS: food as
/// eaten, such as mixed dishes and drinks) to reference foods.
public enum FNDDSMapper {
    public struct Food: Decodable, Sendable {
        /// FNDDS's own code, kept across releases.
        public var foodCode: String
        public var description: String
        public var wweiaFoodCategory: Category?
        public var foodNutrients: [FDCMapper.FoodNutrient]
        public var foodPortions: [Portion]?
    }

    /// The What We Eat in America category, such as "Stir-fry and
    /// soy-based sauce mixtures".
    public struct Category: Decodable, Sendable {
        public var wweiaFoodCategoryDescription: String?
    }

    /// A household measure. FNDDS names it in full ("1 cup (8 fl oz)"); its
    /// unit is always "undetermined" and its modifier is a code.
    public struct Portion: Decodable, Sendable {
        public var portionDescription: String?
        public var gramWeight: Double?
        public var sequenceNumber: Int?
    }

    /// Decodes the download's foods, under its `SurveyFoods` key.
    public static func decode(_ data: Data) throws -> [Food] {
        struct File: Decodable {
            var foods: [Food]
            enum CodingKeys: String, CodingKey { case foods = "SurveyFoods" }
        }
        return try JSONDecoder().decode(File.self, from: data).foods
    }

    /// The food's WWEIA category, for the generator's counts.
    public static func group(of food: Food) -> String { food.wweiaFoodCategory?.wweiaFoodCategoryDescription ?? "" }

    /// The reference food for a row, or `nil` when it has no name or no
    /// energy value.
    public static func map(_ food: Food) throws -> ReferenceFood? {
        guard !food.description.isEmpty else { return nil }
        let nutrients = try FDCMapper.nutrients(of: food.foodNutrients)
        guard nutrients[.energy] != nil else { return nil }
        return ReferenceFood(
            id: "\(ReferenceDataset.fdcSurvey.idPrefix):\(food.foodCode)",
            dataset: .fdcSurvey,
            name: food.description,
            group: group(of: food),
            nutrients: nutrients,
            portions: portions(of: food)
        )
    }

    /// Portions with a gram weight, in FNDDS's order. "Quantity not
    /// specified" is the amount FNDDS assumes when a survey didn't record
    /// one, not a measure a person picks, so it's left out.
    static func portions(of food: Food) -> [ServingSize] {
        let ordered = (food.foodPortions ?? []).enumerated().sorted {
            ($0.element.sequenceNumber ?? .max, $0.offset) < ($1.element.sequenceNumber ?? .max, $1.offset)
        }
        var seen = Set<String>()
        var result: [ServingSize] = []
        for portion in ordered.map(\.element) {
            let name = portion.portionDescription?.trimmingCharacters(in: .whitespaces) ?? ""
            guard let grams = portion.gramWeight, grams > 0, !name.isEmpty,
                  !name.hasPrefix("Quantity not specified"),
                  !PortionRules.isDroppedPortion(name: name),
                  seen.insert(name).inserted
            else { continue }
            result.append(ServingSize(name: name, grams: grams, milliliters: PortionRules.milliliters(inName: name, usCustomary: true)))
        }
        return result
    }
}

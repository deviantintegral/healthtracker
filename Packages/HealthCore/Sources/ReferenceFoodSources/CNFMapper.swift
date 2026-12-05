import Foundation
import HealthCore

/// Maps the Canadian Nutrient File's CSV tables to reference foods.
/// Health Canada's terms forbid modifying nutrient values (they may be
/// re-expressed per serving), so values are copied exactly as published;
/// CNF's units already match the app's.
public enum CNFMapper {
    /// The CSV files the mapper reads, from the CNF download.
    public struct Tables: Sendable {
        public var foodName: CSVTable
        public var foodGroup: CSVTable
        public var nutrientAmount: CSVTable
        public var nutrientName: CSVTable
        public var measureName: CSVTable
        public var measureWeight: CSVTable

        public init(foodName: CSVTable, foodGroup: CSVTable, nutrientAmount: CSVTable, nutrientName: CSVTable, measureName: CSVTable, measureWeight: CSVTable) {
            self.foodName = foodName
            self.foodGroup = foodGroup
            self.nutrientAmount = nutrientAmount
            self.nutrientName = nutrientName
            self.measureName = measureName
            self.measureWeight = measureWeight
        }

        /// Reads the tables from the unzipped download's directory.
        public init(directory: URL) throws {
            func table(_ name: String) throws -> CSVTable {
                let url = directory.appendingPathComponent(name)
                guard FileManager.default.fileExists(atPath: url.path) else { throw SourceError.missingFile(name) }
                return try CSVTable(contentsOf: url)
            }
            try self.init(
                foodName: table("Food_Name.csv"),
                foodGroup: table("CNF_Food_Group.csv"),
                nutrientAmount: table("Nutrient_Amount.csv"),
                nutrientName: table("Nutrient_Name.csv"),
                measureName: table("Measure_Name.csv"),
                measureWeight: table("Measure_Weight_Conversion.csv")
            )
        }
    }

    /// CNF measure type for refuse (inedible parts), not a portion.
    static let refuseMeasureType = "3"

    /// One reference food per CNF food the subset rules keep, plus each
    /// food's group name for the generator's counts.
    public static func map(_ tables: Tables) throws -> [ReferenceFood] {
        let groupNames = try Dictionary(
            tables.foodGroup.rows.map { try ($0[tables.foodGroup.column("CNF_Food_Group_Code")], $0[tables.foodGroup.column("CNF_Food_Group_Description_EN")]) },
            uniquingKeysWith: { first, _ in first }
        )

        // Units of the mapped nutrients.
        var units: [String: NutrientUnit] = [:]
        let codeColumn = try tables.nutrientName.column("Nutrient_Code")
        let unitColumn = try tables.nutrientName.column("Nutrient_Unit")
        for row in tables.nutrientName.rows where NutrientMapping.sharedCodes[row[codeColumn]] != nil {
            guard let unit = NutrientMapping.unit(named: row[unitColumn]) else {
                throw SourceError.unexpectedUnit(code: row[codeColumn], unit: row[unitColumn])
            }
            units[row[codeColumn]] = unit
        }

        // Nutrients by food code.
        var nutrients: [String: NutrientValues] = [:]
        let amountFood = try tables.nutrientAmount.column("Food_Code")
        let amountCode = try tables.nutrientAmount.column("Nutrient_Code")
        let amountValue = try tables.nutrientAmount.column("Nutrient_Amount")
        for row in tables.nutrientAmount.rows {
            let code = row[amountCode]
            guard let nutrient = NutrientMapping.sharedCodes[code] else { continue }
            guard let value = NumberText.parse(row[amountValue]) else { throw SourceError.badValue(row[amountValue]) }
            guard let unit = units[code] else { throw SourceError.unexpectedUnit(code: code, unit: "missing") }
            nutrients[row[amountFood], default: NutrientValues()][nutrient] = try NutrientMapping.canonical(value, unit: unit, for: nutrient, code: code)
        }

        // Portions by food code.
        let measureNames = try Dictionary(
            tables.measureName.rows.map { try ($0[tables.measureName.column("Measure_Code")], $0[tables.measureName.column("Measure_Description_and_Unit_EN")]) },
            uniquingKeysWith: { first, _ in first }
        )
        var portions: [String: [ServingSize]] = [:]
        let weightFood = try tables.measureWeight.column("Food_Code")
        let weightType = try tables.measureWeight.column("Measure_Type_Code")
        let weightMeasure = try tables.measureWeight.column("Measure_Code")
        let weightGrams = try tables.measureWeight.column("Measure_Weight_Conversion")
        for row in tables.measureWeight.rows where row[weightType] != refuseMeasureType {
            guard let name = measureNames[row[weightMeasure]]?.trimmingCharacters(in: .whitespaces), !name.isEmpty,
                  let grams = NumberText.parse(row[weightGrams]), grams > 0,
                  !SubsetRules.isDroppedPortion(name: name),
                  !(portions[row[weightFood]] ?? []).contains(where: { $0.name == name })
            else { continue }
            portions[row[weightFood], default: []].append(ServingSize(name: name, grams: grams))
        }

        let foodCode = try tables.foodName.column("Food_Code")
        let foodNameColumn = try tables.foodName.column("Food_Description_EN")
        let foodSource = try tables.foodName.column("Food_Source_Code")
        let foodGroup = try tables.foodName.column("CNF_Food_Group_Code")
        return tables.foodName.rows.compactMap { row in
            let code = row[foodCode]
            let name = row[foodNameColumn].trimmingCharacters(in: .whitespaces)
            guard SubsetRules.includesCNF(name: name, group: row[foodGroup], foodSource: row[foodSource]),
                  let values = nutrients[code], values[.energy] != nil
            else { return nil }
            return ReferenceFood(
                id: "cnf:\(code)",
                dataset: .cnf,
                name: name,
                group: groupNames[row[foodGroup]] ?? row[foodGroup],
                nutrients: values,
                portions: portions[code] ?? []
            )
        }
    }
}

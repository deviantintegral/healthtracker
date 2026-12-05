import Foundation
import HealthCore

/// Maps USDA FoodData Central's Branded Foods CSV download to the bundled
/// US barcode file (`Barcodes-US.bin`).
///
/// Every rule is here, so it's tested on fixture files:
///
/// - a barcode (`gtin_upc`) that is a valid GTIN once leading zeros,
///   spaces and hyphens are ignored, and isn't an in-store (restricted
///   circulation) code;
/// - one row per GTIN: the latest `available_date`, then the highest
///   `fdc_id`;
/// - the name (`description`) and the brand (`brand_name`, else
///   `brand_owner`);
/// - values per 100 g, or per 100 ml when the serving is in ml, through
///   the same nutrient numbers as the other FoodData Central datasets
///   (`FDCMapper`), as published: no unit conversions (vitamins A and D
///   reported only in IU are left out);
/// - the serving (`serving_size` and `household_serving_fulltext`) and
///   the package (`package_weight`, when it has a metric amount);
/// - a row without a name or energy is left out.
public enum FDCBrandedMapper {
    /// The fields of a `branded_food.csv` row the file uses.
    public struct Row: Equatable, Sendable {
        public var fdcID: Int
        public var gtin: GTIN
        public var brandOwner: String
        public var brandName: String
        public var servingSize: String
        public var servingSizeUnit: String
        public var householdServing: String
        public var packageWeight: String
        public var availableDate: String
    }

    /// What the generator read and kept, for its report.
    public struct Counts: Equatable, Sendable {
        public var rows = 0
        public var rowsWithGTIN = 0
        public var gtins = 0
        public var withoutName = 0
        public var withoutEnergy = 0
        public var products = 0
    }

    /// Reads the four files and returns the products sorted by GTIN.
    /// `open` returns a file's chunks by name (`nutrient.csv`,
    /// `branded_food.csv`, `food.csv`, `food_nutrient.csv`); each is read
    /// once, in that order.
    public static func products(open: (String) throws -> CSVStream.Chunks) throws -> (products: [BarcodeProduct], counts: Counts) {
        var counts = Counts()
        let numbers = try nutrientNumbers(open("nutrient.csv"))

        var best: [GTIN: Row] = [:]
        try CSVStream.read(open("branded_food.csv"), columns: brandedColumns) { record, columns in
            counts.rows += 1
            guard let row = row(record, columns) else { return }
            counts.rowsWithGTIN += 1
            if let current = best[row.gtin], !isPreferred(row, over: current) { return }
            best[row.gtin] = row
        }
        counts.gtins = best.count
        let kept = Set(best.values.map(\.fdcID))

        var descriptions: [Int: String] = [:]
        try CSVStream.read(open("food.csv"), columns: ["fdc_id", "description"]) { record, columns in
            guard let id = record.integer(columns[0]), kept.contains(id) else { return }
            descriptions[id] = record[columns[1]]
        }

        var values: [Int: [FDCMapper.FoodNutrient]] = [:]
        try CSVStream.read(open("food_nutrient.csv"), columns: ["fdc_id", "nutrient_id", "amount"]) { record, columns in
            guard let nutrientID = record.integer(columns[1]), let nutrient = numbers[nutrientID],
                  let id = record.integer(columns[0]), kept.contains(id),
                  let amount = NumberText.parse(record[columns[2]])
            else { return }
            values[id, default: []].append(FDCMapper.FoodNutrient(nutrient: nutrient, amount: amount))
        }

        var products: [BarcodeProduct] = []
        for row in best.values.sorted(by: { $0.gtin < $1.gtin }) {
            guard let name = trimmed(descriptions[row.fdcID]) else {
                counts.withoutName += 1
                continue
            }
            let product = try product(from: row, name: name, nutrients: values[row.fdcID] ?? [])
            guard product.nutrients[.energy] != nil else {
                counts.withoutEnergy += 1
                continue
            }
            products.append(product)
        }
        counts.products = products.count
        return (products, counts)
    }

    /// `nutrient.csv`'s IDs for the nutrient numbers the app maps
    /// (`NutrientMapping`), with their units.
    static func nutrientNumbers(_ chunks: CSVStream.Chunks) throws -> [Int: FDCMapper.NutrientInfo] {
        let mapped = Set(NutrientMapping.sharedCodes.keys).union(NutrientMapping.fdcFallbacks.values.flatMap { $0 })
        var result: [Int: FDCMapper.NutrientInfo] = [:]
        try CSVStream.read(chunks, columns: ["id", "unit_name", "nutrient_nbr"]) { record, columns in
            let number = record[columns[2]]
            guard mapped.contains(number), let id = record.integer(columns[0]) else { return }
            result[id] = FDCMapper.NutrientInfo(number: number, unitName: record[columns[1]])
        }
        return result
    }

    static let brandedColumns = [
        "fdc_id", "gtin_upc", "brand_owner", "brand_name", "serving_size", "serving_size_unit",
        "household_serving_fulltext", "package_weight", "available_date",
    ]

    /// A `branded_food.csv` row (its `brandedColumns`), or `nil` when its
    /// barcode isn't a GTIN.
    static func row(_ record: CSVStream.Record, _ columns: [Int]) -> Row? {
        guard let id = record.integer(columns[0]), let gtin = gtin(from: record[columns[1]]) else { return nil }
        return Row(
            fdcID: id,
            gtin: gtin,
            brandOwner: record[columns[2]],
            brandName: record[columns[3]],
            servingSize: record[columns[4]],
            servingSizeUnit: record[columns[5]],
            householdServing: record[columns[6]],
            packageWeight: record[columns[7]],
            availableDate: record[columns[8]]
        )
    }

    /// The barcode as a GTIN: leading zeros, spaces and hyphens don't
    /// matter, the check digit must be right, and in-store codes are left
    /// out.
    public static func gtin(from code: String) -> GTIN? {
        let cleaned = code.filter { $0 != " " && $0 != "-" }
        guard !cleaned.isEmpty, cleaned.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        let digits = cleaned.drop { $0 == "0" }
        guard digits.count <= 14 else { return nil }
        guard let gtin = GTIN(String(repeating: "0", count: 14 - digits.count) + digits), !gtin.isRestrictedCirculation else { return nil }
        return gtin
    }

    /// Of two rows with the same GTIN, the later `available_date` (ISO
    /// dates, so they sort as text), then the higher `fdc_id`.
    static func isPreferred(_ row: Row, over other: Row) -> Bool {
        row.availableDate != other.availableDate ? row.availableDate > other.availableDate : row.fdcID > other.fdcID
    }

    /// The product for a kept row.
    static func product(from row: Row, name: String, nutrients: [FDCMapper.FoodNutrient]) throws -> BarcodeProduct {
        let unit = servingUnit(row.servingSizeUnit)
        let isVolume = unit == "ml"
        return BarcodeProduct(
            gtin: row.gtin,
            name: name,
            brand: trimmed(row.brandName) ?? trimmed(row.brandOwner),
            labelBasis: isVolume ? .per100Milliliters : .per100Grams,
            nutrients: try FDCMapper.nutrients(of: nutrients),
            serving: unit.flatMap { serving(household: row.householdServing, size: row.servingSize, unit: $0) },
            package: package(row.packageWeight, isVolume: isVolume)
        )
    }

    /// "g" or "ml" for a serving unit in grams or millilitres (also their
    /// GS1 codes GRM and MLT); anything else (mg, IU, none) has no usable
    /// serving and is read per 100 g.
    static func servingUnit(_ unit: String) -> String? {
        switch unit.trimmingCharacters(in: .whitespaces).lowercased() {
        case "g", "grm", "gm": "g"
        case "ml", "mlt": "ml"
        default: nil
        }
    }

    /// GS1 unit codes in household measures, as people write them.
    static let unitCodes = ["ONZ": "oz", "OZA": "fl oz", "GRM": "g", "MLT": "ml", "LBR": "lb"]

    /// `text` with GS1 unit codes ("8 OZA", "12 OZA/355 mL") written out
    /// ("8 fl oz", "12 fl oz/355 mL").
    static func readable(_ text: String) -> String {
        unitCodes.sorted { $0.key < $1.key }.reduce(text) { text, code in
            text.replacingOccurrences(of: "\\b\(code.key)\\b", with: code.value, options: .regularExpression)
        }
    }

    /// The label's serving, such as "1 cup (30 g)": the household measure
    /// with the metric amount. Without a household measure, just the
    /// amount ("30 g").
    ///
    /// The amount is rounded to hundredths: some rows carry single-precision
    /// noise ("14.199999809265137" for a label's 14.2 g).
    static func serving(household: String, size: String, unit: String) -> ServingSize? {
        guard let published = NumberText.parse(size), published.isFinite else { return nil }
        let amount = (published * 100).rounded() / 100
        guard amount > 0 else { return nil }
        let metric = "\(NumberText.format(amount)) \(unit)"
        let name: String
        if let household = trimmed(household).map(readable), household.lowercased() != "amount per serving" {
            if household == metric || NumberText.parse(household) == amount {
                // "30 g", or just "30".
                name = metric
            } else if household.contains("(") {
                name = household
            } else {
                name = "\(household) (\(metric))"
            }
        } else {
            name = metric
        }
        return unit == "ml" ? ServingSize(name: name, milliliters: amount) : ServingSize(name: name, grams: amount)
    }

    /// The package, such as "16 oz/453 g", when it has an amount in the
    /// basis's unit (g or kg, ml or l).
    static func package(_ text: String, isVolume: Bool) -> ServingSize? {
        guard let name = trimmed(text).map(readable) else { return nil }
        let units: [String: Int] = isVolume ? ["ml": 0, "l": 3] : ["g": 0, "kg": 3]
        let words = name.lowercased().replacingOccurrences(of: "/", with: " ").split(separator: " ").map(String.init)
        for (index, word) in words.enumerated() {
            // "453 g", or "453g".
            var number = word
            var unit = index + 1 < words.count ? words[index + 1] : ""
            if let split = word.firstIndex(where: { $0.isLetter }), split > word.startIndex {
                number = String(word[..<split])
                unit = String(word[split...])
            }
            guard let exponent = units[unit], let decimal = Decimal(string: number), decimal > 0,
                  number.allSatisfy({ $0.isNumber || $0 == "." })
            else { continue }
            var scaled = decimal
            for _ in 0..<exponent { scaled *= 10 }
            guard let amount = Double(NSDecimalNumber(decimal: scaled).stringValue) else { continue }
            return isVolume ? ServingSize(name: name, milliliters: amount) : ServingSize(name: name, grams: amount)
        }
        return nil
    }

    static func trimmed(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}

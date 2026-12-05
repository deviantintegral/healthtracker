import Foundation
import HealthCore

/// Maps Open Food Facts rows to the bundled Canadian barcode file.
///
/// The rows come from `Scripts/extract-openfoodfacts.py`, which only
/// projects columns from the pinned Parquet dump and keeps rows sold in
/// Canada. Every rule is here, so it's tested on fixture rows:
///
/// - sold in Canada (`countries_tags` has `en:canada`), not obsolete, with
///   kcal per 100 g and no data-quality errors;
/// - a valid GTIN that isn't an in-store (restricted circulation) code;
/// - a name: `main`, else English, else the first non-empty one;
/// - one row per GTIN (the most scanned, then the lowest raw code), kept
///   when it has at least `minimumScans` unique scans.
///
/// Values are kept as published.
public enum OpenFoodFactsMapper {
    /// The unique scans a product needs to be bundled: every product
    /// anyone scanned. Coverage of Canadian scans stops rising there
    /// (77.7% in the 2026-12-04 snapshot, from 27,461 products), since the
    /// unscanned products add size and no measured scans. The generator's
    /// `--curve` prints the measurements.
    public static let minimumScans = 1

    /// One line of the extraction.
    public struct Row: Decodable, Sendable {
        public struct LocalizedText: Decodable, Sendable {
            public var lang: String?
            public var text: String?
        }

        public struct Nutriment: Decodable, Sendable {
            public var name: String?
            /// Per 100 g (or 100 ml), as the shortest float text: grams
            /// for every mass nutrient, kcal for `energy-kcal`.
            public var per100: String?

            enum CodingKeys: String, CodingKey {
                case name
                case per100 = "100g"
            }
        }

        public var code: String?
        public var productName: [LocalizedText]?
        public var brands: String?
        public var quantity: String?
        public var productQuantity: String?
        public var productQuantityUnit: String?
        public var servingSize: String?
        public var servingQuantity: String?
        public var obsolete: Bool?
        public var countriesTags: [String]?
        public var dataQualityErrorsTags: [String]?
        public var uniqueScansN: Int?
        public var nutriments: [Nutriment]?

        enum CodingKeys: String, CodingKey {
            case code
            case productName = "product_name"
            case brands
            case quantity
            case productQuantity = "product_quantity"
            case productQuantityUnit = "product_quantity_unit"
            case servingSize = "serving_size"
            case servingQuantity = "serving_quantity"
            case obsolete
            case countriesTags = "countries_tags"
            case dataQualityErrorsTags = "data_quality_errors_tags"
            case uniqueScansN = "unique_scans_n"
            case nutriments
        }

        /// Unique scans, with none recorded as 0.
        var scans: Int { uniqueScansN ?? 0 }
    }

    /// Open Food Facts nutriment names, and the unit of their per-100 g
    /// values.
    public static let nutrients: [String: (nutrient: Nutrient, unit: NutrientUnit)] = [
        "energy-kcal": (.energy, .kilocalories),
        "fat": (.totalFat, .grams),
        "saturated-fat": (.saturatedFat, .grams),
        "trans-fat": (.transFat, .grams),
        "polyunsaturated-fat": (.polyunsaturatedFat, .grams),
        "monounsaturated-fat": (.monounsaturatedFat, .grams),
        "cholesterol": (.cholesterol, .grams),
        "sodium": (.sodium, .grams),
        "potassium": (.potassium, .grams),
        "carbohydrates": (.totalCarbohydrate, .grams),
        "fiber": (.dietaryFiber, .grams),
        "sugars": (.totalSugars, .grams),
        "added-sugars": (.addedSugars, .grams),
        "proteins": (.protein, .grams),
        "vitamin-a": (.vitaminA, .grams),
        "vitamin-c": (.vitaminC, .grams),
        "vitamin-d": (.vitaminD, .grams),
        "calcium": (.calcium, .grams),
        "iron": (.iron, .grams),
    ]

    /// Reads the extraction's JSON Lines.
    public static func decode(_ data: Data) throws -> [Row] {
        let decoder = JSONDecoder()
        var rows: [Row] = []
        for line in data.split(separator: 0x0A, omittingEmptySubsequences: true) {
            rows.append(try decoder.decode(Row.self, from: Data(line)))
        }
        return rows
    }

    /// The bundled products: the eligible rows with at least
    /// `minimumScans` unique scans, one per GTIN, most scanned first.
    public static func products(from rows: [Row], minimumScans: Int = minimumScans) throws -> [BarcodeProduct] {
        try ranked(from: rows).prefix { $0.scans >= minimumScans }.map(\.product)
    }

    /// Every eligible product, one per GTIN, with its row's unique scans:
    /// most scanned first, ties broken by GTIN. `products` keeps those
    /// with `minimumScans`; the generator measures coverage on the rest.
    public static func ranked(from rows: [Row]) throws -> [(product: BarcodeProduct, scans: Int)] {
        var best: [GTIN: (row: Row, product: BarcodeProduct)] = [:]
        for row in rows where isEligible(row) {
            guard let product = try product(from: row) else { continue }
            if let current = best[product.gtin], !isPreferred(row, over: current.row) { continue }
            best[product.gtin] = (row, product)
        }
        let ranked = best.values.sorted { lhs, rhs in
            lhs.row.scans != rhs.row.scans ? lhs.row.scans > rhs.row.scans : lhs.product.gtin < rhs.product.gtin
        }
        return ranked.map { ($0.product, $0.row.scans) }
    }

    /// Sold in Canada, not obsolete, with kcal per 100 g and no
    /// data-quality errors.
    public static func isEligible(_ row: Row) -> Bool {
        (row.countriesTags ?? []).contains("en:canada")
            && row.obsolete != true
            && (row.dataQualityErrorsTags ?? []).isEmpty
            && value(of: "energy-kcal", in: row) != nil
    }

    /// The row's barcode, when it's a valid GTIN that isn't an in-store
    /// code.
    public static func gtin(of row: Row) -> GTIN? {
        guard let code = row.code, let gtin = GTIN(code), !gtin.isRestrictedCirculation else { return nil }
        return gtin
    }

    /// Of two rows with the same GTIN, the more scanned, then the lower raw
    /// code.
    static func isPreferred(_ row: Row, over other: Row) -> Bool {
        row.scans != other.scans ? row.scans > other.scans : (row.code ?? "") < (other.code ?? "")
    }

    /// The product for an eligible row, or `nil` without a GTIN or a name.
    public static func product(from row: Row) throws -> BarcodeProduct? {
        guard let gtin = gtin(of: row), let name = name(of: row) else { return nil }
        let isVolume = row.productQuantityUnit?.lowercased() == "ml"
        var nutrients = NutrientValues()
        for (key, mapping) in Self.nutrients.sorted(by: { $0.key < $1.key }) {
            guard let value = value(of: key, in: row) else { continue }
            nutrients[mapping.nutrient] = try NutrientMapping.canonical(value, unit: mapping.unit, for: mapping.nutrient, code: key)
        }
        return BarcodeProduct(
            gtin: gtin,
            name: name,
            brand: brand(of: row),
            labelBasis: isVolume ? .per100Milliliters : .per100Grams,
            nutrients: nutrients,
            serving: amount(named: row.servingSize, quantity: row.servingQuantity, isVolume: isVolume),
            package: amount(named: row.quantity, quantity: row.productQuantity, isVolume: isVolume)
        )
    }

    /// The `main` name, else English, else the first non-empty one,
    /// trimmed.
    static func name(of row: Row) -> String? {
        let names = (row.productName ?? []).compactMap { entry -> (lang: String, text: String)? in
            guard let text = trimmed(entry.text) else { return nil }
            return (entry.lang ?? "", text)
        }
        return (names.first { $0.lang == "main" } ?? names.first { $0.lang == "en" } ?? names.first)?.text
    }

    /// The first of the comma-separated brands.
    static func brand(of row: Row) -> String? {
        row.brands.flatMap { trimmed($0.split(separator: ",", omittingEmptySubsequences: false).first.map(String.init)) }
    }

    /// A published, finite, non-negative per-100 g value.
    static func value(of name: String, in row: Row) -> Double? {
        guard let text = row.nutriments?.first(where: { $0.name == name })?.per100,
              let value = NumberText.parse(text), value.isFinite, value >= 0
        else { return nil }
        return value
    }

    /// A serving or package: its published text, with a positive amount in
    /// grams or millilitres.
    static func amount(named name: String?, quantity: String?, isVolume: Bool) -> ServingSize? {
        guard let name = trimmed(name), let amount = quantity.flatMap(NumberText.parse), amount.isFinite, amount > 0 else { return nil }
        return isVolume ? ServingSize(name: name, milliliters: amount) : ServingSize(name: name, grams: amount)
    }

    private static func trimmed(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}

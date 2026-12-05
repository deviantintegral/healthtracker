import Foundation
import HealthCore

/// Maps the CoFID 2021 workbook (McCance and Widdowson's) to reference
/// foods. CoFID has no portions; its values are per 100 g.
public enum CoFIDMapper {
    public static let proximatesSheet = "1.3 Proximates"
    public static let inorganicsSheet = "1.4 Inorganics"
    public static let vitaminsSheet = "1.5 Vitamins"

    /// Each sheet has three header rows: names with units ("Protein (g)"),
    /// CoFID codes ("PROT") and plain names. Foods follow.
    static let headerRows = 3

    /// Maps the three sheets' rows, joined by food code (column A).
    public static func map(proximates: [[String: String]], inorganics: [[String: String]], vitamins: [[String: String]]) throws -> [ReferenceFood] {
        var nutrients: [String: NutrientValues] = [:]
        for sheet in [proximates, inorganics, vitamins] {
            for (code, values) in try sheetNutrients(sheet) {
                for nutrient in values.knownNutrients {
                    nutrients[code, default: NutrientValues()][nutrient] = values[nutrient]
                }
            }
        }
        // A code used by two foods (CoFID 2021 has one) can't be joined
        // across sheets reliably, so neither ships.
        let codeCounts = Dictionary(proximates.dropFirst(headerRows).compactMap { $0["A"]?.trimmingCharacters(in: .whitespaces) }.map { ($0, 1) }, uniquingKeysWith: +)
        return proximates.dropFirst(headerRows).compactMap { row in
            guard let code = row["A"]?.trimmingCharacters(in: .whitespaces), !code.isEmpty, codeCounts[code] == 1,
                  let name = row["B"]?.trimmingCharacters(in: .whitespaces), !name.isEmpty
            else { return nil }
            let group = row["D"]?.trimmingCharacters(in: .whitespaces) ?? ""
            guard let values = nutrients[code], values[.energy] != nil
            else { return nil }
            return ReferenceFood(id: "cofid:\(code)", dataset: .cofid, name: name, group: group, nutrients: values)
        }
    }

    /// How many foods a sheet lists: its rows after the headers.
    public static func foodRows(in rows: [[String: String]]) -> Int {
        max(rows.count - headerRows, 0)
    }

    /// The mapped nutrients in one sheet, by food code.
    static func sheetNutrients(_ rows: [[String: String]]) throws -> [String: NutrientValues] {
        guard rows.count >= headerRows else { return [:] }
        var columns: [(column: String, nutrient: Nutrient, unit: NutrientUnit, code: String)] = []
        for (column, code) in rows[1] {
            guard let nutrient = NutrientMapping.cofidCodes[code.trimmingCharacters(in: .whitespaces)] else { continue }
            let unitName = rows[0][column].flatMap(unit(inHeader:)) ?? ""
            guard let unit = NutrientMapping.unit(named: unitName) else { throw SourceError.unexpectedUnit(code: code, unit: unitName) }
            columns.append((column, nutrient, unit, code))
        }
        var result: [String: NutrientValues] = [:]
        for row in rows.dropFirst(headerRows) {
            guard let code = row["A"]?.trimmingCharacters(in: .whitespaces), !code.isEmpty else { continue }
            var values = NutrientValues()
            for column in columns {
                guard let value = try value(row[column.column]) else { continue }
                values[column.nutrient] = try NutrientMapping.canonical(value, unit: column.unit, for: column.nutrient, code: column.code)
            }
            result[code] = values
        }
        return result
    }

    /// A cell as a number: "Tr" (trace) is 0, because a trace is below what
    /// a label would declare; "N" (present but not reliably measured) and
    /// blank cells are unknown.
    static func value(_ cell: String?) throws -> Double? {
        guard let text = cell?.trimmingCharacters(in: .whitespaces), !text.isEmpty, text != "N" else { return nil }
        if text == "Tr" { return 0 }
        guard let value = Double(text) else { throw SourceError.badValue(text) }
        return value
    }

    /// The unit in a header such as "Protein (g)" or "Energy (kcal) (kcal)":
    /// the last parenthesised word.
    static func unit(inHeader header: String) -> String? {
        guard let open = header.lastIndex(of: "("), let close = header.lastIndex(of: ")"), open < close else { return nil }
        return String(header[header.index(after: open)..<close])
    }
}

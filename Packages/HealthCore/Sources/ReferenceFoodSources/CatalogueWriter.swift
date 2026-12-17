import Foundation
import HealthCore

/// Writes the catalogue as deterministic JSON: sources first, then one food
/// per line sorted by ID, object keys in a fixed order and numbers in their
/// shortest form. Re-running the generator on the same sources reproduces
/// the file byte for byte, and a source update shows as a readable diff.
public enum CatalogueWriter {
    public static func write(_ file: ReferenceCatalogueFile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        var text = "{\"formatVersion\":\(file.formatVersion),\n\"sources\":[\n"
        text += try file.sources.map { try String(decoding: encoder.encode($0), as: UTF8.self) }.joined(separator: ",\n")
        text += "\n],\n\"foods\":[\n"
        text += file.foods.sorted { $0.id < $1.id }.map(line(for:)).joined(separator: ",\n")
        text += "\n]}\n"
        return Data(text.utf8)
    }

    /// `{"i":…,"d":…,"n":…,"g":…,"v":{…},"p":[[…]]}`, matching
    /// `ReferenceFood`'s coding keys.
    static func line(for food: ReferenceFood) -> String {
        var parts = [
            "\"i\":\(string(food.id))",
            "\"d\":\(string(food.dataset.rawValue))",
            "\"n\":\(string(food.name))",
            "\"g\":\(string(food.group))",
        ]
        let values = food.nutrients.knownNutrients.map(\.rawValue).sorted().compactMap { key in
            Nutrient(rawValue: key).flatMap { food.nutrients[$0] }.map { "\(string(key)):\(NumberText.format($0))" }
        }
        parts.append("\"v\":{\(values.joined(separator: ","))}")
        if !food.portions.isEmpty {
            // A portion's volume, when its name is only a volume, is a third
            // element: `["250 ml",257.819,250]`.
            let portions = food.portions.map { portion in
                let volume = portion.milliliters.map { ",\(NumberText.format($0))" } ?? ""
                return "[\(string(portion.name)),\(NumberText.format(portion.grams ?? 0))\(volume)]"
            }
            parts.append("\"p\":[\(portions.joined(separator: ","))]")
        }
        return "{\(parts.joined(separator: ","))}"
    }

    /// A JSON string literal.
    static func string(_ value: String) -> String {
        var result = "\""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\"": result += "\\\""
            case "\\": result += "\\\\"
            case "\n": result += "\\n"
            case "\r": result += "\\r"
            case "\t": result += "\\t"
            case _ where scalar.value < 0x20: result += String(format: "\\u%04x", scalar.value)
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result + "\""
    }
}

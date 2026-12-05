import Foundation

/// Writes a barcode file as deterministic JSON Lines: the header, then one
/// product per line sorted by GTIN, keys in a fixed order (the GTIN first,
/// which `BarcodeCatalogue` searches by) and numbers in their shortest
/// form. The same input always gives the same bytes, so a regenerated file
/// shows as a readable diff.
public enum BarcodeFileWriter {
    /// - Throws: when two products share a GTIN.
    public static func write(region: String, source: BarcodeSourceInfo, products: [BarcodeProduct]) throws -> Data {
        let sorted = try sortedUnique(products)
        let header = BarcodeFileHeader(formatVersion: BarcodeCatalogue.formatVersion, region: region, source: source, count: sorted.count)
        var text = String(decoding: try headerLine(header), as: UTF8.self)
        for product in sorted {
            text += line(for: product) + "\n"
        }
        return Data(text.utf8)
    }

    /// How many products each compressed block holds: about 85 KB of lines,
    /// which decompress in a few milliseconds. Larger blocks compress only
    /// slightly better (measured on FDC Branded: 20.8 MB at 256, 20.2 MB
    /// at 512, 19.6 MB as one stream).
    public static let productsPerBlock = 256

    /// The same products as `write`, in `BarcodeCatalogue`'s format 2: the
    /// header, the block index, then each block of `productsPerBlock` lines
    /// compressed with `Deflate`. Both bundled files use it: it is about
    /// a fifth the size of plain lines.
    ///
    /// - Throws: when two products share a GTIN.
    public static func writeBlocks(
        region: String, source: BarcodeSourceInfo, products: [BarcodeProduct], productsPerBlock: Int = productsPerBlock
    ) throws -> Data {
        let sorted = try sortedUnique(products)
        let chunks = stride(from: 0, to: sorted.count, by: productsPerBlock).map { sorted[$0..<min($0 + productsPerBlock, sorted.count)] }
        let header = BarcodeFileHeader(
            formatVersion: BarcodeCatalogue.blockedFormatVersion, region: region, source: source, count: sorted.count, blocks: chunks.count
        )
        var index = Data()
        var blocks = Data()
        for chunk in chunks {
            let offset = UInt32(blocks.count)
            index += Data(chunk[chunk.startIndex].gtin.digits.utf8)
            index += Data([UInt8(offset >> 24), UInt8(offset >> 16 & 0xFF), UInt8(offset >> 8 & 0xFF), UInt8(offset & 0xFF)])
            let lines = chunk.map { line(for: $0) + "\n" }.joined()
            blocks += Deflate.compress(Array(lines.utf8))
        }
        return try headerLine(header) + index + blocks
    }

    private static func sortedUnique(_ products: [BarcodeProduct]) throws -> [BarcodeProduct] {
        let sorted = products.sorted { $0.gtin < $1.gtin }
        for (previous, next) in zip(sorted, sorted.dropFirst()) where previous.gtin == next.gtin {
            throw DuplicateGTIN(gtin: next.gtin)
        }
        return sorted
    }

    private static func headerLine(_ header: BarcodeFileHeader) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(header) + Data("\n".utf8)
    }

    public struct DuplicateGTIN: Error, Equatable {
        public var gtin: GTIN
    }

    /// `{"c":…,"n":…,"b":…,"u":…,"v":{…},"s":[…],"q":[…]}`, matching
    /// `BarcodeProduct`'s coding keys.
    static func line(for product: BarcodeProduct) -> String {
        var parts = [
            "\"c\":\(string(product.gtin.digits))",
            "\"n\":\(string(product.name))",
        ]
        if let brand = product.brand {
            parts.append("\"b\":\(string(brand))")
        }
        parts.append("\"u\":\(string(BarcodeProduct.unit(of: product.labelBasis)))")
        let values = product.nutrients.knownNutrients.map(\.rawValue).sorted().compactMap { key in
            Nutrient(rawValue: key).flatMap { product.nutrients[$0] }.map { "\(string(key)):\(number($0))" }
        }
        parts.append("\"v\":{\(values.joined(separator: ","))}")
        for (key, serving) in [("s", product.serving), ("q", product.package)] {
            guard let serving else { continue }
            let amount = BarcodeProduct.Amount(serving)
            parts.append("\"\(key)\":[\(string(amount.name)),\(number(amount.amount))]")
        }
        return "{\(parts.joined(separator: ","))}"
    }

    /// The shortest decimal that reads back as the same `Double`, without a
    /// trailing ".0".
    static func number(_ value: Double) -> String {
        if value == value.rounded(), abs(value) < 1e15 {
            return String(Int64(value))
        }
        return "\(value)"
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

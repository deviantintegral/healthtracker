import Foundation

/// A parsed CSV file (RFC 4180: quoted fields may hold commas, quotes and
/// line breaks), with columns found by header name. A UTF-8 byte-order
/// mark is ignored.
public struct CSVTable: Sendable {
    public let header: [String]
    public let rows: [[String]]
    private let columns: [String: Int]

    public init(text: String) {
        var records = Self.parse(text)
        header = records.isEmpty ? [] : records.removeFirst()
        rows = records.filter { !($0.count == 1 && $0[0].isEmpty) }
        columns = Dictionary(header.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public init(contentsOf url: URL) throws {
        try self.init(text: String(contentsOf: url, encoding: .utf8))
    }

    /// The column's index, or a thrown error naming the missing column.
    public func column(_ name: String) throws -> Int {
        guard let index = columns[name] else { throw SourceError.missingColumn(name) }
        return index
    }

    static func parse(_ text: String) -> [[String]] {
        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var inQuotes = false
        var iterator = text.unicodeScalars.makeIterator()
        var pending = iterator.next()
        if pending == "\u{FEFF}" { pending = iterator.next() }
        while let scalar = pending {
            pending = iterator.next()
            if inQuotes {
                if scalar == "\"" {
                    if pending == "\"" {
                        field.unicodeScalars.append("\"")
                        pending = iterator.next()
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.unicodeScalars.append(scalar)
                }
                continue
            }
            switch scalar {
            case "\"":
                inQuotes = true
            case ",":
                record.append(field)
                field = ""
            case "\r":
                break
            case "\n":
                record.append(field)
                records.append(record)
                record = []
                field = ""
            default:
                field.unicodeScalars.append(scalar)
            }
        }
        if !field.isEmpty || !record.isEmpty {
            record.append(field)
            records.append(record)
        }
        return records
    }
}

/// Why a source file couldn't be read.
public enum SourceError: Error, CustomStringConvertible {
    case missingColumn(String)
    case missingSheet(String)
    case missingFile(String)
    case unexpectedUnit(code: String, unit: String)
    case badValue(String)

    public var description: String {
        switch self {
        case .missingColumn(let name): "Missing column \(name)"
        case .missingSheet(let name): "Missing sheet \(name)"
        case .missingFile(let name): "Missing file \(name)"
        case .unexpectedUnit(let code, let unit): "Nutrient \(code) has unexpected unit \(unit)"
        case .badValue(let value): "Can't read value \(value)"
        }
    }
}

/// A product barcode as a 14-digit GS1 Global Trade Item Number.
///
/// UPC-A, UPC-E, EAN-8 and EAN-13 codes all fit in a GTIN-14 by padding
/// with leading zeros (UPC-E is first expanded to its UPC-A), so the same
/// product reads the same however its barcode was printed or recorded. A
/// code whose check digit is wrong isn't a GTIN, so it is never looked up.
public struct GTIN: Hashable, Comparable, Sendable, CustomStringConvertible {
    /// The barcode symbology, when the scanner reports it. It matters only
    /// for 8 digits, which are either an EAN-8 or a UPC-E.
    public enum Symbology: Sendable {
        case upcA
        case upcE
        case ean8
        case ean13
        case gtin14
        /// Read from text (a database, a typed code): 8 digits are an
        /// EAN-8.
        case unknown
    }

    /// Always 14 ASCII digits.
    public let digits: String

    /// - Parameters:
    ///   - code: the barcode's digits. Spaces and hyphens are ignored.
    ///   - symbology: how it was printed, if known.
    public init?(_ code: String, symbology: Symbology = .unknown) {
        let cleaned = code.filter { $0 != " " && $0 != "-" }
        guard !cleaned.isEmpty, cleaned.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        let full: String
        switch (symbology, cleaned.count) {
        case (.upcE, 6):
            // The body alone: number system 0, check digit computed.
            guard let expanded = Self.expandUPCE(numberSystem: "0", body: cleaned) else { return nil }
            full = expanded
        case (.upcE, 7):
            // Number system and body, no check digit.
            guard let expanded = Self.expandUPCE(numberSystem: cleaned.first!, body: String(cleaned.dropFirst())) else { return nil }
            full = expanded
        case (.upcE, 8):
            guard let expanded = Self.expandUPCE(numberSystem: cleaned.first!, body: String(cleaned.dropFirst().prefix(6))),
                  expanded.last == cleaned.last
            else { return nil }
            full = expanded
        case (.upcE, 12), (.upcE, 13), (.upcE, 14):
            // A reader that has already expanded it to UPC-A.
            full = cleaned
        case (.upcE, _):
            return nil
        case (_, 8), (_, 12), (_, 13), (_, 14):
            full = cleaned
        default:
            return nil
        }
        guard Self.hasValidCheckDigit(full) else { return nil }
        digits = String(repeating: "0", count: 14 - full.count) + full
    }

    public var description: String { digits }

    /// The code as it's usually printed: 8 digits for an EAN-8, 12 for a
    /// UPC-A, 13 for an EAN-13, otherwise all 14.
    public var displayCode: String {
        if digits.hasPrefix("000000") { return String(digits.dropFirst(6)) }
        if digits.hasPrefix("00") { return String(digits.dropFirst(2)) }
        if digits.hasPrefix("0") { return String(digits.dropFirst(1)) }
        return digits
    }

    /// Restricted circulation numbers: in-store codes (UPC number systems
    /// 2 and 4, EAN prefixes 20–29, and EAN-8 prefixes 0 and 2), such as a
    /// store's variable-weight meat or deli labels. They aren't unique
    /// between stores, so they're never looked up in bundled data.
    public var isRestrictedCirculation: Bool {
        if digits.hasPrefix("000000") {
            let first = digits[digits.index(digits.startIndex, offsetBy: 6)]
            return first == "0" || first == "2"
        }
        guard digits.hasPrefix("0") else { return false }
        let gtin13 = digits.dropFirst()
        return gtin13.hasPrefix("02") || gtin13.hasPrefix("04") || gtin13.hasPrefix("2")
    }

    public static func < (lhs: GTIN, rhs: GTIN) -> Bool { lhs.digits < rhs.digits }

    /// The GS1 check digit for `payload` (every digit but the check digit):
    /// weights 3 and 1 alternate from the right.
    public static func checkDigit(for payload: some StringProtocol) -> Int? {
        var sum = 0
        for (position, character) in payload.reversed().enumerated() {
            guard let value = character.wholeNumberValue else { return nil }
            sum += value * (position.isMultiple(of: 2) ? 3 : 1)
        }
        return (10 - sum % 10) % 10
    }

    static func hasValidCheckDigit(_ code: String) -> Bool {
        guard code.count >= 2, let last = code.last?.wholeNumberValue else { return false }
        return checkDigit(for: code.dropLast()) == last
    }

    /// The UPC-A (with its check digit) for a UPC-E's number system and
    /// six-digit body. Only number systems 0 and 1 have a UPC-E form.
    static func expandUPCE(numberSystem: Character, body: String) -> String? {
        guard numberSystem == "0" || numberSystem == "1", body.count == 6 else { return nil }
        let d = Array(body)
        let manufacturer: String
        let product: String
        switch d[5] {
        case "0", "1", "2":
            manufacturer = String([d[0], d[1], d[5], "0", "0"])
            product = String(["0", "0", d[2], d[3], d[4]])
        case "3":
            manufacturer = String([d[0], d[1], d[2], "0", "0"])
            product = String(["0", "0", "0", d[3], d[4]])
        case "4":
            manufacturer = String([d[0], d[1], d[2], d[3], "0"])
            product = String(["0", "0", "0", "0", d[4]])
        default:
            manufacturer = String([d[0], d[1], d[2], d[3], d[4]])
            product = String(["0", "0", "0", "0", d[5]])
        }
        let payload = String(numberSystem) + manufacturer + product
        guard let check = checkDigit(for: payload) else { return nil }
        return payload + String(check)
    }
}

extension GTIN: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let gtin = GTIN(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a GTIN: \(text)")
        }
        self = gtin
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(digits)
    }
}

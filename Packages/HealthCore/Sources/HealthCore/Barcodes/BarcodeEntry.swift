/// A barcode the user typed or corrected, from the digits printed under it.
public enum BarcodeEntry: Equatable, Sendable {
    /// A valid barcode.
    case barcode(GTIN)
    /// Something other than digits, spaces and dashes (or nothing at all).
    case notDigits
    /// A length no retail barcode has, with how many digits there were.
    case wrongLength(Int)
    /// The right length, but the check digit doesn't match, so at least one
    /// digit is wrong.
    case wrongDigit

    /// The lengths a printed barcode can have: EAN-8 or UPC-E, UPC-A, EAN-13
    /// and GTIN-14.
    public static let lengths = [8, 12, 13, 14]

    /// Reads typed or pasted text. Spaces and dashes are ignored, as
    /// packages print the digits in groups.
    ///
    /// Eight digits are an EAN-8 or a UPC-E, which look alike. A leading 0
    /// is read as a UPC-E when it's a valid one, because an EAN-8 starting
    /// with 0 is an in-store code; any other is an EAN-8 first.
    public init(_ text: String) {
        let digits = text.filter { !$0.isWhitespace && !"-–—".contains($0) }
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            self = .notDigits
            return
        }
        guard Self.lengths.contains(digits.count) else {
            self = .wrongLength(digits.count)
            return
        }
        let symbologies: [GTIN.Symbology] = if digits.count == 8 {
            digits.hasPrefix("0") ? [.upcE, .ean8] : [.ean8, .upcE]
        } else {
            [.unknown]
        }
        self = symbologies.lazy.compactMap { GTIN(digits, symbology: $0) }.first.map(BarcodeEntry.barcode) ?? .wrongDigit
    }
}

import Foundation

/// What a number field accepts as the user types, so the iPhone's decimal
/// pad can't make "1.2.3" or more decimal places than the field shows.
///
/// A field accepts empty text, or digits with grouping separators, then at
/// most one decimal separator followed by at most `maximumFractionDigits`
/// digits. A field with no fraction digits accepts no decimal separator.
/// An edit that would make anything else is refused, and the field keeps
/// its previous text.
public struct DecimalInput: Sendable, Equatable {
    public var decimalSeparator: String
    public var groupingSeparator: String
    public var maximumFractionDigits: Int

    public init(decimalSeparator: String = ".", groupingSeparator: String = ",", maximumFractionDigits: Int) {
        self.decimalSeparator = decimalSeparator
        self.groupingSeparator = groupingSeparator
        self.maximumFractionDigits = max(0, maximumFractionDigits)
    }

    /// The rule with `locale`'s separators.
    public init(locale: Locale, maximumFractionDigits: Int) {
        self.init(
            decimalSeparator: locale.decimalSeparator ?? ".",
            groupingSeparator: locale.groupingSeparator ?? ",",
            maximumFractionDigits: maximumFractionDigits
        )
    }

    /// Whether a field may hold `text`. Surrounding whitespace is ignored.
    public func accepts(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let parts = trimmed.components(separatedBy: decimalSeparator)
        guard parts.count <= 2 else { return false }
        let grouping = groupingSeparator
        let wholeAllowed: (Character) -> Bool = { $0.isWholeNumber || (!grouping.isEmpty && grouping.contains($0)) }
        guard parts[0].allSatisfy(wholeAllowed) else { return false }
        guard parts.count == 2 else { return true }
        let fraction = parts[1]
        return maximumFractionDigits > 0
            && fraction.count <= maximumFractionDigits
            && fraction.allSatisfy(\.isWholeNumber)
    }
}

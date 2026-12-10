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

    /// The text an edit from `old` to `new` leaves once the characters it
    /// may not add are dropped: `new` itself when the field accepts it.
    ///
    /// Only the inserted characters are checked, one by one, so a refused
    /// key doesn't take a later one with it. A field that puts back its old
    /// text after a refused key can be a keystroke behind the screen: when
    /// "." is refused in "3.5" and "2" arrives before "3.5" is back on
    /// screen, the edit is "3.5" to "3.5.2", which leaves "3.52", not
    /// "3.5". Text the field doesn't accept as `old` counts as empty.
    public func accepted(from old: String, to new: String) -> String {
        if accepts(new) { return new }
        let base = accepts(old) ? Array(old) : []
        let edited = Array(new)
        var prefix = 0
        while prefix < min(base.count, edited.count), base[prefix] == edited[prefix] {
            prefix += 1
        }
        var suffix = 0
        while suffix < min(base.count, edited.count) - prefix,
              base[base.count - 1 - suffix] == edited[edited.count - 1 - suffix] {
            suffix += 1
        }
        let tail = edited[(edited.count - suffix)...]
        var kept = Array(edited[..<prefix])
        for character in edited[prefix..<(edited.count - suffix)]
        where accepts(String(kept + [character] + tail)) {
            kept.append(character)
        }
        let result = String(kept + tail)
        return accepts(result) ? result : String(base)
    }
}

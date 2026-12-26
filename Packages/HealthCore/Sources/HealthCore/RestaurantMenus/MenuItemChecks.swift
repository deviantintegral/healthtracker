import Foundation

/// Why a menu item should be checked before it's used.
public enum MenuItemFlag: Hashable, Sendable {
    /// One of the label scanner's checks, run on the item's values per
    /// serving.
    case label(LabelFlag)
    case missingEnergy
    /// The row has numbers in fewer than half of its table's nutrient
    /// columns.
    case fewValues
    /// A nutrient's cell that is neither blank nor one amount of it: text,
    /// two numbers, a percentage, or a unit it isn't measured in.
    case notANumber(Nutrient, text: String)
    /// Another item has the same heading, name and serving, and other values.
    case sameName

    /// A short English explanation for the import preview, with energy in
    /// the user's unit (`energyUnit`), formatted for `locale`.
    public func message(energyUnit: EnergyUnit, locale: Locale = .autoupdatingCurrent) -> String {
        switch self {
        case .label(let flag):
            flag.message(energyUnit: energyUnit, locale: locale)
        case .missingEnergy:
            "No energy value was found."
        case .fewValues:
            "Most of this row’s nutrient values are missing."
        case .notANumber(let nutrient, let text):
            "The menu shows “\(text)” for \(nutrient.name), which can’t be read as an amount."
        case .sameName:
            "Another food in this section has the same name but different values."
        }
    }
}

/// The checks every menu item goes through.
enum MenuItemChecks {
    /// - Parameters:
    ///   - cells: the item's nutrient cells, as printed, and their columns'
    ///     units.
    ///   - isTableRow: whether the cells are a table's row, which should
    ///     fill most of its columns.
    static func flags(
        for item: RestaurantMenuItem, cells: [(nutrient: Nutrient, text: String?, unit: MenuColumnUnit?)], isTableRow: Bool
    ) -> [MenuItemFlag] {
        var flags: [MenuItemFlag] = []
        if item.nutrients[.energy] == nil { flags.append(.missingEnergy) }
        var amounts = 0
        var unread: [MenuItemFlag] = []
        for (nutrient, text, unit) in cells {
            guard let text else { continue }
            if MenuCell.amount(text, of: nutrient, unit: unit) != nil {
                amounts += 1
            } else if !MenuCell.isBlank(text) {
                unread.append(.notANumber(nutrient, text: text))
            }
        }
        if isTableRow, 2 * amounts < cells.count { flags.append(.fewValues) }
        flags += unread
        let label = NormalizedLabel(
            name: item.name, basis: item.labelBasis, nutrients: NutrientValues(item.nutrients))
        return flags + LabelChecker.check(label).map(MenuItemFlag.label)
    }
}

/// How a menu's cell reads.
enum MenuCell {
    private static let blanks: Set<String> = ["", "-", "–", "—", "n/a", "na", "tr", "trace"]

    /// Whether the cell stands for no value.
    static func isBlank(_ text: String) -> Bool {
        blanks.contains(text.trimmingCharacters(in: .whitespaces).lowercased())
    }

    private static let slashes: Set<Character> = ["/", "⁄", "∕", "／"]

    /// Whether the cell holds two numbers, such as two sizes ("300/600") or
    /// two units ("540 kcal / 2259 kJ").
    static func isTwoNumbers(_ text: String) -> Bool {
        guard text.contains(where: slashes.contains) else { return false }
        let parts = text.split(omittingEmptySubsequences: false, whereSeparator: slashes.contains)
        return parts.count == 2 && parts.allSatisfy { number($0.trimmingCharacters(in: .whitespaces)) != nil }
    }

    /// The cell's amount in the nutrient's own unit. Nil when it isn't one
    /// number, or is in a unit that can't be converted.
    /// - Parameter unit: the column's, for a cell that states none.
    static func amount(_ text: String, of nutrient: Nutrient, unit: MenuColumnUnit?) -> Double? {
        guard let read = number(text) else { return nil }
        guard let unit = read.unit ?? unit else { return read.value }
        return unit.amount(read.value, for: nutrient)
    }

    /// The cell's number, as `LabelNumber` reads it ("<1" is 1), and the
    /// unit written after it. Nil for anything else. A slash is never a
    /// fraction here: "300/600" is two sizes.
    static func number(_ text: String) -> (value: Double, unit: MenuColumnUnit?)? {
        // Most cells are plain digits, and parsing the rest is slow.
        if let value = plainNumber(text) { return (value, nil) }
        if text.contains(where: slashes.contains) { return nil }
        let (number, unitText) = LabelNormalizer.splitAmount(text)
        guard let value = plainNumber(number.trimmingCharacters(in: .whitespaces)) ?? LabelNumber.parse(number) else { return nil }
        if unitText.isEmpty { return (value, nil) }
        return MenuColumnMatcher.unit(forHeader: unitText).map { (value, $0) }
    }

    /// Digits with at most one point between them: "12", "0.5".
    private static func plainNumber(_ text: String) -> Double? {
        let parts = text.utf8.split(separator: UInt8(ascii: "."), omittingEmptySubsequences: false)
        let digits = UInt8(ascii: "0")...UInt8(ascii: "9")
        guard parts.count <= 2, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(digits.contains) }) else { return nil }
        return Double(text)
    }
}

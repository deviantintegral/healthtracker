import Foundation

/// One food's nutrient list, with every value still the text the page prints.
public struct MenuListItem: Codable, Hashable, Sendable {
    public struct Field: Codable, Hashable, Sendable {
        public var label: String
        /// A nutrient or the serving size.
        public var role: MenuColumnRole
        /// The unit the label states; nil means the value's own, or the
        /// nutrient's.
        public var unit: MenuColumnUnit?
        public var text: String
    }

    public var name: String
    public var fields: [Field]
}

/// Finds nutrient lists, the layout of a page about one food: lines that pair
/// a nutrient's name with its value, under the food's name.
public enum MenuNutrientListReader {
    /// A list has at least this many nutrients, energy among them.
    private static let minimumNutrients = 3

    /// Lines that sit over a list without naming its food.
    private static let captions: Set<String> = [
        "nutrition", "nutrition facts", "nutrition information", "nutritional information", "nutrition info",
        "valeur nutritive", "amount per serving", "daily value", "dv",
    ]

    /// The daily value after an amount: "8g (11 % DV)", "29 g 40%".
    private static var percentage: Regex<Substring> {
        /\s*(?:\(\s*<?\s*\d[\d.,]*\s*%[^)]*\)|<?\s*\d[\d.,]*\s*%\D*)\s*$/
    }

    private static func withoutPercentage(_ text: String) -> String {
        // Matching is slow, and most text has none.
        text.contains("%") ? text.replacing(percentage, with: "") : text
    }

    private struct List {
        var name: String?
        var fields: [MenuListItem.Field]
        /// The height of the list's text.
        var lineHeight: Double
    }

    public static func items(in document: MenuDocument) -> [MenuListItem] {
        var items: [MenuListItem] = []
        func close(_ list: List?) {
            guard let list, let name = list.name else { return }
            let nutrients = Set(list.fields.compactMap { field in
                if case .nutrient(let nutrient) = field.role { nutrient } else { nil }
            })
            guard nutrients.count >= minimumNutrients, nutrients.contains(.energy) else { return }
            items.append(MenuListItem(name: name, fields: list.fields))
        }

        for (_, runs) in Dictionary(grouping: document.runs, by: \.page).sorted(by: { $0.key < $1.key }) {
            var list: List?
            /// The lines since the list's last one.
            var others: [MenuTableCell] = []
            for line in MenuTablePage(runs: runs).lines {
                let cells = MenuTablePage.cells(of: line)
                let fields = fields(in: cells)
                var whole = cells[0]
                for cell in cells.dropFirst() { whole.append(cell) }
                guard !fields.isEmpty else {
                    // Values over or under their labels name nothing.
                    if !cells.allSatisfy(isAmountOrLabel) { others.append(whole) }
                    continue
                }
                // Another food's list starts under a heading, or repeats a
                // nutrient after other text.
                if let current = list,
                   others.contains(where: { isHeading($0, over: current.lineHeight) })
                    || (!others.isEmpty && fields.contains { field in current.fields.contains { $0.role == field.role } }) {
                    close(current)
                    list = nil
                }
                if list == nil {
                    list = List(name: name(in: others, over: whole), fields: [], lineHeight: whole.height)
                }
                list?.fields += fields
                others = []
            }
            close(list)
        }
        return items
    }

    private static func isCaption(_ cell: MenuTableCell) -> Bool {
        let words = foldedWords(cell.text)
        return cell.isNumber || captions.contains(words.joined(separator: " "))
            || words.contains { ["nutrition", "nutritional", "nutritionnelle", "nutritionnelles"].contains($0) }
    }

    private static func isAmountOrLabel(_ cell: MenuTableCell) -> Bool {
        if cell.isNumber { return true }
        let label = withoutPercentage(cell.text)
        guard foldedWords(label).count <= 3 else { return false }
        if case .nutrient = MenuColumnMatcher.role(forHeader: label) { return true }
        return false
    }

    private static func isHeading(_ cell: MenuTableCell, over lineHeight: Double) -> Bool {
        cell.height >= 1.1 * lineHeight && !isCaption(cell)
    }

    /// The nearest heading above a list's first line: taller text, or else
    /// the line directly above.
    private static func name(in others: [MenuTableCell], over first: MenuTableCell) -> String? {
        if let heading = others.last(where: { isHeading($0, over: first.height) }) { return heading.text }
        guard let above = others.last(where: { !isCaption($0) }),
              first.minY - above.maxY <= 1.5 * first.height else { return nil }
        return above.text
    }

    /// The names and values a line pairs. A line that begins with a value has
    /// each value before its name.
    private static func fields(in line: [MenuTableCell]) -> [MenuListItem.Field] {
        // A daily value in a cell of its own is neither.
        let cells = line.filter { !withoutPercentage($0.text).isEmpty }
        var valuesFirst = cells.first?.isNumber == true
        var fields: [MenuListItem.Field] = []
        var index = 0
        while index < cells.count {
            // After one large value and its name, a list with names first.
            if valuesFirst, isPairs(cells[index...]) { valuesFirst = false }
            let text = cells[index].text
            // "Calories 640" or "Fat: 31 g" in one cell, else the name's cell
            // and the value's beside it.
            if let field = field(inOneCell: text) {
                fields.append(field)
            } else if index + 1 < cells.count, !valuesFirst || cells[index].isNumber {
                let next = cells[index + 1].text
                if let field = valuesFirst ? field(label: next, value: text) : field(label: text, value: next) {
                    fields.append(field)
                    index += 1
                }
            }
            index += 1
        }
        return fields
    }

    /// Whether cells are names each followed by a value.
    private static func isPairs(_ cells: ArraySlice<MenuTableCell>) -> Bool {
        cells.count.isMultiple(of: 2) && cells.enumerated().allSatisfy { $1.isValue == !$0.isMultiple(of: 2) }
    }

    private static func field(inOneCell text: String) -> MenuListItem.Field? {
        // The name, then an amount, or two of them, which are flagged.
        let pair = #/
            (.*?[^\d\s<.,:]) \s*:?\s+
            (
                <?\s*\d[\d.,]*\s*(?:g|mg|mcg|µg|kcal|kJ|cal|mL)?
                (?:\s*[\/⁄]\s*\d[\d.,]*\s*(?:g|mg|mcg|µg|kcal|kJ|cal|mL)?)?
            )
            /#
        guard let match = withoutPercentage(text).wholeMatch(of: pair) else { return nil }
        return field(label: String(match.1), value: String(match.2))
    }

    private static func field(label: String, value: String) -> MenuListItem.Field? {
        let label = label.trimmingCharacters(in: CharacterSet(charactersIn: ": "))
        let value = withoutPercentage(value)
        let words = foldedWords(label)
        // Longer text is a sentence that happens to name a nutrient.
        guard words.count <= 5 else { return nil }
        let role = MenuColumnMatcher.role(forHeader: label)
        switch role {
        case .nutrient:
            // A name with a number in it has its own value, or isn't one.
            guard !label.contains(where: \.isNumber), !value.isEmpty, !value.contains("%"),
                  MenuCell.isBlank(value) || MenuCell.number(value) != nil || MenuCell.isTwoNumbers(value) else { return nil }
        case .servingSize:
            // "Servings per container" counts servings; it isn't a size.
            guard !words.contains("servings") else { return nil }
        default:
            return nil
        }
        return MenuListItem.Field(
            label: label, role: role, unit: MenuColumnMatcher.unit(forHeader: label), text: value)
    }
}

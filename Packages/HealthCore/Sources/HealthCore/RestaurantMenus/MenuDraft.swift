import Foundation

/// A menu as read from a document, before it's saved: what each column was
/// taken to hold, and the items that follow from that.
///
/// The draft keeps every row as printed, so changing what a column holds
/// recalculates the items without reading the document again.
public struct MenuDraft: Sendable {
    /// Who decided a column's role.
    public enum RoleSource: Hashable, Sendable {
        case rule, modelGuess, user
    }

    public struct Column: Hashable, Sendable {
        public let headerText: String
        public fileprivate(set) var role: MenuColumnRole
        public fileprivate(set) var roleSource: RoleSource
        /// The unit the column states; nil means the nutrient's own.
        public let unit: MenuColumnUnit?
        /// Whether a rule decided the column can't be used, such as salt. Only
        /// the user may choose a nutrient for it.
        public let isRefused: Bool

        /// Whether no rule knows the header and nobody has chosen a role.
        fileprivate var isUnrecognised: Bool { role == .notUsed && roleSource == .rule && !isRefused }
    }

    public struct Table: Hashable, Sendable {
        /// The data columns; the item names' column isn't one.
        public fileprivate(set) var columns: [Column]
        /// Each item row has one cell per column.
        public let rows: [MenuRawTable.Row]
    }

    /// A column of numbers no rule could name.
    public struct UnrecognisedHeader: Hashable, Sendable {
        public let headerText: String
        /// Up to three of the column's cells.
        public let samples: [String]
    }

    /// Empty when the document suggests no name.
    public let suggestedName: String
    public private(set) var tables: [Table]
    /// Nutrient lists, read when the document has no table.
    public let listItems: [MenuListItem]
    public private(set) var items: [RestaurantMenuItem] = []
    /// What to check, by item key. Items with nothing to check have no entry.
    public private(set) var flags: [String: [MenuItemFlag]] = [:]

    init(suggestedName: String, tables: [MenuRawTable], listItems: [MenuListItem]) {
        self.suggestedName = suggestedName
        self.tables = tables.map { table in
            Table(
                columns: table.columns.map {
                    Column(
                        headerText: $0.headerText, role: $0.role, roleSource: .rule, unit: $0.unit,
                        isRefused: $0.isRefused)
                },
                rows: table.rows)
        }
        self.listItems = listItems
        readItems()
    }

    /// The columns no rule knows whose cells are mostly numbers, once per
    /// header. Those a rule refuses aren't among them.
    public var unrecognisedHeaders: [UnrecognisedHeader] {
        var headers: [String] = []
        var cells: [String: [String]] = [:]
        for table in tables {
            for (index, column) in table.columns.enumerated()
            where column.isUnrecognised && !column.headerText.isEmpty {
                if cells[column.headerText] == nil { headers.append(column.headerText) }
                cells[column.headerText, default: []] += table.rows.compactMap { row in
                    guard case .item(_, let values) = row, let text = values[index], !MenuCell.isBlank(text)
                    else { return nil }
                    return text
                }
            }
        }
        return headers.compactMap { header in
            let values = cells[header] ?? []
            let numbers = values.filter { MenuCell.number($0) != nil }.count
            guard 2 * numbers > values.count else { return nil }
            return UnrecognisedHeader(headerText: header, samples: Array(values.prefix(3)))
        }
    }

    /// Changes what one column holds. Indices outside the draft do nothing.
    public mutating func setRole(_ role: MenuColumnRole, table: Int, column: Int, source: RoleSource = .user) {
        guard tables.indices.contains(table), tables[table].columns.indices.contains(column) else { return }
        tables[table].columns[column].role = role
        tables[table].columns[column].roleSource = source
        readItems()
    }

    /// Takes a model's guess for every column headed `header` that no rule
    /// knows and the user hasn't set. A nil guess changes nothing.
    public mutating func applySuggestion(_ nutrient: Nutrient?, forHeader header: String) {
        guard let nutrient else { return }
        for table in tables.indices {
            for column in tables[table].columns.indices {
                let current = tables[table].columns[column]
                if current.headerText == header, current.isUnrecognised {
                    tables[table].columns[column].role = .nutrient(nutrient)
                    tables[table].columns[column].roleSource = .modelGuess
                }
            }
        }
        readItems()
    }

    // MARK: - Items

    /// A cell with what's known about its column.
    private struct Value {
        var role: MenuColumnRole
        var source: RoleSource
        var unit: MenuColumnUnit?
        var text: String?

        /// Which of two columns for one nutrient to read first: the user's,
        /// then a rule's, then a guess, and kilocalories before kilojoules.
        var precedence: (Int, Int) {
            let rank = switch source {
            case .user: 0
            case .rule: 1
            case .modelGuess: 2
            }
            return (rank, unit == .kilojoules ? 1 : 0)
        }
    }

    private mutating func readItems() {
        /// Each with the key it would have alone.
        var items: [RestaurantMenuItem] = []
        var found: [[MenuItemFlag]] = []
        /// Where the items read so far are, by that key.
        var namesakes: [String: [Int]] = [:]

        func add(name: String, section: String?, values: [Value], isTableRow: Bool) {
            let item = Self.item(name: name, section: section, values: values)
            let others = namesakes[item.key] ?? []
            // A page can repeat the last rows of the one before.
            if others.contains(where: { items[$0].section == section && items[$0].nutrients == item.nutrients }) { return }
            namesakes[item.key] = others + [items.count]
            let cells = values.compactMap { value in
                if case .nutrient(let nutrient) = value.role {
                    (nutrient: nutrient, text: value.text, unit: value.unit)
                } else {
                    nil
                }
            }
            items.append(item)
            found.append(MenuItemChecks.flags(for: item, cells: cells, isTableRow: isTableRow))
        }

        var section: String?
        for table in tables {
            for row in table.rows {
                switch row {
                case .heading(let text):
                    section = text
                case .item(let name, let cells):
                    let values = zip(table.columns, cells).map { column, text in
                        Value(role: column.role, source: column.roleSource, unit: column.unit, text: text)
                    }
                    add(name: name, section: section, values: values, isTableRow: true)
                }
            }
        }
        for list in listItems {
            let values = list.fields.map { Value(role: $0.role, source: .rule, unit: $0.unit, text: $0.text) }
            // A list's item is named by its own heading.
            add(name: list.name, section: list.name, values: values, isTableRow: false)
        }
        // Nothing printed tells these apart.
        for others in namesakes.values where others.count > 1 {
            for (_, same) in Dictionary(grouping: others, by: { items[$0].section }) where same.count > 1 {
                for index in same { found[index].insert(.sameName, at: 0) }
            }
        }
        for (index, key) in RestaurantMenuItem.distinctKeys(for: items).enumerated() { items[index].key = key }
        self.items = items
        flags = Dictionary(uniqueKeysWithValues: zip(items.map(\.key), found).filter { !$1.isEmpty })
    }

    private static func item(name: String, section: String?, values: [Value]) -> RestaurantMenuItem {
        var nutrients: [Nutrient: Double] = [:]
        // `sorted` is stable, so the leftmost of equals comes first.
        for value in values.sorted(by: { $0.precedence < $1.precedence }) {
            guard case .nutrient(let nutrient) = value.role, nutrients[nutrient] == nil,
                  let text = value.text else { continue }
            nutrients[nutrient] = MenuCell.amount(text, of: nutrient, unit: value.unit)
        }
        let serving = values.first { $0.role == .servingSize && $0.source == .user }
            ?? values.first { $0.role == .servingSize }
        let size = serving.flatMap(Self.servingSize)
        return RestaurantMenuItem(
            name: name, section: section, servingText: size?.text, servingGrams: size?.grams,
            servingMilliliters: size?.milliliters, nutrients: nutrients)
    }

    /// The serving as printed, with the column's unit when the cell is only
    /// a number, and its weight or volume when a unit says so.
    private static func servingSize(_ value: Value) -> (text: String, grams: Double?, milliliters: Double?)? {
        guard var text = value.text, !MenuCell.isBlank(text) else { return nil }
        if LabelNumber.parse(text) != nil {
            switch value.unit {
            case .grams: text += " g"
            case .milliliters: text += " mL"
            default: break
            }
        }
        // On a label "100 g" is a basis for comparison; on a menu it's a size.
        return switch LabelBasisParser.parse(text) {
        case .per100Grams: (text, 100, nil)
        case .per100Milliliters: (text, nil, 100)
        case .serving(let size): (text, size.grams, size.milliliters)
        case nil: (text, nil, nil)
        }
    }
}

import Foundation

/// A nutrition table as read from a menu: its columns and its rows, with every
/// cell still the text the menu prints.
public struct MenuRawTable: Codable, Hashable, Sendable {
    /// A data column. The item names' column isn't one.
    public struct Column: Codable, Hashable, Sendable {
        /// The header's lines joined, without the units row.
        public var headerText: String
        /// Where the column's cells sit on the table's first page.
        public var xRange: ClosedRange<Double>
        public var role: MenuColumnRole
        /// The unit the header or the units row states; nil means the
        /// nutrient's own unit.
        public var unit: MenuColumnUnit?
        /// Whether a rule decided the column can't be used, such as salt,
        /// rather than none knowing its header.
        public var isRefused: Bool

        public init(
            headerText: String, xRange: ClosedRange<Double>, role: MenuColumnRole, unit: MenuColumnUnit? = nil,
            isRefused: Bool = false
        ) {
            self.headerText = headerText
            self.xRange = xRange
            self.role = role
            self.unit = unit
            self.isRefused = isRefused
        }
    }

    public enum Row: Codable, Hashable, Sendable {
        /// A section heading, for the items after it.
        case heading(String)
        /// `cells` has one entry per column, nil where the menu prints
        /// nothing.
        case item(name: String, cells: [String?])
    }

    public var columns: [Column]
    /// In reading order.
    public var rows: [Row]

    public init(columns: [Column], rows: [Row]) {
        self.columns = columns
        self.rows = rows
    }
}

/// Finds the nutrition tables in a menu's positioned text by fixed rules.
///
/// Everything is decided by where text sits, never by the order of the runs,
/// which PDFs don't keep. Every tolerance is a share of the text's height,
/// because PDFs and web pages use different units.
public enum MenuTableReader {
    public static func tables(in document: MenuDocument) -> [MenuRawTable] {
        var builder = MenuTableBuilder()
        for (_, runs) in Dictionary(grouping: document.runs, by: \.page).sorted(by: { $0.key < $1.key }) {
            builder.read(MenuTablePage(runs: runs))
        }
        return builder.finish()
    }
}

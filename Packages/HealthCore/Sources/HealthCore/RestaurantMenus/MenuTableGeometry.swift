import Foundation

/// A piece of text and its box: a run, or several joined.
struct MenuTableCell {
    private(set) var text: String
    /// A number, with or without a unit: "<1", "1,5", "1 200", "540 kcal".
    /// Kept, because every rule asks and reading one is slow.
    private(set) var isNumber: Bool
    var minX, maxX, minY, maxY: Double
    /// Whether this is a column's header under a title several share.
    private(set) var isUnderTitle = false

    init(_ run: PositionedText) {
        text = run.text.trimmingCharacters(in: .whitespaces)
        isNumber = Self.isNumber(text)
        minX = run.x
        maxX = run.x + run.width
        minY = run.y
        maxY = run.y + run.height
    }

    /// Joins another number of the same column on, apart from this one, so
    /// that the two don't read as one with grouped thousands.
    mutating func append(apart other: MenuTableCell) {
        text += " /"
        append(other)
    }

    var width: Double { maxX - minX }
    var height: Double { maxY - minY }
    var midX: Double { (minX + maxX) / 2 }
    var midY: Double { (minY + maxY) / 2 }

    func overlapX(_ other: MenuTableCell) -> Double { max(0, min(maxX, other.maxX) - max(minX, other.minX)) }

    /// Joins `other` on after this cell's text. A word split with a hyphen at
    /// a line's end ("CHOLES-", "TEROL") is rejoined.
    mutating func append(_ other: MenuTableCell, rejoiningHyphen: Bool = false) {
        if rejoiningHyphen, text.hasSuffix("-"), text.count > 1 {
            text = String(text.dropLast()) + other.text
        } else {
            text += " " + other.text
        }
        isNumber = Self.isNumber(text)
        minX = min(minX, other.minX)
        maxX = max(maxX, other.maxX)
        minY = min(minY, other.minY)
        maxY = max(maxY, other.maxY)
    }

    /// Puts a title printed over several columns before this header's text.
    /// The box stays the column's own.
    mutating func put(under title: MenuTableCell) {
        text = title.text + " " + text
        isUnderTitle = true
        isNumber = false
    }

    private static func isNumber(_ text: String) -> Bool {
        // Settles most text without the slow parsing in `MenuCell`.
        guard let first = text.first, first.isNumber || "<.,".contains(first), text.count <= 40 else { return false }
        // Two sizes in one cell are a value of their column, though not one
        // that can be read.
        if MenuCell.isTwoNumbers(text) { return true }
        let (number, unit) = LabelNormalizer.splitAmount(text)
        guard unit.isEmpty || MenuColumnMatcher.isUnit(unit) else { return false }
        return MenuCell.number(number) != nil || LabelNumber.parse(number) != nil
    }

    /// Text that stands in for a number a menu doesn't give.
    var isPlaceholder: Bool {
        ["-", "–", "—", "n/a", "na", "tr", "trace"].contains(text.lowercased())
    }

    /// What a data column's cell holds.
    var isValue: Bool { isNumber || isPlaceholder || isMark }

    /// An allergen or diet mark.
    var isMark: Bool {
        ["x", "✓", "✔", "•", "●", "*"].contains(text.lowercased())
    }
}

/// One page's text: upright lines, and runs rotated to read bottom to top.
struct MenuTablePage {
    /// Upright runs on one baseline, top to bottom; each line's runs left to
    /// right.
    var lines: [[MenuTableCell]] = []
    var rotated: [MenuTableCell] = []

    init(runs: [PositionedText]) {
        var upright: [MenuTableCell] = []
        var tall: [MenuTableCell] = []
        for run in runs {
            let cell = MenuTableCell(run)
            guard !cell.text.isEmpty else { continue }
            // Rotated text has a tall, narrow box. Short runs and numbers can
            // be taller than wide without being rotated.
            if cell.text.count >= 3, cell.height > cell.width * 1.2, !cell.isNumber {
                tall.append(cell)
            } else {
                upright.append(cell)
            }
        }
        // So can a short word such as "(3)", which has its line's height.
        let level = upright.filter { $0.width > $0.height }
        for cell in tall {
            let isOnLine = cell.text.count <= 4 && level.contains {
                abs($0.midY - cell.midY) <= 0.05 * cell.height && abs($0.height - cell.height) <= 0.05 * cell.height
            }
            if isOnLine { upright.append(cell) } else { rotated.append(cell) }
        }
        upright.sort { ($0.midY, $0.minX, $0.text) < ($1.midY, $1.minX, $1.text) }
        var anchor: MenuTableCell?
        for cell in upright {
            if let anchor, abs(cell.midY - anchor.midY) <= 0.5 * min(cell.height, anchor.height) {
                lines[lines.count - 1].append(cell)
            } else {
                lines.append([cell])
                anchor = cell
            }
        }
        lines = lines.map { $0.sorted { ($0.minX, $0.text) < ($1.minX, $1.text) } }
    }

    /// A line's runs joined into cells where they're about a space apart.
    /// Two numbers stay apart unless they're one with grouped thousands, so
    /// close columns don't run together. Values either side of one of
    /// `edges`, the table's column boundaries, always stay apart.
    static func cells(of line: [MenuTableCell], edges: [Double] = []) -> [MenuTableCell] {
        join(line) { cell, last, run in
            guard run.minX - last.maxX <= 0.55 * min(run.height, cell.height) else { return false }
            if last.isValue, run.isValue, edges.contains(where: { last.midX < $0 && $0 <= run.midX }) { return false }
            return !(cell.isNumber && run.isNumber) || isThousands(cell.text, run.text)
        }
    }

    /// A header line's cells. A unit in brackets ends its column's header, so
    /// what follows further off than a word does starts the next.
    static func headerCells(of line: [MenuTableCell]) -> [MenuTableCell] {
        join(line) { cell, last, run in
            let isUnit = last.text.hasPrefix("(") && last.text.hasSuffix(")") && MenuColumnMatcher.isUnit(last.text)
            return run.minX - last.maxX <= (isUnit ? 0.35 : 0.55) * min(run.height, cell.height)
                && !(cell.isNumber && run.isNumber)
        }
    }

    /// - Parameter joins: whether a run goes on from the cell before it, given
    ///   that cell and its last run.
    private static func join(
        _ line: [MenuTableCell], where joins: (_ cell: MenuTableCell, _ last: MenuTableCell, _ run: MenuTableCell) -> Bool
    ) -> [MenuTableCell] {
        var cells: [MenuTableCell] = []
        var last: MenuTableCell?
        for run in line {
            if let cell = cells.last, let last, joins(cell, last, run) {
                cells[cells.count - 1].append(run)
            } else {
                cells.append(run)
            }
            last = run
        }
        return cells
    }

    private static func isThousands(_ first: String, _ rest: String) -> Bool {
        first.wholeMatch(of: /[1-9]\d{0,2}/) != nil && rest.wholeMatch(of: /\d{3}/) != nil
    }
}

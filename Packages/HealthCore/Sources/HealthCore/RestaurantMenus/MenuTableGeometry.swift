import Foundation

/// A piece of text and its box: a run, or several joined.
struct MenuTableCell {
    var text: String
    var minX, maxX, minY, maxY: Double

    init(_ run: PositionedText) {
        text = run.text.trimmingCharacters(in: .whitespaces)
        minX = run.x
        maxX = run.x + run.width
        minY = run.y
        maxY = run.y + run.height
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
        minX = min(minX, other.minX)
        maxX = max(maxX, other.maxX)
        minY = min(minY, other.minY)
        maxY = max(maxY, other.maxY)
    }

    /// A number, with or without a unit: "<1", "1,5", "1 200", "540 kcal".
    var isNumber: Bool {
        if LabelNumber.parse(text) != nil { return true }
        let (number, unit) = LabelNormalizer.splitAmount(text)
        return !unit.isEmpty && MenuColumnMatcher.isUnit(unit) && LabelNumber.parse(number) != nil
    }

    /// Text that stands in for a number a menu doesn't give.
    var isPlaceholder: Bool {
        ["-", "–", "—", "n/a", "na", "tr", "trace"].contains(text.lowercased())
    }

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
        for run in runs {
            let cell = MenuTableCell(run)
            guard !cell.text.isEmpty else { continue }
            // Rotated text has a tall, narrow box. Short runs and numbers can
            // be taller than wide without being rotated.
            if cell.text.count >= 3, cell.height > cell.width * 1.2, !cell.isNumber {
                rotated.append(cell)
            } else {
                upright.append(cell)
            }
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
    /// close columns don't run together.
    static func cells(of line: [MenuTableCell]) -> [MenuTableCell] {
        var cells: [MenuTableCell] = []
        for run in line {
            if let last = cells.last, run.minX - last.maxX <= 0.55 * min(run.height, last.height),
               !(last.isNumber && run.isNumber) || isThousands(last.text, run.text) {
                cells[cells.count - 1].append(run)
            } else {
                cells.append(run)
            }
        }
        return cells
    }

    private static func isThousands(_ first: String, _ rest: String) -> Bool {
        first.wholeMatch(of: /[1-9]\d{0,2}/) != nil && rest.wholeMatch(of: /\d{3}/) != nil
    }
}

import Foundation

/// A header found on a page: its columns, left to right, and where it ends.
struct MenuTableHeader {
    var columns: [MenuTableCell]
    var units: [MenuColumnUnit?]
    var roles: [MenuColumnRole]
    var top: Double
    var bottom: Double
    /// The height of one line of the header's text.
    var lineHeight: Double
    /// The upright lines it uses, including a units row.
    var lines: Range<Int>

    var nutrientColumns: Int {
        roles.filter { if case .nutrient = $0 { true } else { false } }.count
    }

    /// A table is one only with at least this many nutrient columns, so prose
    /// that names a nutrient or two isn't taken for a header.
    static let minimumNutrientColumns = 3

    private init(columns: [MenuTableCell], top: Double, bottom: Double, lineHeight: Double, lines: Range<Int>) {
        self.columns = columns.sorted { ($0.minX, $0.text) < ($1.minX, $1.text) }
        self.units = self.columns.map { MenuColumnMatcher.unit(forHeader: $0.text) }
        self.roles = self.columns.map { MenuColumnMatcher.role(forHeader: $0.text) }
        self.top = top
        self.bottom = bottom
        self.lineHeight = lineHeight
        self.lines = lines
    }

    /// The headers of a page, top to bottom.
    static func find(in page: MenuTablePage) -> [MenuTableHeader] {
        var headers = rotated(in: page)
        var index = 0
        while index < page.lines.count {
            if !headers.contains(where: { $0.lines.contains(index) }), let header = upright(in: page, from: index) {
                headers.append(header)
                index = header.lines.upperBound
            } else {
                index += 1
            }
        }
        return headers.map { $0.readingUnits(in: page) }.sorted { $0.top < $1.top }
    }

    // MARK: Upright headers

    /// A header of one to three closely stacked lines starting at `start`.
    private static func upright(in page: MenuTablePage, from start: Int) -> MenuTableHeader? {
        var block: [[MenuTableCell]] = []
        for line in page.lines[start...].prefix(3) {
            let cells = MenuTablePage.cells(of: line)
            // Data rows and units rows aren't part of a header.
            guard cells.filter(\.isNumber).count < 2, !isUnitsRow(cells) else { break }
            if let above = block.last {
                let gap = cells.map(\.minY).min()! - above.map(\.maxY).max()!
                guard gap <= 0.8 * min(cells.map(\.height).min()!, above.map(\.height).min()!) else { break }
            }
            block.append(cells)
        }
        // A heading close above or below the header isn't part of it. One above
        // took a line the header may need, so the header is found from a line
        // further down.
        if block.count > 1, isHeading(block[0], beside: block.dropFirst()) || (block[0].count == 1 && block[1].count == 1) {
            return nil
        }
        while block.count > 1, isHeading(block[block.count - 1], beside: block.dropLast()) { block.removeLast() }
        guard !block.isEmpty else { return nil }

        let header = MenuTableHeader(
            columns: stack(block),
            top: block[0].map(\.minY).min()!,
            bottom: block[block.count - 1].map(\.maxY).max()!,
            lineHeight: median(block.flatMap { $0.map(\.height) }),
            lines: start..<(start + block.count))
        return header.nutrientColumns >= minimumNutrientColumns ? header : nil
    }

    /// One cell starting left of everything in the other lines.
    private static func isHeading(_ line: [MenuTableCell], beside others: some Sequence<[MenuTableCell]>) -> Bool {
        guard line.count == 1 else { return false }
        let rest = others.flatMap { $0 }
        return rest.count > 1 && line[0].minX < rest.map(\.minX).min()!
    }

    /// Joins stacked lines into one cell per column, building up from the
    /// bottom line. A cell over several columns is a group title, not part of
    /// any one column's header.
    private static func stack(_ block: [[MenuTableCell]]) -> [MenuTableCell] {
        var columns = block[block.count - 1]
        for line in block.dropLast().reversed() {
            for cell in line {
                let under = columns.indices.filter { columns[$0].overlapX(cell) > 0 }
                if under.isEmpty {
                    columns.append(cell)
                } else if under.count == 1 {
                    var joined = cell
                    joined.append(columns[under[0]], rejoiningHyphen: true)
                    columns[under[0]] = joined
                }
            }
        }
        return columns
    }

    // MARK: Rotated headers

    /// Headers written in rotated text. Each run reads bottom to top, so words
    /// of one rotated line stack upwards, and a header's second line sits to
    /// the right of its first.
    private static func rotated(in page: MenuTablePage) -> [MenuTableHeader] {
        // Runs that nearly touch vertically belong to one header band.
        var bands: [[MenuTableCell]] = []
        var bottom = -Double.infinity
        for cell in page.rotated.sorted(by: { ($0.minY, $0.minX, $0.text) < ($1.minY, $1.minX, $1.text) }) {
            if cell.minY - bottom <= 1.5 * cell.width {
                bands[bands.count - 1].append(cell)
            } else {
                bands.append([cell])
            }
            bottom = max(bottom, cell.maxY)
        }
        return bands.compactMap { header(of: $0, in: page) }
    }

    private static func header(of band: [MenuTableCell], in page: MenuTablePage) -> MenuTableHeader? {
        let thickness = median(band.map(\.width))
        var top = band.map(\.minY).min()!
        let bottom = band.map(\.maxY).max()!

        // Upright text beside the band: short words of a rotated line, and
        // headers printed level.
        var words = band
        var level: [MenuTableCell] = []
        var used: [Int] = []
        for (index, line) in page.lines.enumerated() {
            let cells = MenuTablePage.cells(of: line)
            let middle = cells[0].midY
            guard middle > top, middle < bottom + thickness, !isUnitsRow(cells),
                  cells.filter(\.isNumber).count < 2 else { continue }
            used.append(index)
            for cell in cells {
                if band.contains(where: { $0.overlapX(cell) > 0.5 * cell.width && cell.width <= 1.5 * $0.width }) {
                    words.append(cell)
                } else {
                    level.append(cell)
                }
            }
        }

        // Words into rotated lines.
        var lines: [[MenuTableCell]] = []
        for word in words.sorted(by: { ($0.midX, $0.minY, $0.text) < ($1.midX, $1.minY, $1.text) }) {
            if let anchor = lines.last?.first, word.overlapX(anchor) > 0.5 * min(word.width, anchor.width) {
                lines[lines.count - 1].append(word)
            } else {
                lines.append([word])
            }
        }
        // Lines side by side into columns, first line leftmost.
        var columns: [MenuTableCell] = []
        for line in lines {
            let fromBottom = line.sorted { $0.maxY > $1.maxY }
            var text = fromBottom[0]
            for word in fromBottom.dropFirst() { text.append(word, rejoiningHyphen: true) }
            if let last = columns.last, text.minX - last.maxX < 0.8 * min(thickness, text.width) {
                columns[columns.count - 1].append(text, rejoiningHyphen: true)
            } else {
                columns.append(text)
            }
        }
        for cell in level {
            if let index = columns.indices.first(where: { columns[$0].overlapX(cell) > 0 }) {
                columns[index].append(cell)
            } else {
                columns.append(cell)
            }
            top = min(top, cell.minY)
        }

        let range = (used.first ?? 0)..<(used.last.map { $0 + 1 } ?? 0)
        let header = MenuTableHeader(columns: columns, top: top, bottom: bottom, lineHeight: thickness, lines: range)
        return header.nutrientColumns >= minimumNutrientColumns ? header : nil
    }

    // MARK: Units

    static func isUnitsRow(_ cells: [MenuTableCell]) -> Bool {
        let units = cells.filter { MenuColumnMatcher.isUnit($0.text) }.count
        // The name column may have a label of its own beside the units.
        return units >= 2 && cells.count - units <= 1
    }

    /// Takes a row of units directly under the header as its columns' units.
    private func readingUnits(in page: MenuTablePage) -> MenuTableHeader {
        guard let index = page.lines.indices.first(where: { page.lines[$0][0].midY > bottom }) else { return self }
        let cells = MenuTablePage.cells(of: page.lines[index])
        guard Self.isUnitsRow(cells), cells[0].minY - bottom <= 2 * cells[0].height else { return self }

        var header = self
        for cell in cells where MenuColumnMatcher.isUnit(cell.text) {
            let distances = header.columns.indices.map { (abs(header.columns[$0].midX - cell.midX), $0) }
            guard let column = distances.min(by: { $0.0 < $1.0 })?.1 else { continue }
            let text = header.columns[column].text + " " + cell.text
            header.units[column] = MenuColumnMatcher.unit(forHeader: text)
            header.roles[column] = MenuColumnMatcher.role(forHeader: text)
        }
        header.bottom = cells.map(\.maxY).max()!
        header.lines = (lines.isEmpty ? index : lines.lowerBound)..<(index + 1)
        return header
    }
}

func median(_ values: [Double]) -> Double {
    values.isEmpty ? 0 : values.sorted()[values.count / 2]
}

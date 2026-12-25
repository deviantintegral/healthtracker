import Foundation

/// A header found on a page: its columns, left to right, and where it ends.
struct MenuTableHeader {
    var columns: [MenuTableCell]
    var units: [MenuColumnUnit?]
    var readings: [MenuColumnMatcher.Reading]
    var top: Double
    var bottom: Double
    /// The height of one line of the header's text.
    var lineHeight: Double
    /// The upright lines it uses, including a units row.
    var lines: Range<Int>

    /// Refused ones and those under a percent-daily-value title count:
    /// they're a nutrition table's all the same.
    var nutrientColumns: Int {
        zip(columns, readings).count { $0.isUnderTitle || $1.namesNutrient }
    }

    /// A table is one only with at least this many nutrient columns, so prose
    /// that names a nutrient or two isn't taken for a header.
    static let minimumNutrientColumns = 3

    private init(columns: [MenuTableCell], top: Double, bottom: Double, lineHeight: Double, lines: Range<Int>) {
        self.columns = columns.sorted { ($0.minX, $0.text) < ($1.minX, $1.text) }
        self.units = self.columns.map { MenuColumnMatcher.unit(forHeader: $0.text) }
        self.readings = self.columns.map { MenuColumnMatcher.reading(forHeader: $0.text) }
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
            let cells = MenuTablePage.headerCells(of: line)
            // Data rows and units rows aren't part of a header, and "Fat (11 %
            // DV)" is a value's label.
            guard cells.filter(\.isNumber).count < 2, !isUnitsRow(cells),
                  !cells.contains(where: { $0.text.contains(/\d\s*%/) }) else { break }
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
        // Too little text for a header, which saves matching it.
        guard block.map(\.count).reduce(0, +) >= minimumNutrientColumns else { return nil }

        var columns = stack(block, lines: page.lines[start...])
        var top = block[0].map(\.minY).min()!
        let isTitled = putUnderTitles(above: &top, in: page, columns: &columns)
        let header = MenuTableHeader(
            columns: columns,
            top: top,
            bottom: block[block.count - 1].map(\.maxY).max()!,
            lineHeight: median(block.flatMap { $0.map(\.height) }),
            lines: (isTitled ? start - 1 : start)..<(start + block.count))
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
    /// any one column's header, or the headers of columns that nearly touch.
    private static func stack(_ block: [[MenuTableCell]], lines: ArraySlice<[MenuTableCell]>) -> [MenuTableCell] {
        var columns = block[block.count - 1]
        for (line, runs) in zip(block, lines).dropLast().reversed() {
            for cell in line {
                if putUnder(cell, of: line, columns: &columns) { continue }
                let under = columns.indices.filter { columns[$0].overlapX(cell) > 0 }
                    .sorted { columns[$0].minX < columns[$1].minX }
                if under.isEmpty {
                    columns.append(cell)
                    continue
                }
                let parts = under.count == 1 ? [cell] : split(cell, of: runs, over: under.map { columns[$0] })
                for (index, part) in zip(under, parts) {
                    var joined = part
                    joined.append(columns[index], rejoiningHyphen: true)
                    columns[index] = joined
                }
            }
        }
        return columns
    }

    /// Splits a cell into one part per column under it, left to right, where
    /// its words stand a little further apart than words do. Empty when it
    /// can't be.
    private static func split(
        _ cell: MenuTableCell, of line: [MenuTableCell], over columns: [MenuTableCell]
    ) -> [MenuTableCell] {
        var parts: [MenuTableCell] = []
        var last: MenuTableCell?
        for run in line where run.minX >= cell.minX && run.maxX <= cell.maxX {
            if let last, run.minX - last.maxX <= 0.35 * min(run.height, last.height) {
                parts[parts.count - 1].append(run)
            } else {
                parts.append(run)
            }
            last = run
        }
        let isOneEach = parts.count == columns.count && parts.indices.allSatisfy { i in
            columns.indices.allSatisfy { (parts[i].overlapX(columns[$0]) > 0) == ($0 == i) }
        }
        return isOneEach ? parts : []
    }

    // MARK: Percent daily value titles

    /// Nutrients whose bare numbers are often percentages.
    private static let vitaminsAndMinerals: Set<Nutrient> = [
        .vitaminA, .vitaminC, .vitaminD, .calcium, .iron, .potassium,
    ]

    /// Puts a percent-daily-value title before the header of every column
    /// it's over, so that none of their percentages is read as an amount.
    /// False when `title` isn't one, or is over fewer columns than `minimum`.
    /// - Parameters:
    ///   - line: the line the title is on.
    ///   - minimum: 2 where a title over one column is joined to its header
    ///     as any other text is.
    private static func putUnder(
        _ title: MenuTableCell, of line: [MenuTableCell], columns: inout [MenuTableCell], minimum: Int = 2
    ) -> Bool {
        guard MenuColumnMatcher.isPercentTitle(title.text) else { return false }
        let order = columns.indices.sorted { columns[$0].minX < columns[$1].minX }
        let over = order.indices.filter { columns[order[$0]].overlapX(title) > 0 }
        // A title centred over an even number of columns can be over none.
        let middle = order.count { columns[$0].midX < title.midX }
        var first = over.first ?? middle
        var end = over.last.map { $0 + 1 } ?? middle

        // The title is often narrower than the columns it's for. Beside them,
        // a vitamin or mineral with no unit and no title of its own can't be
        // told from one of them.
        func isUnder(_ position: Int) -> Bool {
            guard order.indices.contains(position) else { return false }
            let column = columns[order[position]]
            guard case .nutrient(let nutrient) = MenuColumnMatcher.role(forHeader: column.text) else { return false }
            return vitaminsAndMinerals.contains(nutrient) && MenuColumnMatcher.unit(forHeader: column.text) == nil
                && !line.contains { $0.overlapX(column) > 0 }
        }
        while isUnder(first - 1) { first -= 1 }
        while isUnder(end) { end += 1 }
        // Energy has no daily value, so text over it as well is a note.
        guard end - first >= (over.isEmpty ? 1 : minimum),
              !order[first..<end].contains(where: { MenuColumnMatcher.role(forHeader: columns[$0].text) == .nutrient(.energy) })
        else { return false }
        for position in first..<end { columns[order[position]].put(under: title) }
        return true
    }

    /// Finds such titles on the line above a header, which can be further off
    /// than a header's own lines are, and moves `top` up to them.
    private static func putUnderTitles(
        above top: inout Double, in page: MenuTablePage, columns: inout [MenuTableCell]
    ) -> Bool {
        guard let line = page.lines.last(where: { $0.map(\.maxY).max()! <= top }) else { return false }
        let cells = MenuTablePage.headerCells(of: line)
        guard cells.filter(\.isNumber).count < 2, top - cells.map(\.maxY).max()! <= 2 * cells[0].height else { return false }
        var isTitled = false
        for cell in cells where putUnder(cell, of: cells, columns: &columns, minimum: 1) { isTitled = true }
        if isTitled { top = cells.map(\.minY).min()! }
        return isTitled
    }

    // MARK: Rotated headers

    /// Headers written in rotated text. Each run reads bottom to top, so words
    /// of one rotated line stack upwards, and a header's second line sits to
    /// the right of its first.
    private static func rotated(in page: MenuTablePage) -> [MenuTableHeader] {
        // A header has turned text side by side. A lone name turned up the
        // page's edge belongs to the rows it's beside.
        var side: [MenuTableCell] = [], alone: [MenuTableCell] = []
        for run in page.rotated {
            let isPaired = page.rotated.contains { $0.overlapX(run) == 0 && min($0.maxY, run.maxY) > max($0.minY, run.minY) }
            if isPaired { side.append(run) } else { alone.append(run) }
        }
        // More words of one of the header's lines, such as its unit.
        side += alone.filter { run in
            side.contains { $0.overlapX(run) > 0 && max($0.minY, run.minY) - min($0.maxY, run.maxY) <= 1.5 * run.width }
        }
        // Runs that nearly touch vertically belong to one header band.
        var bands: [[MenuTableCell]] = []
        var bottom = -Double.infinity
        for cell in side.sorted(by: { ($0.minY, $0.minX, $0.text) < ($1.minY, $1.minX, $1.text) }) {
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
            guard line.contains(where: { $0.midY > top && $0.midY < bottom }) else { continue }
            // A unit or a short word of a rotated line. Those of close columns
            // are level with one another, so they're told apart by run.
            func isTurned(_ run: MenuTableCell) -> Bool {
                !run.isValue && band.contains { $0.overlapX(run) > 0.5 * run.width && run.width <= 1.5 * $0.width }
            }
            let turned = line.filter(isTurned)
            let cells = MenuTablePage.headerCells(of: line.filter { !isTurned($0) })
            let isLevel = !cells.isEmpty && !isUnitsRow(cells) && cells.filter(\.isNumber).count < 2
            guard isLevel || !turned.isEmpty else { continue }
            used.append(index)
            words += turned
            if isLevel { level += cells }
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
            if putUnder(cell, of: level, columns: &columns) {
                top = min(top, cell.minY)
                continue
            }
            if let index = columns.indices.first(where: { columns[$0].overlapX(cell) > 0 }) {
                columns[index].append(cell)
            } else {
                columns.append(cell)
            }
            top = min(top, cell.minY)
        }

        _ = putUnderTitles(above: &top, in: page, columns: &columns)
        let range = (used.first ?? 0)..<(used.last.map { $0 + 1 } ?? 0)
        let header = MenuTableHeader(columns: columns, top: top, bottom: bottom, lineHeight: thickness, lines: range)
        return header.nutrientColumns >= minimumNutrientColumns ? header : nil
    }

    // MARK: Units

    static func isUnitsRow(_ cells: [MenuTableCell]) -> Bool {
        guard let first = cells.firstIndex(where: { MenuColumnMatcher.isUnit($0.text) }),
              let last = cells.lastIndex(where: { MenuColumnMatcher.isUnit($0.text) }) else { return false }
        // The name column may have a label of its own before the units, and a
        // legend may follow them. Between them, other text is a header's.
        return last > first && first <= 1 && last >= cells.count - 2
            && cells[first...last].allSatisfy { MenuColumnMatcher.isUnit($0.text) }
    }

    /// Takes a row of units directly under the header as its columns' units.
    private func readingUnits(in page: MenuTablePage) -> MenuTableHeader {
        // A label for the names' column can come between them.
        let below = page.lines.indices.filter { page.lines[$0][0].midY > bottom }.prefix(2)
        guard let index = below.first(where: { Self.isUnitsRow(MenuTablePage.headerCells(of: page.lines[$0])) }) else { return self }
        let cells = MenuTablePage.headerCells(of: page.lines[index])
        var end = bottom
        for line in page.lines[below[below.startIndex]..<index] {
            let label = MenuTablePage.cells(of: line)
            guard label.count == 1, MenuColumnMatcher.role(forHeader: label[0].text) == .itemName else { return self }
            end = label[0].maxY
        }
        guard cells[0].minY - end <= 2 * cells[0].height else { return self }

        var header = self
        for cell in cells where MenuColumnMatcher.isUnit(cell.text) {
            let distances = header.columns.indices.map { (abs(header.columns[$0].midX - cell.midX), $0) }
            guard let column = distances.min(by: { $0.0 < $1.0 })?.1 else { continue }
            let text = header.columns[column].text + " " + cell.text
            header.units[column] = MenuColumnMatcher.unit(forHeader: text)
            header.readings[column] = MenuColumnMatcher.reading(forHeader: text)
        }
        header.bottom = cells.map(\.maxY).max()!
        header.lines = (lines.isEmpty ? index : lines.lowerBound)..<(index + 1)
        return header
    }
}

func median(_ values: [Double]) -> Double {
    values.isEmpty ? 0 : values.sorted()[values.count / 2]
}

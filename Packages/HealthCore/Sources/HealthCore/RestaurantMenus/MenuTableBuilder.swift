import Foundation

/// Builds tables page by page: a header opens or continues a table, and the
/// lines after it become its rows.
struct MenuTableBuilder {
    /// A line below a header, split into its name and its columns' cells.
    private struct Line {
        var name: MenuTableCell?
        var cells: [String?]
        var whole: MenuTableCell
        /// Set when the line is an item's row.
        var isItem: Bool
    }

    private enum Entry {
        case heading(MenuTableCell)
        case item(name: [MenuTableCell], cells: [String?], line: MenuTableCell)

        var isItem: Bool {
            if case .item = self { true } else { false }
        }
    }

    private struct Table {
        var columns: [MenuRawTable.Column]
        var entries: [Entry] = []
    }

    /// The column boundaries of the header in force.
    private struct Layout {
        /// One more than the columns: column i spans edges i to i + 1.
        var edges: [Double]
    }

    private var tables: [Table] = []
    private var layout: Layout?
    private var pending: [[MenuTableCell]] = []

    mutating func finish() -> [MenuRawTable] {
        tables.compactMap { table in
            var entries = table.entries
            while case .heading? = entries.last { entries.removeLast() }
            let nameEdges = entries.compactMap { entry -> Double? in
                if case .item(let name, _, _) = entry { name[0].minX } else { nil }
            }
            guard !nameEdges.isEmpty else { return nil }
            let usual = Self.mostCommon(nameEdges)
            let rows = entries.map { entry -> MenuRawTable.Row in
                switch entry {
                case .heading(let cell):
                    return .heading(cell.text)
                case .item(let name, let cells, let line):
                    let text = name.sorted { $0.minY < $1.minY }.map(\.text).joined(separator: " ")
                    return .item(name: text, cells: cells, indented: name[0].minX - usual > 0.5 * line.height)
                }
            }
            return MenuRawTable(columns: table.columns, rows: rows)
        }
    }

    mutating func read(_ page: MenuTablePage) {
        var headers = MenuTableHeader.find(in: page)[...]
        var lines: [[MenuTableCell]] = []
        var index = 0
        while index < page.lines.count || !headers.isEmpty {
            if let header = headers.first,
               index >= page.lines.count || header.lines.contains(index) || page.lines[index][0].midY > header.top {
                headers.removeFirst()
                let heading = headingAbove(header, in: &lines)
                add(lines, beforeHeader: true)
                lines = []
                start(header, in: page, from: max(index, header.lines.upperBound))
                if let heading { tables[tables.count - 1].entries.append(.heading(heading)) }
                index = max(index, header.lines.upperBound)
                // Lines level with the header but not part of it.
                while index < page.lines.count, page.lines[index][0].midY <= header.bottom { index += 1 }
            } else {
                lines.append(page.lines[index])
                index += 1
            }
        }
        add(lines, beforeHeader: false)
    }

    /// Takes the section heading printed directly above a header, as web
    /// pages with a table per section do.
    private func headingAbove(_ header: MenuTableHeader, in lines: inout [[MenuTableCell]]) -> MenuTableCell? {
        guard let line = lines.last else { return nil }
        let cells = MenuTablePage.cells(of: line)
        guard cells.count == 1, !cells[0].isNumber, cells[0].minX < header.columns[0].maxX,
              header.top - cells[0].maxY <= 1.5 * header.lineHeight else { return nil }
        lines.removeLast()
        return cells[0]
    }

    /// Opens `header`'s table, or continues the last one when its columns are
    /// the same.
    private mutating func start(_ header: MenuTableHeader, in page: MenuTablePage, from index: Int) {
        // The names' column isn't a data column: one headed as such, or one
        // whose rows hold long text.
        var first = 0
        while first < header.columns.count - 1 {
            let column = header.columns[first]
            if header.roles[first] == .itemName {
                first += 1
            } else if header.roles[first] == .notUsed, holdsNames(column, in: page.lines[min(index, page.lines.count)...]) {
                first += 1
            } else {
                break
            }
        }
        let columns = Array(header.columns[first...])
        let gaps = zip(columns, columns.dropFirst()).map { $1.minX - $0.maxX }
        let margin = max(median(gaps), header.lineHeight) / 2
        var edges = [columns[0].minX - margin]
        if first > 0 { edges[0] = max(edges[0], (header.columns[first - 1].maxX + columns[0].minX) / 2) }
        edges += zip(columns, columns.dropFirst()).map { ($0.maxX + $1.minX) / 2 }
        edges.append(columns[columns.count - 1].maxX + margin)
        for i in 1..<edges.count { edges[i] = max(edges[i], edges[i - 1]) }
        layout = Layout(edges: edges)

        let read = columns.indices.map { i in
            MenuRawTable.Column(
                headerText: columns[i].text, xRange: edges[i]...edges[i + 1],
                role: header.roles[first + i], unit: header.units[first + i])
        }
        if tables.last?.columns.map(\.role) != read.map(\.role) {
            tables.append(Table(columns: read))
        }
    }

    private func holdsNames(_ column: MenuTableCell, in lines: ArraySlice<[MenuTableCell]>) -> Bool {
        let under = lines.flatMap { MenuTablePage.cells(of: $0) }.filter { $0.overlapX(column) > 0 }
        let long = under.filter { !$0.isNumber && !$0.isPlaceholder && $0.text.count > 3 }
        return !under.isEmpty && 2 * long.count > under.count
    }

    /// Splits a line at the columns. Nil for a line with nothing to keep: only
    /// allergen marks.
    private func split(_ line: [MenuTableCell], layout: Layout) -> Line? {
        let count = layout.edges.count - 1
        var name: MenuTableCell?
        var cells = [String?](repeating: nil, count: count)
        var values = 0, numbers = 0, placeholders = 0, words = 0
        let all = MenuTablePage.cells(of: line)
        var whole = all[0]
        for cell in all.dropFirst() { whole.append(cell) }

        for cell in all {
            if cell.midX < layout.edges[0] || (!cell.isNumber && !cell.isPlaceholder && !cell.isMark && cell.minX < layout.edges[0]) {
                if name == nil { name = cell } else { name?.append(cell) }
                continue
            }
            let overlaps = (0..<count).map { min(cell.maxX, layout.edges[$0 + 1]) - max(cell.minX, layout.edges[$0]) }
            guard let column = overlaps.indices.max(by: { overlaps[$0] < overlaps[$1] }), overlaps[column] > 0 else { continue }
            cells[column] = cells[column].map { $0 + " " + cell.text } ?? cell.text
            values += 1
            if cell.isNumber { numbers += 1 } else if cell.isPlaceholder { placeholders += 1 } else if !cell.isMark { words += 1 }
        }
        // A sentence running across the columns, such as a footnote with a
        // number in it, is text, not a row. A serving size such as "1 cup" is
        // the one text cell a row normally has.
        let isItem = (numbers > 0 && words <= numbers) || (placeholders >= 2 && words == 0)
        if !isItem, values > 0, words == 0 { return nil }
        return Line(name: name, cells: cells, whole: whole, isItem: isItem)
    }

    /// Adds one page's lines between headers to the table in force.
    private mutating func add(_ lines: [[MenuTableCell]], beforeHeader: Bool) {
        guard let layout, !tables.isEmpty else { return }
        let split = lines.compactMap { split($0, layout: layout) }

        // Text close above or below an item, in the name column, is the rest
        // of a wrapped name; other text is a heading.
        var owner = [Int: Int]()
        for (index, line) in split.enumerated() where !line.isItem && line.whole.maxX <= layout.edges[1] {
            var best: (distance: Double, item: Int)?
            // Follow the chain of wrapped lines in each direction.
            for step in [-1, 1] {
                var last = line.whole
                var next = index + step
                while split.indices.contains(next) {
                    let other = split[next]
                    guard isWrap(last, other.whole) else { break }
                    if other.isItem {
                        let distance = abs(other.whole.midY - last.midY)
                        if best == nil || distance < best!.distance { best = (distance, next) }
                        break
                    }
                    last = other.whole
                    next += step
                }
            }
            if let best { owner[index] = best.item }
        }

        var entries: [Entry] = []
        for (index, line) in split.enumerated() {
            if line.isItem {
                var name = line.name.map { [$0] } ?? []
                name += owner.filter { $0.value == index }.keys.sorted().map { split[$0].whole }
                // A page number or a total without a name isn't an item.
                if !name.isEmpty {
                    name.sort { ($0.minY, $0.minX) < ($1.minY, $1.minX) }
                    entries.append(.item(name: name, cells: line.cells, line: line.whole))
                }
            } else if owner[index] == nil {
                entries.append(.heading(line.whole))
            }
        }
        // With no row above it, text over a header is the page's title.
        if beforeHeader, !entries.contains(where: \.isItem) { return }
        // Text left far below a page's last row is a footnote, not the heading
        // of rows on the next page.
        trimFootnotes(&entries)
        tables[tables.count - 1].entries += entries
    }

    /// Whether two lines of the same size sit about a line apart, closer than
    /// two rows do.
    private func isWrap(_ first: MenuTableCell, _ second: MenuTableCell) -> Bool {
        let height = min(first.height, second.height)
        return abs(first.height - second.height) <= 0.2 * height && abs(first.midY - second.midY) <= 1.5 * height
    }

    private func trimFootnotes(_ entries: inout [Entry]) {
        guard let last = entries.lastIndex(where: \.isItem),
              case .item(_, _, let row) = entries[last] else { return }
        let footnotes = entries[(last + 1)...].drop { entry in
            if case .heading(let cell) = entry { cell.minY - row.maxY <= 3 * row.height } else { false }
        }
        entries.removeLast(footnotes.count)
    }

    private static func mostCommon(_ values: [Double]) -> Double {
        let counts = Dictionary(grouping: values) { $0.rounded() }
        let best = counts.max { ($0.value.count, -$0.key) < ($1.value.count, -$1.key) }
        return best?.value.min() ?? 0
    }
}

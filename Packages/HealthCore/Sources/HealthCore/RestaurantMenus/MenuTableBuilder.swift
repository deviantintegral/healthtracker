import Foundation

/// Builds tables page by page: a header opens or continues a table, and the
/// lines after it become its rows.
struct MenuTableBuilder {
    /// A line below a header, split into its name and its columns' cells.
    private struct Line {
        /// The runs in the names' column, left to right.
        var name: [MenuTableCell]
        var cells: [String?]
        var whole: MenuTableCell
        /// The height of the line's text; a line's runs can sit a little off
        /// one another, so `whole` is taller.
        var height: Double
        /// Set when the line is an item's row.
        var isItem: Bool
        /// Whether some of the line is in the data columns.
        var hasData: Bool

        var nameCell: MenuTableCell? { MenuTableBuilder.joined(name) }
        /// The text that names something: the row's name, or the line.
        var text: MenuTableCell { nameCell ?? whole }
    }

    private struct Item {
        /// The name's runs on the values' own line.
        var name: [MenuTableCell]
        /// The other lines of a wrapped name.
        var wraps: [MenuTableCell]
        var cells: [String?]
        var line: MenuTableCell
        /// The page the row is on, counted from the first.
        var page: Int
    }

    private enum Entry {
        case heading(MenuTableCell)
        case item(Item)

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

    private static func joined(_ cells: [MenuTableCell]) -> MenuTableCell? {
        guard var whole = cells.first else { return nil }
        for cell in cells.dropFirst() { whole.append(cell) }
        return whole
    }

    private var tables: [Table] = []
    private var layout: Layout?
    /// What the last header calls the names' column, which can be the menu's
    /// or the section's name.
    private var title: String?
    private var page = 0
    /// The height of the last items' names.
    private var nameHeight: Double?

    mutating func finish() -> [MenuRawTable] {
        tables.compactMap { table in
            var entries = table.entries
            while case .heading? = entries.last { entries.removeLast() }
            let items = entries.compactMap { entry -> Item? in
                if case .item(let item) = entry { item } else { nil }
            }
            guard !items.isEmpty else { return nil }
            // Pages can set the names' column differently.
            let sizes = Dictionary(grouping: items, by: \.page).compactMapValues(Self.sizeColumn)
            /// The dish whose sizes are being listed.
            var dish: String?
            let rows = entries.map { entry -> MenuRawTable.Row in
                switch entry {
                case .heading(let cell):
                    dish = nil
                    return .heading(cell.text)
                case .item(let item):
                    return .item(
                        name: Self.name(of: item, sizes: sizes[item.page], dish: &dish), cells: item.cells)
                }
            }
            return MenuRawTable(columns: table.columns, rows: rows)
        }
    }

    // MARK: Names

    /// The left edge of a second column in the names, for sizes, when the
    /// dish is printed only beside its first size: some rows have text on
    /// both sides of the edge and others only after it.
    private static func sizeColumn(_ items: [Item]) -> Double? {
        let edges = items.compactMap { item -> Double? in
            let cells = MenuTablePage.cells(of: item.name)
            return cells.count > 1 ? cells[1].minX : nil
        }
        guard edges.count >= 2 else { return nil }
        let edge = mostCommon(edges)
        func isAtEdge(_ x: Double, _ item: Item) -> Bool { abs(x - edge) <= 0.5 * (item.name.first?.height ?? 0) }
        let both = items.filter { item in
            let cells = MenuTablePage.cells(of: item.name)
            return cells.count > 1 && isAtEdge(cells[1].minX, item)
        }
        let sizeOnly = items.filter { !$0.name.isEmpty && isAtEdge($0.name[0].minX, $0) }
        return both.count >= 2 && sizeOnly.count >= 2 ? edge : nil
    }

    /// - Parameter dish: the dish named last, updated when `item` names one.
    private static func name(of item: Item, sizes: Double?, dish: inout String?) -> String {
        func text(_ runs: [MenuTableCell], _ wraps: [MenuTableCell]) -> String {
            let lines = [joined(runs)].compactMap { $0 } + wraps
            return lines.sorted { $0.midY < $1.midY }.map(\.text).joined(separator: " ")
        }
        guard let sizes else {
            // A remark in a column of its own beside the foods it's about.
            let cells = MenuTablePage.cells(of: item.name)
            let isRemark = cells.count > 1 && cells[0].text.hasSuffix(".") && cells[0].text.split(separator: " ").count >= 3
            return text(isRemark ? Array(cells.dropFirst()) : item.name, item.wraps)
        }
        let edge = sizes - 0.5 * item.line.height
        var own = text(item.name.filter { $0.minX < edge }, item.wraps.filter { $0.minX < edge })
        let size = text(item.name.filter { $0.minX >= edge }, item.wraps.filter { $0.minX >= edge })
        if own.hasSuffix("."), !size.isEmpty {
            // A remark beside the sizes. What they belong to isn't certain.
            own = ""
            dish = nil
        } else if !own.isEmpty {
            dish = own
        } else {
            own = dish ?? ""
        }
        return [own, size].filter { !$0.isEmpty }.joined(separator: " ")
    }

    // MARK: Pages

    mutating func read(_ page: MenuTablePage) {
        self.page += 1
        var headers = MenuTableHeader.find(in: page)[...]
        // Section names turned up the page's edge.
        let turned = page.rotated.filter { run in !headers.contains { $0.top <= run.midY && run.midY <= $0.bottom } }
        var lines: [[MenuTableCell]] = []
        var index = 0
        while index < page.lines.count || !headers.isEmpty {
            if let header = headers.first,
               index >= page.lines.count || header.lines.contains(index) || page.lines[index][0].midY > header.top {
                headers.removeFirst()
                let heading = headingAbove(header, in: &lines)
                add(lines, beside: turned, beforeHeader: true)
                lines = []
                start(header, under: heading, in: page, from: max(index, header.lines.upperBound))
                index = max(index, header.lines.upperBound)
                // Lines level with the header but not part of it.
                while index < page.lines.count, page.lines[index][0].midY <= header.bottom { index += 1 }
            } else {
                lines.append(page.lines[index])
                index += 1
            }
        }
        add(lines, beside: turned, beforeHeader: false)
    }

    /// Takes the section heading printed directly above a header, as web
    /// pages with a table per section do.
    private func headingAbove(_ header: MenuTableHeader, in lines: inout [[MenuTableCell]]) -> MenuTableCell? {
        guard let line = lines.last else { return nil }
        let cells = MenuTablePage.cells(of: line)
        guard cells.count == 1, cells[0].text.contains(where: \.isLetter), !cells[0].isNumber, cells[0].minX < header.columns[0].maxX,
              header.top - cells[0].maxY <= 1.5 * header.lineHeight else { return nil }
        lines.removeLast()
        return cells[0]
    }

    /// Opens `header`'s table, or continues the last one when its columns are
    /// the same.
    private mutating func start(
        _ header: MenuTableHeader, under heading: MenuTableCell?, in page: MenuTablePage, from index: Int
    ) {
        // The names' column isn't a data column: one headed as such, or one
        // whose rows hold long text.
        var first = 0
        while first < header.columns.count - 1 {
            let column = header.columns[first]
            if header.readings[first].role == .itemName {
                first += 1
            } else if header.readings[first].role == .notUsed, !header.readings[first].isRefused,
                      holdsNames(column, in: page.lines[min(index, page.lines.count)...]) {
                first += 1
            } else {
                break
            }
        }
        // A heading over the names that isn't "Item" is the menu's or the
        // section's name, often on several lines. Repeated on the next page, it
        // says nothing new.
        var name: MenuTableCell?
        if first > 0, header.readings[0].role != .itemName, Self.isTitle(header.columns[0].text, upTo: 120), header.columns[0].text != title {
            name = header.columns[0]
        }
        title = first > 0 ? header.columns[0].text : nil
        // Text above the header covers more than what's in it.
        defer { tables[tables.count - 1].entries += [heading, name].compactMap { $0 }.map(Entry.heading) }

        let columns = Array(header.columns[first...])
        let gaps = zip(columns, columns.dropFirst()).map { $1.minX - $0.maxX }
        let margin = max(median(gaps), header.lineHeight) / 2
        var edges = [columns[0].minX - margin]
        if first > 0 { edges[0] = max(edges[0], (header.columns[first - 1].maxX + columns[0].minX) / 2) }
        edges += zip(columns, columns.dropFirst()).map { ($0.maxX + $1.minX) / 2 }
        edges.append(columns[columns.count - 1].maxX + margin)
        for i in 1..<edges.count { edges[i] = max(edges[i], edges[i - 1]) }
        let read = columns.indices.map { i in
            MenuRawTable.Column(
                headerText: columns[i].text, xRange: edges[i]...edges[i + 1],
                role: header.readings[first + i].role, unit: header.units[first + i],
                isRefused: header.readings[first + i].isRefused)
        }
        if continues(read, centers: columns.map(\.midX)) { return }
        layout = Layout(edges: edges)
        let isSame = tables.last.map { last in
            last.columns.count == read.count && zip(last.columns, read).allSatisfy(Self.holdTheSame)
        }
        if isSame != true { tables.append(Table(columns: read)) }
    }

    /// Whether a header repeats some of the columns of the one in force, in
    /// the same places, as a section's own line of labels does.
    private func continues(_ columns: [MenuRawTable.Column], centers: [Double]) -> Bool {
        guard let layout, let table = tables.last, columns.count < table.columns.count else { return false }
        return zip(columns, centers).allSatisfy { column, center in
            guard let index = table.columns.indices.first(where: { layout.edges[$0] <= center && center < layout.edges[$0 + 1] })
            else { return false }
            return Self.holdTheSame(table.columns[index], column)
        }
    }

    /// Whether two columns' cells mean the same: the same role, and units
    /// that agree. A unit only one of them states has to be the nutrient's.
    /// Of columns that aren't used, only the header says what they hold, and
    /// the user may still choose a nutrient for them.
    private static func holdTheSame(_ first: MenuRawTable.Column, _ second: MenuRawTable.Column) -> Bool {
        guard first.role == second.role else { return false }
        if first.role == .notUsed {
            func name(_ column: MenuRawTable.Column) -> String {
                let words = foldedWords(column.headerText)
                // A symbol has no words. A narrow column can break one word.
                return words.isEmpty ? column.headerText : words.joined()
            }
            return name(first) == name(second) && first.unit == second.unit
        }
        guard first.unit != second.unit else { return true }
        return switch first.role {
        case .nutrient(let nutrient):
            [first.unit, second.unit].allSatisfy { $0 == nil || $0 == MenuColumnUnit(nutrient.unit) }
        case .servingSize: false
        default: true
        }
    }

    private func holdsNames(_ column: MenuTableCell, in lines: ArraySlice<[MenuTableCell]>) -> Bool {
        let under = lines.flatMap { MenuTablePage.cells(of: $0) }.filter { $0.overlapX(column) > 0 }
        let long = under.filter { !$0.isNumber && !$0.isPlaceholder && $0.text.count > 3 }
        return 2 * long.count > under.count || under.isEmpty
    }

    /// Splits a line at the columns. Nil for a line with nothing to keep: only
    /// allergen marks or lone letters.
    private func split(_ line: [MenuTableCell], layout: Layout) -> Line? {
        let count = layout.edges.count - 1
        var name: [MenuTableCell] = []
        var cells = [MenuTableCell?](repeating: nil, count: count)
        var values = 0, numbers = 0, placeholders = 0, words = 0
        guard let whole = Self.joined(line) else { return nil }

        var data: [MenuTableCell] = []
        for cell in MenuTablePage.cells(of: line, edges: layout.edges) {
            if cell.midX < layout.edges[0] || (!cell.isValue && cell.minX < layout.edges[0]) {
                name += line.filter { $0.minX >= cell.minX && $0.maxX <= cell.maxX }
            } else {
                data.append(cell)
            }
        }
        for cell in data {
            let overlaps = (0..<count).map { min(cell.maxX, layout.edges[$0 + 1]) - max(cell.minX, layout.edges[$0]) }
            guard let column = overlaps.indices.max(by: { overlaps[$0] < overlaps[$1] }), overlaps[column] > 0 else { continue }
            if var there = cells[column] {
                if there.isNumber, cell.isNumber { there.append(apart: cell) } else { there.append(cell) }
                cells[column] = there
            } else {
                cells[column] = cell
            }
            values += 1
            if cell.isNumber { numbers += 1 } else if cell.isPlaceholder { placeholders += 1 } else if !cell.isMark { words += 1 }
        }
        // A sentence running across the columns, such as a footnote with a
        // number in it, is text, not a row. A serving size such as "1 cup" is
        // the one text cell a row normally has.
        let isSentence = data.contains { !$0.isNumber && $0.text.count > 40 }
        let isItem = (numbers > (isSentence ? 2 : 0) && words <= numbers) || (placeholders >= 2 && words == 0)
        if !isItem, values > 0, words == 0 { return nil }
        // Lone letters are left over from text cut at the page's edge.
        if !isItem, line.count < 4, line.allSatisfy({ $0.text.count == 1 }) { return nil }
        return Line(
            name: name, cells: cells.map { $0?.text }, whole: whole, height: median(line.map(\.height)),
            isItem: isItem, hasData: !data.isEmpty)
    }

    /// Adds one page's lines between headers to the table in force.
    /// - Parameter turned: text turned up the page's edge.
    private mutating func add(_ lines: [[MenuTableCell]], beside turned: [MenuTableCell], beforeHeader: Bool) {
        guard let layout, !tables.isEmpty else { return }
        let split = lines.compactMap { line -> Line? in
            // A short word of turned text looks level: "&", "2".
            let level = line.filter { run in
                !(run.maxX <= layout.edges[0] && turned.contains { $0.overlapX(run) > 0.5 * run.width && run.width <= 1.5 * $0.width })
            }
            return self.split(level, layout: layout)
        }
        let items = split.filter { $0.isItem && !$0.name.isEmpty }
        if !items.isEmpty { nameHeight = median(items.map(\.height)) }
        let capitals = items.filter { Self.isCapitals($0.text.text) }.count
        let isHeading = split.map { line in
            !line.isItem && isHeading(line, amongCapitals: 2 * capitals > items.count, layout: layout)
        }

        // Text close above or below an item, in the name column, is the rest
        // of a wrapped name.
        let rows = zip(split, split.dropFirst()).filter { $0.isItem && $1.isItem }.map { $1.text.midY - $0.text.midY }
        let pitch = rows.isEmpty ? nil : median(rows)
        var owner = [Int: Int]()
        for (index, line) in split.enumerated()
        where !line.isItem && !isHeading[index] && !line.name.isEmpty && line.whole.maxX <= layout.edges[1] {
            owner[index] = item(wrappedAt: index, in: split, isHeading: isHeading, pitch: pitch)
        }

        var entries: [Entry] = []
        for (index, line) in split.enumerated() {
            if line.isItem {
                let wraps = owner.filter { $0.value == index }.keys.sorted().map { split[$0].text }
                // A page number or a total without a name isn't an item.
                if !line.name.isEmpty || !wraps.isEmpty {
                    entries.append(.item(Item(name: line.name, wraps: wraps, cells: line.cells, line: line.whole, page: page)))
                }
            } else if isHeading[index] || (owner[index] == nil && !line.hasData && Self.isTitle(line.text.text)) {
                entries.append(.heading(line.text))
            }
        }
        // With no row above it, text over a header is the page's title.
        if beforeHeader, !entries.contains(where: \.isItem) { return }
        // Text left far below a page's last row is a footnote, not the heading
        // of rows on the next page.
        trimFootnotes(&entries)
        tables[tables.count - 1].entries += entries
    }

    /// The item the text at `index` is part of the name of, following the
    /// lines of the name in each direction.
    /// - Parameter pitch: the usual distance between two rows.
    private func item(wrappedAt index: Int, in lines: [Line], isHeading: [Bool], pitch: Double?) -> Int? {
        var best: (item: Int, rank: (Int, Int, Double))?
        for step in [-1, 1] {
            var last = index
            var next = index + step
            while lines.indices.contains(next), !isHeading[next], isWrap(lines[last], lines[next], pitch: pitch) {
                let other = lines[next]
                if other.isItem {
                    // A row with no name of its own needs one. Then lines of
                    // one name start at the same place, and then sit closest.
                    let neighbor = lines[index + step]
                    let isAligned = neighbor.name.isEmpty
                        || abs(neighbor.text.minX - lines[index].text.minX) <= 0.4 * lines[index].height
                    let rank = (other.name.isEmpty ? 0 : 1, isAligned ? 0 : 1, abs(neighbor.text.midY - lines[index].text.midY))
                    if best.map({ rank < $0.rank }) ?? true { best = (next, rank) }
                    break
                }
                last = next
                next += step
            }
        }
        return best?.item
    }

    /// Whether two lines of the same size sit about a line apart, closer than
    /// two rows do. As far apart as rows, they have to start level too.
    private func isWrap(_ first: Line, _ second: Line, pitch: Double?) -> Bool {
        let height = min(first.height, second.height)
        let distance = abs(first.text.midY - second.text.midY)
        if let pitch, !first.name.isEmpty, !second.name.isEmpty, distance >= 0.9 * pitch,
           abs(first.text.minX - second.text.minX) > height { return false }
        return abs(first.height - second.height) <= 0.2 * height
            && distance <= 1.5 * height
    }

    // MARK: Headings

    /// Whether a line stands out from the items as a section's name, so that
    /// it isn't the rest of a name however close it is.
    private func isHeading(_ line: Line, amongCapitals: Bool, layout: Layout) -> Bool {
        guard Self.isTitle(line.text.text) else { return false }
        let isTaller = nameHeight.map { line.height >= 1.07 * $0 } ?? false
        // Text starting in the data columns: a name centred over the table.
        guard !line.name.isEmpty else { return isTaller && MenuTablePage.cells(of: [line.whole]).count == 1 }
        if line.hasData { return isTaller }
        return isTaller || line.text.text.hasSuffix(":") || (!amongCapitals && Self.isCapitals(line.text.text))
    }

    private static func isCapitals(_ text: String) -> Bool {
        text.count(where: \.isLetter) >= 4 && !text.contains(where: \.isLowercase)
    }

    /// Whether text could name a section: short, and neither a sentence nor a
    /// footnote.
    private static func isTitle(_ text: String, upTo length: Int = 60) -> Bool {
        guard let first = text.first, text.contains(where: \.isLetter) else { return false }
        return text.count <= length && !"*†‡§(•".contains(first) && !text.hasSuffix(".")
    }

    private func trimFootnotes(_ entries: inout [Entry]) {
        guard let last = entries.lastIndex(where: \.isItem),
              case .item(let item) = entries[last] else { return }
        let footnotes = entries[(last + 1)...].drop { entry in
            if case .heading(let cell) = entry { cell.minY - item.line.maxY <= 3 * item.line.height } else { false }
        }
        entries.removeLast(footnotes.count)
    }

    private static func mostCommon(_ values: [Double]) -> Double {
        let counts = Dictionary(grouping: values) { $0.rounded() }
        let best = counts.max { ($0.value.count, -$0.key) < ($1.value.count, -$1.key) }
        return best?.value.min() ?? 0
    }
}

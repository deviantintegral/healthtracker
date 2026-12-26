import Foundation
import HealthCore
import Testing

struct MenuTableReaderTests {
    @Test(arguments: [
        ("Calories", Nutrient.energy), ("Energy (kcal)", .energy), ("Cals", .energy),
        ("Total Fat (g)", .totalFat), ("Lipides", .totalFat),
        ("Sat. Fat", .saturatedFat), ("Saturated", .saturatedFat), ("Saturés", .saturatedFat),
        ("Trans Fat (g)", .transFat), ("Chol. (mg)", .cholesterol), ("CHOLESTEROL (mg)", .cholesterol),
        ("Carbs", .totalCarbohydrate), ("Carbohydrates", .totalCarbohydrate), ("Glucides", .totalCarbohydrate),
        ("Fibre", .dietaryFiber), ("Fiber", .dietaryFiber), ("Fibres", .dietaryFiber),
        ("Sodium (mg)", .sodium),
    ])
    func nutrientHeaders(header: String, nutrient: Nutrient) {
        #expect(MenuColumnMatcher.role(forHeader: header) == .nutrient(nutrient))
    }

    @Test(arguments: [
        ("Serving Size (g)", MenuColumnRole.servingSize), ("Portion (g)", .servingSize), ("Weight", .servingSize),
        ("Vitamin A (% DV)", .percentDailyValue), ("% Daily Value", .percentDailyValue),
        ("Calcium % VQ", .percentDailyValue), ("Iron (%)", .percentDailyValue),
        ("Menu Item", .itemName), ("Smart Pts", .notUsed), ("Roughage (g)", .notUsed),
        ("Weight Watchers Points", .notUsed), ("SmartPoints per Serving", .notUsed), ("Calcium DV", .percentDailyValue),
        ("Contains Egg", .notUsed), ("", .notUsed), ("Calories from Fat", .notUsed), ("Vitamin D (IU)", .notUsed),
    ])
    func otherHeaders(header: String, role: MenuColumnRole) {
        #expect(MenuColumnMatcher.role(forHeader: header) == role)
    }

    /// A quantity close to a nutrient's, or two nutrients in one column.
    @Test(arguments: [
        "Net Carbs (g)", "Net Carbohydrate", "Carbs, net (g)", "Glucides nets (g)", "Digestible Carbohydrate (g)",
        "Sugar Alcohol (g)", "Sugar Alcohols", "Polyols (g)", "Polyalcools (g)", "Alcools de sucre (g)", "Sugars, added (g)",
        "Saturated + Trans Fat (g)", "Saturated and Trans Fat", "Total Fat (g) / Sat Fat (g)", "Total Fat Sat Fat (g)",
        "Saturés + trans (g)", "Lipides / Saturés (g)", "Carbs / Fibre (g)", "Fat Calories", "Salt / Sodium (mg)",
    ])
    func headersOfOtherQuantitiesAreRefused(header: String) {
        #expect(MenuColumnMatcher.role(forHeader: header) == .notUsed)
    }

    /// Two languages, a group's title or a nutrient's family aren't a second
    /// nutrient.
    @Test(arguments: [
        ("Fat / Lipides (g)", Nutrient.totalFat), ("Saturated / Saturés (g)", .saturatedFat),
        ("Saturated Fat / Lipides saturés (g)", .saturatedFat), ("Fat, Saturated (g)", .saturatedFat),
        ("Fat Saturated Fat (g)", .saturatedFat), ("Lipides saturés", .saturatedFat), ("Gras trans (g)", .transFat),
        ("Total Carbohydrate", .totalCarbohydrate), ("Carbohydrate / Glucides (g)", .totalCarbohydrate),
        ("Total Sugars (g)", .totalSugars), ("of which sugars (g)", .totalSugars),
        ("Carbohydrate of which sugars (g)", .totalSugars), ("Added Sugars (g)", .addedSugars),
        ("Sucres ajoutés (g)", .addedSugars), ("Energy kJ / kcal", .energy), ("Calories / Énergie (kcal)", .energy),
    ])
    func headersNamingOneNutrientTwice(header: String, nutrient: Nutrient) {
        #expect(MenuColumnMatcher.role(forHeader: header) == .nutrient(nutrient))
    }

    @Test func statedUnitsConvert() {
        #expect(MenuColumnMatcher.unit(forHeader: "Sodium (mg)") == .milligrams)
        #expect(MenuColumnMatcher.unit(forHeader: "Protein (g)") == .grams)
        #expect(MenuColumnMatcher.unit(forHeader: "Energy (kJ)") == .kilojoules)
        #expect(MenuColumnMatcher.unit(forHeader: "Energy kJ / kcal") == .kilocalories)
        #expect(MenuColumnMatcher.unit(forHeader: "Fibre") == nil)
        #expect(MenuColumnUnit.kilojoules.amount(418.4, for: .energy).map { abs($0 - 100) < 0.001 } == true)
        #expect(MenuColumnUnit.grams.amount(1.5, for: .sodium) == 1500)
        #expect(MenuColumnUnit.milligrams.amount(2000, for: .protein) == 2)
        #expect(MenuColumnUnit.percent.amount(10, for: .calcium) == nil)
        #expect(MenuColumnUnit.grams.amount(10, for: .energy) == nil)
    }

    // MARK: - Fixtures

    private static let standard = [
        "servingSize", "energy", "totalFat", "saturatedFat", "transFat", "cholesterol", "sodium", "totalCarbohydrate",
        "dietaryFiber", "totalSugars", "protein", "percent", "percent",
    ]

    @Test func standardTable() throws {
        let table = try onlyTable("standard-en")
        #expect(table.columns.map { short($0.role) } == Self.standard)
        #expect(table.columns[0].headerText == "Serving Size (g)")
        #expect(table.columns[5].headerText == "CHOLESTEROL (mg)")
        #expect(table.columns[5].unit == .milligrams)
        #expect(headings(table) == ["Starters", "Salads", "Burgers", "Mains", "Desserts", "Drinks"])
        #expect(items(table).count == 60)
        #expect(items(table).first { $0.name == "Plum Dip" }?.cells[8] == "<1")
        try expectMatchesExpected(table, "standard-en")
    }

    @Test func frenchColumnOrder() throws {
        let table = try onlyTable("reordered-fr")
        #expect(table.columns.map { short($0.role) } == [
            "servingSize", "energy", "totalFat", "saturatedFat", "transFat", "cholesterol", "sodium", "protein",
            "totalCarbohydrate", "dietaryFiber", "totalSugars",
        ])
        #expect(headings(table) == ["Déjeuners", "Salades et bols", "Sandwichs et plats"])
        try expectMatchesExpected(table, "reordered-fr")
    }

    @Test func emptyCellsAndUnknownColumns() throws {
        let table = try onlyTable("no-serving-allergens")
        #expect(table.columns.map { short($0.role) } == [
            "energy", "totalFat", "transFat", "cholesterol", "sodium", "totalCarbohydrate", "notUsed", "totalSugars",
            "protein", "notUsed", "notUsed", "notUsed", "notUsed",
        ])
        #expect(headings(table) == ["Breakfast", "Lunch", "Dinner"])
        let oats = try #require(items(table).first { $0.name == "Steel Cut Oats" })
        #expect(Array(oats.cells.suffix(3)) == [nil, nil, nil])
        try expectMatchesExpected(table, "no-serving-allergens")
    }

    @Test func rotatedHeadersAndUnitsRow() throws {
        let table = try onlyTable("rotated-headers")
        #expect(table.columns.map { short($0.role) } == Array(Self.standard.dropLast(2)))
        #expect(table.columns[5].headerText == "CHOLESTEROL")
        #expect(table.columns[7].headerText == "Total Carbohydrate")
        #expect(table.columns.map(\.unit) == [
            .grams, .kilocalories, .grams, .grams, .grams, .milligrams, .milligrams, .grams, .grams, .grams, .grams,
        ])
        #expect(headings(table) == ["Burgers", "Mains"])
        try expectMatchesExpected(table, "rotated-headers")
    }

    @Test func sizesUnderTheirDish() throws {
        let table = try onlyTable("sizes-under-dishes")
        #expect(table.columns.map { short($0.role) } == Array(Self.standard.dropLast(2)))
        #expect(headings(table) == ["STARTERS", "BOWLS + PLATES"])
        try expectMatchesExpected(table, "sizes-under-dishes")
    }

    /// PDFKit gives a run per word, in no useful order.
    @Test(arguments: ["standard-en", "reordered-fr", "no-serving-allergens", "rotated-headers", "sizes-under-dishes"])
    func wordRunsInAnyOrderReadTheSame(name: String) throws {
        var document = try fixture(name)
        let whole = MenuTableReader.tables(in: document)
        document.runs = document.runs.flatMap(words).sorted { ($0.text, $0.x, $0.y) < ($1.text, $1.x, $1.y) }
        #expect(MenuTableReader.tables(in: document) == whole)
    }

    @Test(arguments: ["no-nutrition", "item-single", "item-lists"])
    func noTable(name: String) throws {
        #expect(MenuTableReader.tables(in: try fixture(name)) == [])
    }

    // MARK: - Cases no fixture has

    @Test(arguments: [0.0, 0.5, 1.0])
    func numbersAlignAnyWay(alignment: Double) throws {
        let values = [["450", "7", "1 200"], ["5", "12.5", "90"]]
        var runs = header(["Calories", "Total Fat (g)", "Sodium (mg)"], y: 0)
        for (row, numbers) in values.enumerated() {
            let y = 20 + 13 * Double(row)
            runs.append(run("Soup \(row)", x: 0, y: y))
            for (column, text) in numbers.enumerated() {
                // Left edges, centres or right edges line up with the header's.
                let width = 3.5 * Double(text.count)
                let x = 100 + 70 * Double(column) + alignment * (50 - width)
                runs.append(run(text, x: x, y: y))
            }
        }
        let table = try #require(MenuTableReader.tables(in: MenuDocument(kind: .pdf, runs: runs)).first)
        #expect(items(table).map(\.cells) == values)
    }

    @Test func differingHeaderStartsATableAndSameHeaderContinuesIt() {
        var runs = header(["Calories", "Fat (g)", "Sodium (mg)"], y: 0) + row("Toast", ["90", "1", "120"], y: 20)
        runs += header(["Energy (kJ)", "Protein (g)", "Carbs (g)"], y: 60) + row("Tea", ["8", "0", "<1"], y: 80)
        runs += header(["Energy (kJ)", "Protein (g)", "Carbs (g)"], y: 0, page: 1)
            + row("Cocoa", ["800", "tr", "30"], y: 20, page: 1) + row("Water", ["0", "-", "N/A"], y: 33, page: 1)
        let tables = MenuTableReader.tables(in: MenuDocument(kind: .pdf, runs: runs))
        #expect(tables.map { items($0).map(\.name) } == [["Toast"], ["Tea", "Cocoa", "Water"]])
        #expect(tables.last?.columns.first?.unit == .kilojoules)
        #expect(tables.last.map { items($0).last?.cells } == ["0", "-", "N/A"])
    }

    /// A web page's table has its section heading above its header.
    /// As on a web page, where a tall title and heading are spaced close to
    /// the table for their size.
    @Test(arguments: [2, 3])
    func largeHeadingsOverATallHeader(headerLines: Int) throws {
        let lines = [["Serving", "", "", "Total"], ["Size", "Calories", "Protein", "Carbohydrate"], ["(g)", "each", "(g)", "content"]]
            .suffix(headerLines)
        var runs = [run("Nutrition", x: 10, y: 0, height: 28), run("Burgers", x: 10, y: 46, height: 24)]
        for (index, line) in lines.enumerated() {
            runs += line.enumerated().filter { !$1.isEmpty }.map { run($1, x: 200 + 60 * Double($0), y: 80 + 13 * Double(index), height: 13) }
        }
        runs += ["Lane Classic Burger", "285", "640", "36", "35"].enumerated()
            .map { run($1, x: $0 == 0 ? 16 : 140 + 60 * Double($0), y: 125, height: 13) }

        let tables = MenuTableReader.tables(in: MenuDocument(kind: .webPage, runs: runs))
        let table = try #require(tables.first)
        #expect(tables.count == 1)
        #expect(table.columns.last?.headerText == lines.map { $0[3] }.joined(separator: " "))
        #expect(table.columns.last?.role == .nutrient(.totalCarbohydrate))
        #expect(headings(table) == ["Burgers"])
        #expect(items(table).map(\.cells) == [["285", "640", "36", "35"]])
    }

    @Test func headingAboveARepeatedHeader() throws {
        var runs: [PositionedText] = []
        for (index, section) in ["Soups", "Sides"].enumerated() {
            let top = 100 * Double(index)
            runs.append(run(section, x: 0, y: top, height: 12))
            runs += header(["Calories", "Fat (g)", "Sodium (mg)"], y: top + 18)
            runs += row("Item \(index)", ["90", "1", "120"], y: top + 38)
        }
        let table = try #require(MenuTableReader.tables(in: MenuDocument(kind: .webPage, runs: runs)).first)
        #expect(headings(table) == ["Soups", "Sides"])
        #expect(table.columns.map(\.headerText) == ["Calories", "Fat (g)", "Sodium (mg)"])
    }

    // MARK: - Helpers

    private func run(_ text: String, x: Double, y: Double, page: Int = 0, height: Double = 7) -> PositionedText {
        PositionedText(text: text, page: page, x: x, y: y, width: 3.5 * Double(text.count), height: height)
    }

    /// Header cells 50 wide, 70 apart, from x 100.
    private func header(_ texts: [String], y: Double, page: Int = 0) -> [PositionedText] {
        texts.enumerated().map {
            PositionedText(text: $0.element, page: page, x: 100 + 70 * Double($0.offset), y: y, width: 50, height: 7)
        }
    }

    private func row(_ name: String, _ values: [String], y: Double, page: Int = 0) -> [PositionedText] {
        [run(name, x: 0, y: y, page: page)]
            + values.enumerated().map { run($0.element, x: 120 + 70 * Double($0.offset), y: y, page: page) }
    }

    /// Splits a run into its words, along whichever way it reads.
    private func words(_ whole: PositionedText) -> [PositionedText] {
        let rotated = whole.height > whole.width * 1.2 && whole.text.count >= 3
        let advance = (rotated ? whole.height : whole.width) / Double(whole.text.count)
        var offset = 0
        return whole.text.split(separator: " ", omittingEmptySubsequences: false).compactMap { word in
            defer { offset += word.count + 1 }
            guard !word.isEmpty else { return nil }
            var part = whole
            part.text = String(word)
            if rotated {
                part.height = advance * Double(word.count)
                part.y = whole.y + whole.height - advance * Double(offset) - part.height
            } else {
                part.x = whole.x + advance * Double(offset)
                part.width = advance * Double(word.count)
            }
            return part
        }
    }

    private struct Item {
        var name: String
        var section: String?
        var cells: [String?]
    }

    private func items(_ table: MenuRawTable) -> [Item] {
        var section: String?
        return table.rows.compactMap { row in
            switch row {
            case .heading(let text):
                section = text
                return nil
            case .item(let name, let cells):
                return Item(name: name, section: section, cells: cells)
            }
        }
    }

    private func headings(_ table: MenuRawTable) -> [String] {
        table.rows.compactMap { if case .heading(let text) = $0 { text } else { nil } }
    }

    private func short(_ role: MenuColumnRole) -> String {
        switch role {
        case .nutrient(let nutrient): nutrient.rawValue
        case .percentDailyValue: "percent"
        default: "\(role)"
        }
    }

    /// Names, sections and every nutrient cell agree with the expected items.
    private func expectMatchesExpected(_ table: MenuRawTable, _ name: String) throws {
        let expected: [RestaurantMenuItem] = try decode("expected", name)
        let read = items(table)
        #expect(read.map(\.name) == expected.map(\.name))
        #expect(read.map(\.section) == expected.map(\.section))
        for (item, wanted) in zip(read, expected) {
            var numbers: [Nutrient: Double] = [:]
            for (column, cell) in zip(table.columns, item.cells) {
                if case .nutrient(let nutrient) = column.role, let cell { numbers[nutrient] = LabelNumber.parse(cell) }
            }
            #expect(numbers == wanted.nutrients, "\(item.name)")
        }
    }

    private func onlyTable(_ name: String) throws -> MenuRawTable {
        let tables = MenuTableReader.tables(in: try fixture(name))
        #expect(tables.count == 1)
        return try #require(tables.first)
    }

    private func fixture(_ name: String) throws -> MenuDocument {
        try decode("positioned", name)
    }

    private func decode<Value: Decodable>(_ folder: String, _ name: String) throws -> Value {
        let url = try #require(Bundle.module.url(
            forResource: name, withExtension: "json", subdirectory: "Fixtures/RestaurantMenus/\(folder)"))
        return try JSONDecoder().decode(Value.self, from: Data(contentsOf: url))
    }
}

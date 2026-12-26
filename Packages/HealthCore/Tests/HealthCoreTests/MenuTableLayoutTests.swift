import Foundation
import HealthCore
import Testing

/// Layouts met in real restaurants' files, rebuilt with invented foods and
/// figures. Text is 8 high and 4 wide a letter unless a test says otherwise.
struct MenuTableLayoutTests {
    // MARK: - Values

    /// Two numbers that land in one column aren't one number with grouped
    /// thousands.
    @Test func twoNumbersInOneColumnAreNeverJoined() throws {
        var runs = header(["Calories", "Trans Fat (g)", "Protein (g)"], y: 0)
        runs += row("Lentil Soup", ["200", "0", "9"], y: 20)
        runs += [run("Bean Stew", x: 0, y: 33), run("310", x: 112, y: 33), run("12", x: 256, y: 33)]
        runs += [run("1", x: 176, y: 33), run("140", x: 196, y: 33)]
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        let stew = try #require(draft.items.last)
        #expect(stew.nutrients == [.energy: 310, .protein: 12])
        #expect(draft.flags[stew.key]?.contains { if case .notANumber(.transFat, _) = $0 { true } else { false } } == true)
    }

    /// A short number close to a three-digit one in the next column.
    @Test func closeColumnsAreNotReadAsThousands() throws {
        let texts = ["Calories", "Fat", "Sodium"]
        var runs = texts.enumerated().map { run($1, x: 100 + [0, 40, 60][$0], y: 0) }
        for (index, values) in [["200", "8", "150"], ["310", "9", "420"]].enumerated() {
            let y = 20 + 13 * Double(index)
            runs += [run("Soup \(index)", x: 0, y: y), run(values[0], x: 110, y: y)]
            runs += [run(values[1], x: 150, y: y), run(values[2], x: 158, y: y)]
        }
        let table = try onlyTable(runs)
        #expect(items(table).map(\.cells) == [["200", "8", "150"], ["310", "9", "420"]])
    }

    @Test func statedUnitsKeepTheirValuesExactly() {
        #expect(MenuColumnUnit.milligrams.amount(2030, for: .sodium) == 2030)
        #expect(MenuColumnUnit.grams.amount(0.1, for: .totalFat) == 0.1)
    }

    // MARK: - Headers

    @Test(arguments: [
        ("TRANSFAT (G)", MenuColumnRole.nutrient(.transFat)), ("DIETARY FIB (G)", .nutrient(.dietaryFiber)),
        // Words a narrow column breaks without a hyphen.
        ("Cholestér ol (mg)", .nutrient(.cholesterol)), ("Glucide s (g)", .nutrient(.totalCarbohydrate)),
        ("Protéine s (g)", .nutrient(.protein)),
        // A misprint: read as stated it would be a thousand times too much.
        ("Cholesterol (g)", .notUsed),
        ("Vitamin s", .notUsed),
    ])
    func headersOfNarrowColumns(header: String, role: MenuColumnRole) {
        #expect(MenuColumnMatcher.role(forHeader: header) == role)
    }

    /// A bracketed unit ends its column's header, however close the next is.
    @Test func headersAsCloseAsTheirWords() throws {
        var runs = [
            run("Calories", x: 100, y: 0), run("Gras", x: 160, y: 0), run("Glucides", x: 200, y: 0),
            run("(cal)", x: 100, y: 10), run("trans", x: 160, y: 10), run("(g)", x: 182, y: 10), run("(g)", x: 198, y: 10),
        ]
        runs += row("Potage", ["200", "0", "21"], y: 28, columns: [104, 170, 206])
        let table = try onlyTable(runs)
        #expect(table.columns.map(\.headerText) == ["Calories (cal)", "Gras trans (g)", "Glucides (g)"])
        #expect(items(table).map(\.cells) == [["200", "0", "21"]])
    }

    /// Two headers' first lines a little more than a word apart, over second
    /// lines that are well apart.
    @Test func headersThatNearlyTouch() throws {
        var runs = [
            run("Calories", x: 100, y: 0), run("Protein", x: 160, y: 0), run("Vitamin", x: 192, y: 0), run("A", x: 222, y: 0),
            run("(cal)", x: 100, y: 10), run("s", x: 160, y: 10), run("(g)", x: 166, y: 10), run("(%DV)", x: 194, y: 10),
            run("Sodium", x: 250, y: 0), run("(mg)", x: 250, y: 10),
        ]
        runs += row("Potage", ["200", "4", "21", "600"], y: 28, columns: [104, 168, 200, 254])
        let table = try onlyTable(runs)
        #expect(table.columns.map(\.headerText) == ["Calories (cal)", "Protein s (g)", "Vitamin A (%DV)", "Sodium (mg)"])
        #expect(table.columns.map(\.role) == [.nutrient(.energy), .nutrient(.protein), .percentDailyValue, .nutrient(.sodium)])
        #expect(items(table).map(\.cells) == [["200", "4", "21", "600"]])
    }

    /// Units turned with the headers, level with each other over close
    /// columns, and the first section's name just below the header.
    @Test func unitsInsideTurnedHeadersAndASectionRightBelow() throws {
        let names = ["CALS", "TOTAL FAT", "SODIUM", "PROTEIN", "CHOLESTEROL"]
        let units = ["(KCAL)", "(G)", "(MG)", "(G)", "(MCG)"]
        var runs: [PositionedText] = []
        for (index, name) in names.enumerated() {
            let x = 200 + 16 * Double(index)
            var bottom = 100.0
            for word in name.split(separator: " ") {
                runs.append(turned(String(word), x: x, bottom: bottom))
                bottom -= 4 * Double(word.count) + 3
            }
            // Units end level with one another, but for the longest header's.
            runs.append(turned(units[index], x: x, bottom: index == 4 ? 50 : 60))
        }
        runs.append(run("START + SHARE", x: 0, y: 103, height: 9))
        runs += row("Lentil Soup", ["200", "8", "600", "9", "40"], y: 118, columns: [200, 218, 234, 252, 264])
        let table = try onlyTable(runs)
        #expect(table.columns.map(\.unit) == [.kilocalories, .grams, .milligrams, .grams, .micrograms])
        #expect(headings(table) == ["START + SHARE"])
        #expect(items(table).map(\.cells) == [["200", "8", "600", "9", "40"]])
    }

    /// The units row under a line that only heads the names, and beside a
    /// legend.
    @Test func unitsRowBelowTheNamesHeader() throws {
        var runs = ["Energy", "Protein", "Sodium"].enumerated()
            .map { turned($1, x: 200 + 60 * Double($0), bottom: 100) }
        runs += [run("Item Name", x: 0, y: 106)]
        runs += [("kJ", 200.0), ("g", 262), ("g", 322), ("X = Present", 400)].map { run($0.0, x: $0.1, y: 118) }
        runs += row("Lentil Soup", ["837", "9", "0.6"], y: 132, columns: [198, 262, 318])
        let table = try onlyTable(runs)
        #expect(table.columns.map(\.unit) == [.kilojoules, .grams, .grams])
        #expect(items(table).map(\.name) == ["Lentil Soup"])
        #expect(headings(table) == [])
    }

    /// Each section repeats some of the header beside its own name.
    @Test func sectionLinesThatRepeatTheHeader() throws {
        var runs = header(["Energy", "Fat", "Sodium", "Protein", "Gluten", "Dairy"], y: 0)
        runs += row("Lentil Soup", ["200", "8", "600", "9", "x", "x"], y: 20)
        runs += [run("SHAREABLES", x: 40, y: 33)] + header(["Calories", "Fat", "Sodium", "Protein"], y: 33)
        runs += row("Corn Fritters", ["310", "14", "720", "7", "x", "x"], y: 46)
        runs += header(["Energy", "Fat", "Sodium", "Protein", "Gluten", "Dairy"], y: 0, page: 1)
        runs += row("Onion Bites", ["290", "12", "650", "5", "x", "x"], y: 20, page: 1)
        let table = try onlyTable(runs)
        #expect(table.columns.count == 6)
        #expect(items(table).map(\.section) == [nil, "SHAREABLES", "SHAREABLES"])
        #expect(items(table).map { $0.cells[3] } == ["9", "7", "5"])
    }

    /// The menu's name over the food names, repeated on each page, heads only
    /// the foods before the first section.
    @Test func menuNameBesideTheHeader() throws {
        var runs: [PositionedText] = []
        for page in 0...1 {
            runs += [run("DINNER MENU", x: 10, y: 0, page: page)]
            runs += header(["Calories", "Fat (g)", "Protein (g)"], y: 0, page: page)
            runs += row("Soup \(page)", ["200", "8", "9"], y: 20, page: page)
            if page == 0 {
                runs += [run("MAINS", x: 0, y: 34, height: 9)] + row("Lentil Loaf", ["410", "15", "21"], y: 48)
            }
        }
        #expect(items(try onlyTable(runs)).map(\.section) == ["DINNER MENU", "MAINS", "MAINS"])
    }

    /// A percent-daily-value title over several columns: as wide as they are,
    /// or centred over them and narrower, and close or a line's height above.
    @Test(arguments: ["% Daily Value", "% DV", "Percent Daily Value", "% valeur quotidienne", "% VQ"], [10.0, 20.0])
    func percentTitleOverSeveralColumns(title: String, above: Double) throws {
        let names = ["Calories", "Fat (g)", "Protein (g)", "Calcium", "Iron", "Vitamin A"]
        for width in [4 * Double(title.count), 170] {
            var runs = header(names, y: 30) + row("Soup", ["200", "8", "3", "10", "15", "20"], y: 50)
            runs.append(PositionedText(text: title, x: 394 - width / 2, y: 30 - above, width: width, height: 8))
            let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
            #expect(draft.tables[0].columns.suffix(3).map(\.role) == .init(repeating: .percentDailyValue, count: 3))
            #expect(draft.items.map(\.nutrients) == [[.energy: 200, .totalFat: 8, .protein: 3]])
            #expect(draft.items.map(\.section) == [nil])
        }
    }

    /// The title is no reason to leave out a column with a unit of its own
    /// beside those it's over.
    @Test func percentTitleBesideAmounts() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)", "Potassium (mg)", "Calcium", "Iron"], y: 10)
        runs += [run("% Daily Value", x: 420, y: 0)] + row("Soup", ["200", "8", "3", "300", "10", "15"], y: 30)
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.items.map(\.nutrients) == [[.energy: 200, .totalFat: 8, .protein: 3, .potassium: 300]])
    }

    /// Columns under a title still count as a nutrition table's.
    @Test(arguments: [10.0, 20.0])
    func percentTitleInASmallTable(above: Double) throws {
        var runs = header(["Calories", "Fat (g)", "Calcium", "Iron"], y: 30) + row("Soup", ["200", "8", "10", "15"], y: 50)
        runs += [run("% DV", x: 286, y: 30 - above)]
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.items.map(\.nutrients) == [[.energy: 200, .totalFat: 8]])
    }

    /// A title well above the one column it's over.
    @Test func percentTitleOverOneColumn() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)", "Calcium"], y: 20) + row("Soup", ["200", "8", "3", "10"], y: 40)
        runs += [run("% DV", x: 314, y: 0)]
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.items.map(\.nutrients) == [[.energy: 200, .totalFat: 8, .protein: 3]])
    }

    /// A note across the whole table is no title.
    @Test(arguments: [10.0, 20.0])
    func percentNoteOverTheTable(above: Double) throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)", "Calcium (mg)"], y: 30)
        runs += [run("The % Daily Value (DV) tells you how much a serving adds to a daily diet", x: 90, y: 30 - above)]
        runs += row("Soup", ["200", "8", "3", "10"], y: 50)
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.items.map(\.nutrients) == [[.energy: 200, .totalFat: 8, .protein: 3, .calcium: 10]])
    }

    /// Level over turned headers.
    @Test func percentTitleOverTurnedHeaders() throws {
        let names = ["CALORIES", "PROTEIN", "SODIUM", "CALCIUM", "IRON"]
        var runs = names.enumerated().map { turned($1, x: 200 + 40 * Double($0), bottom: 60) }
        runs += [run("% DAILY VALUE", x: 318, y: 16)]
        runs += row("Soup", ["200", "3", "600", "10", "15"], y: 70, columns: [198, 242, 278, 320, 360])
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.items.map(\.nutrients) == [[.energy: 200, .protein: 3, .sodium: 600]])
    }

    /// Columns no rule names, or that a rule refuses, hold the same only
    /// under the same header. A page without a header goes on.
    @Test(arguments: [
        ("Roughage (g)", "Caffeine (mg)", 2), ("Roughage (g)", "Roughage (mg)", 2), ("Salt (g)", "Vitamin D (IU)", 2),
        ("Roughagé (g)", "ROUGH AGE (G)", 1), ("Roughage (g)", nil, 1),
    ])
    func unnamedColumnsMergeOnlyUnderTheSameHeader(first: String, second: String?, count: Int) throws {
        let known = ["Calories", "Fat (g)", "Protein (g)"]
        var runs = header(known + [first], y: 0) + row("Soup", ["200", "8", "3", "4"], y: 20)
        if let second { runs += header(known + [second], y: 0, page: 1) }
        runs += row("Cocoa", ["150", "6", "2", "30"], y: 20, page: 1)
        var draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.tables.count == count)
        draft.setRole(.nutrient(.dietaryFiber), table: 0, column: 3)
        #expect(draft.items.map(\.name) == ["Soup", "Cocoa"])
        #expect((draft.items[1].nutrients[.dietaryFiber] != nil) == (count == 1))
    }

    /// Headers run together on a page with overlapping text name several
    /// nutrients. That column isn't the foods' names, whatever is in it.
    @Test func refusedColumnsNeverHoldTheNames() {
        var runs = [run("Fat Calories Portion", x: 0, y: 0)] + header(["Trans Fat (g)", "Sodium (mg)", "Protein (g)"], y: 0)
        runs += row("Lentil Soup 381 350", ["1", "600", "9"], y: 20) + row("Bean Stew 353 420", ["0", "720", "7"], y: 33)
        let tables = MenuTableReader.tables(in: MenuDocument(kind: .pdf, runs: runs))
        #expect(tables.flatMap { items($0) }.isEmpty)
    }

    /// Labels under their values, with percentages, are a page about one
    /// food, not a table's header.
    @Test func labelsWithPercentagesAreNotAHeader() {
        var runs = ["240 Cals", "8g", "32g", "12g"].enumerated().map { run($1, x: 100 + 120 * Double($0), y: 0) }
        runs += ["Calories", "Fat (11 % DV)", "Carbohydrates", "Protein"].enumerated()
            .map { run($1, x: 100 + 120 * Double($0), y: 20) }
        runs += row("Serving Size:", ["100g", "7g"], y: 40)
        #expect(MenuTableReader.tables(in: MenuDocument(kind: .webPage, runs: runs)) == [])
    }

    // MARK: - Names and sections

    /// Section names a line above their foods, no bigger than them or a
    /// little: told by size, by capitals or by a colon.
    @Test(arguments: [("SALADS + SOUPS", 8.0), ("Salads and Soups", 8.8), ("Toppings/Sauces:", 8)])
    func sectionNamesCloseToTheirFoods(name: String, height: Double) throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0)
        runs += row("Crab Cakes", ["200", "8", "9"], y: 20)
        runs += [run(name, x: 0, y: 31, height: height)]
        runs += row("Caesar Salad", ["310", "14", "7"], y: 42)
        let read = items(try onlyTable(runs))
        #expect(read.map(\.name) == ["Crab Cakes", "Caesar Salad"])
        #expect(read.map(\.section) == [nil, name])
    }

    /// Centred names: the second line starts where its own first line does,
    /// though the next food is nearer.
    @Test func wrappedNameNearerToTheNextFood() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0)
        runs += [run("Iceberg Wedge", x: 20, y: 20), run("Blue Option", x: 20, y: 29.5), run("Bisque", x: 34, y: 37)]
        runs += row("", ["200", "8", "9"], y: 20) + row("", ["310", "14", "7"], y: 37)
        #expect(items(try onlyTable(runs)).map(\.name) == ["Iceberg Wedge Blue Option", "Bisque"])
    }

    /// A name on two lines with its values level with the second, below a
    /// food whose own name wraps, and values set a little off their name.
    @Test func valuesLevelWithASecondLine() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0)
        runs += [run("Melted Cheese", x: 0, y: 20), run("(for Burritos)", x: 0, y: 31)]
        runs += row("", ["118", "10", "8"], y: 20)
        runs += [run("Melted Cheese", x: 0, y: 45.6), run("(for Wraps)", x: 0, y: 57)]
        runs += row("", ["157", "13", "10"], y: 52.3)
        runs += [run("Smoky Salsa", x: 0, y: 70)] + row("", ["21", "0.3", "1"], y: 76)
        let read = items(try onlyTable(runs))
        #expect(read.map(\.name) == ["Melted Cheese (for Burritos)", "Melted Cheese (for Wraps)", "Smoky Salsa"])
        #expect(read.map { $0.cells[0] } == ["118", "157", "21"])
    }

    /// The document's title just above a header that names its section.
    @Test func titleAboveANamedHeader() throws {
        var runs = [run("Nutrition by Size", x: 0, y: 0, height: 13)]
        runs += ["CALORIES", "PROTEIN", "SODIUM"].enumerated().map { turned($1, x: 260 + 40 * Double($0), bottom: 54) }
        runs += [run("STARTERS", x: 0, y: 36)] + row("Corn Fritters", ["420", "9", "620"], y: 66, columns: [258, 300, 338])
        #expect(items(try onlyTable(runs)).map(\.section) == ["STARTERS"])
    }

    /// The names a header gives its table say which rows are which, so a long
    /// one on three lines still starts a section.
    @Test func longNameBesideTheHeader() throws {
        let columns = ["CALORIES", "PROTEIN", "SODIUM"]
        func turnedHeader(bottom: Double) -> [PositionedText] {
            columns.enumerated().map { turned($1, x: 260 + 40 * Double($0), bottom: bottom) }
        }
        var runs = turnedHeader(bottom: 50) + [run("SMALL WRAPS", x: 0, y: 26)]
        runs += row("Black Beans", ["61", "3", "90"], y: 60, columns: [258, 300, 338])
        runs += turnedHeader(bottom: 130)
        runs += [run("FOR LARGE WRAPS, BOWLS, THREE", x: 0, y: 95), run("SOFT TACOS, FLATBREADS AND", x: 0, y: 105)]
        runs += [run("CRISPS - LARGE FORMAT", x: 0, y: 115)]
        runs += row("Black Beans", ["90", "5", "124"], y: 140, columns: [258, 300, 338])
        #expect(items(try onlyTable(runs)).map(\.section) == [
            "SMALL WRAPS", "FOR LARGE WRAPS, BOWLS, THREE SOFT TACOS, FLATBREADS AND CRISPS - LARGE FORMAT",
        ])
    }

    /// A remark left of the foods it's about, with no sizes column.
    @Test func remarksBesideTheirFoods() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0, from: 220)
        for (index, remark) in ["Served with a side.", "Add its values.", nil].enumerated() {
            let y = 20 + 13 * Double(index)
            if let remark { runs.append(run(remark, x: 0, y: y)) }
            runs += [run("SIDE \(index)", x: 120, y: y)]
            runs += row("", ["227", "8", "9"], y: y, columns: [240, 310, 380])
        }
        runs += row("SALAD NO. 5", ["90", "2", "3"], y: 60, columns: [240, 310, 380])
        #expect(items(try onlyTable(runs)).map(\.name) == ["SIDE 0", "SIDE 1", "SIDE 2", "SALAD NO. 5"])
    }

    /// The dish is printed only beside its first size.
    @Test func sizesUnderTheirDish() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0, from: 220)
        func add(_ dish: String?, _ size: String?, _ calories: String, _ y: Double) {
            if let dish { runs.append(run(dish, x: 0, y: y)) }
            if let size { runs.append(run(size, x: 120, y: y)) }
            runs += row("", [calories, "8", "9"], y: y, columns: [240, 310, 380])
        }
        add("CORN FRITTERS", "STARTER SIZE", "570", 20)
        add(nil, "DOUBLE ORDER", "1140", 33)
        add("ONION BITES", "STARTER SIZE", "410", 46)
        add(nil, "DOUBLE ORDER", "820", 59)
        add("GARDEN PLATE", nil, "260", 72)
        add("LOADED NACHOS", "FULL SIZE", "2100", 85)
        // A remark in the dishes' column isn't a dish.
        add("Nacho toppings.", "ADD BEANS", "140", 98)
        add(nil, "ADD CORN", "70", 111)
        runs.append(run("PIZZAS", x: 0, y: 130, height: 12))
        add(nil, "AVERAGE SLICE", "200", 150)
        let read = items(try onlyTable(runs))
        #expect(read.map(\.name) == [
            "CORN FRITTERS STARTER SIZE", "CORN FRITTERS DOUBLE ORDER", "ONION BITES STARTER SIZE",
            "ONION BITES DOUBLE ORDER", "GARDEN PLATE", "LOADED NACHOS FULL SIZE", "ADD BEANS", "ADD CORN",
            "AVERAGE SLICE",
        ])
        #expect(read.last?.section == "PIZZAS")
    }

    /// Pages can set the sizes in different places.
    @Test func sizeColumnsOfEachPage() throws {
        var runs: [PositionedText] = []
        for (page, x) in [(0, 120.0), (1, 140.0)] {
            runs += header(["Calories", "Fat (g)", "Protein (g)"], y: 0, page: page, from: 220)
            for index in 0..<(3 + 2 * page) {
                let y = 20 + 26 * Double(index)
                runs += [run("DISH \(page)\(index)", x: 0, y: y, page: page), run("HALF", x: x, y: y, page: page)]
                runs += [run("FULL", x: x, y: y + 13, page: page)]
                runs += row("", ["200", "8", "9"], y: y, page: page, columns: [240, 310, 380])
                runs += row("", ["400", "16", "18"], y: y + 13, page: page, columns: [240, 310, 380])
            }
        }
        let names = items(try onlyTable(runs)).map(\.name)
        #expect(names.prefix(4) == ["DISH 00 HALF", "DISH 00 FULL", "DISH 01 HALF", "DISH 01 FULL"])
        #expect(names.suffix(2) == ["DISH 14 HALF", "DISH 14 FULL"])
    }

    /// A section's name in the items' own size, as far from its first food as
    /// the foods are from one another, but not starting where they do.
    @Test func sectionNamesSetInByARow() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0)
        runs += [run("BREAKFAST - Without toast", x: 24, y: 18)]
        for (index, name) in ["Garden Skillet", "Prairie Skillet", "Harvest Skillet"].enumerated() {
            runs += row(name, ["728", "46", "32"], y: 30 + 12 * Double(index))
        }
        let read = items(try onlyTable(runs))
        #expect(read.map(\.name) == ["Garden Skillet", "Prairie Skillet", "Harvest Skillet"])
        #expect(read.map(\.section) == .init(repeating: "BREAKFAST - Without toast", count: 3))
    }

    /// Letters left over at a page's edge aren't a section or part of a name.
    @Test func loneLettersSayNothing() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0) + row("GRAIN BOWL", ["400", "8", "9"], y: 20)
        runs += [run("p", x: 10, y: 0, page: 1), run("p", x: 40, y: 0, page: 1)]
        runs += row("BEAN BOWL", ["420", "9", "11"], y: 11, page: 1)
        let read = items(try onlyTable(runs))
        #expect(read.map(\.name) == ["GRAIN BOWL", "BEAN BOWL"])
        #expect(read.allSatisfy { $0.section == nil })
    }

    /// A footnote's line that ends in a number under a column of its own.
    @Test func footnotesWithANumberAreNotRows() throws {
        var runs = header(["Calories", "Fat (g)", "Carbs (g)", "Protein (g)", "Sodium (mg)"], y: 0)
        runs += row("GRAIN BOWL", ["400", "8", "60", "9", "720"], y: 20) + row("BEAN BOWL", ["420", "9", "62", "11", "640"], y: 33)
        runs += [run("ask your server)", x: 0, y: 46)]
        runs += [run("eat less. Adults in good health need from 2 000 to 2", x: 110, y: 46), run("400 calories", x: 392, y: 46)]
        #expect(items(try onlyTable(runs)).map(\.name) == ["GRAIN BOWL", "BEAN BOWL"])
    }

    /// Notes among the rows are neither sections nor parts of a name.
    @Test func notesAreNotSections() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0)
        runs += [run("BOWLS", x: 0, y: 14, height: 10)] + row("GRAIN BOWL", ["400", "8", "9"], y: 30)
        runs += [run("SOUP OF THE DAY", x: 0, y: 43), run("ASK YOUR SERVER FOR MORE INFORMATION", x: 110, y: 43)]
        runs += row("BEAN BOWL", ["420", "9", "11"], y: 56)
        runs += [run("NOTE: The total for a bowl combines the base with your choice of sauce", x: 0, y: 76)]
        runs += row("RICE BOWL", ["380", "6", "8"], y: 96)
        runs += [run("*Prepared in a shared kitchen", x: 0, y: 116)] + row("OAT BOWL", ["350", "7", "8"], y: 136)
        let read = items(try onlyTable(runs))
        #expect(read.map(\.name) == ["GRAIN BOWL", "BEAN BOWL", "RICE BOWL", "OAT BOWL"])
        #expect(read.allSatisfy { $0.section == "BOWLS" })
    }

    /// Section names turned up the left edge, with a short word of theirs
    /// that looks level.
    @Test func turnedSectionNamesBesideTheRows() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0)
        runs += [turned("SALSAS", x: 0, bottom: 86), run("&", x: 0, y: 50), turned("SAUCES", x: 0, bottom: 46)]
        for index in 0..<5 {
            runs += [run("Sauce \(index)", x: 24, y: 20 + 13 * Double(index))]
            runs += row("", ["\(40 + index)", "1", "2"], y: 20 + 13 * Double(index))
        }
        let table = try onlyTable(runs)
        #expect(items(table).map(\.name) == (0..<5).map { "Sauce \($0)" })
        #expect(headings(table) == [])
    }

    /// A turned section name just below a turned header, beside the first
    /// rows, isn't part of the header and hides none of them.
    @Test func turnedSectionNameBelowATurnedHeader() throws {
        var runs = ["CALORIES", "PROTEIN", "SODIUM"].enumerated().map { turned($1, x: 200 + 40 * Double($0), bottom: 100) }
        runs += [turned("TORTILLAS", x: 0, bottom: 146)]
        for (index, name) in ["Corn Wrap", "Wheat Wrap", "Rice Wrap"].enumerated() {
            let y = 112 + 13 * Double(index)
            runs += [run(name, x: 24, y: y)] + row("", ["20\(index)", "\(index)", "40"], y: y, columns: [198, 240, 278])
        }
        let table = try onlyTable(runs)
        #expect(table.columns.map(\.headerText) == ["CALORIES", "PROTEIN", "SODIUM"])
        #expect(items(table).map(\.name) == ["Corn Wrap", "Wheat Wrap", "Rice Wrap"])
        #expect(items(table).map { $0.cells[0] } == ["200", "201", "202"])
    }

    /// PDFKit's boxes are as high as the line, so a narrow word is taller
    /// than wide.
    @Test func narrowWordsStayInTheirName() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0)
        runs += row("", ["160", "11", "13"], y: 20)
        runs += [run("Eggs", x: 0, y: 20), PositionedText(text: "(2)", x: 20, y: 20, width: 6, height: 8)]
        #expect(items(try onlyTable(runs)).map(\.name) == ["Eggs (2)"])
    }

    // MARK: - The same name twice

    @Test func repeatedFoods() throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"], y: 0)
        // A row a page repeats from the one before it.
        runs += row("Lentil Loaf", ["410", "15", "21"], y: 20) + row("Lentil Loaf", ["410", "15", "21"], y: 33)
        // Two sizes the menu doesn't tell apart by name.
        runs += row("Guacamole", ["90", "8", "1"], y: 46) + row("Guacamole", ["180", "16", "2"], y: 59)
        runs += [run("SIDES", x: 0, y: 74, height: 10)] + row("Lentil Loaf", ["410", "15", "21"], y: 90)
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.items.map(\.name) == ["Lentil Loaf", "Guacamole", "Guacamole", "Lentil Loaf"])
        let flagged = draft.items.map { draft.flags[$0.key]?.contains(.sameName) == true }
        #expect(flagged == [false, true, true, false])
    }

    // MARK: - Lists

    /// A page about one food: its name far above, values over their labels,
    /// then two lists side by side whose values carry a percentage.
    @Test func sideBySideListsWithPercentages() throws {
        var runs = [run("Garden Burger", x: 200, y: 0, height: 34), run("240 Cals", x: 200, y: 50, height: 15)]
        runs += [run("A crisp patty in a toasted bun.", x: 200, y: 70)]
        runs += [run("Nutritional Information", x: 100, y: 90, height: 22), run("View Nutritional Summary", x: 0, y: 120, height: 15)]
        runs += ["240 Cals", "8g", "32g"].enumerated().map { run($1, x: 100 + 120 * Double($0), y: 150, height: 22) }
        runs += ["Calories", "Fat (11 % DV)", "Carbohydrates"].enumerated().map { run($1, x: 100 + 120 * Double($0), y: 175) }
        let pairs = [
            ("Serving Size:", "100g", "Sugar:", "7g (7 % DV)"), ("Calories:", "240 Cals", "Protein:", "12g"),
            ("Fat:", "8g (11 % DV)", "Sodium:", "490mg (21 % DV)"),
            ("Saturated and Trans Fat:", "(16 % DV)", "Iron:", "2.5mg (14 % DV)"),
        ]
        for (index, pair) in pairs.enumerated() {
            let y = 200 + 20 * Double(index)
            runs += [run(pair.0, x: 0, y: y), run(pair.1, x: 180, y: y), run(pair.2, x: 280, y: y), run(pair.3, x: 440, y: y)]
        }
        let draft = try MenuImportReader.read(MenuDocument(kind: .webPage, runs: runs))
        let item = try #require(draft.items.first)
        #expect(draft.items.count == 1)
        #expect(item.name == "Garden Burger")
        #expect(item.servingGrams == 100)
        #expect(item.nutrients == [.energy: 240, .totalFat: 8, .totalSugars: 7, .protein: 12, .sodium: 490, .iron: 2.5])
    }

    // MARK: - Helpers

    private func run(_ text: String, x: Double, y: Double, page: Int = 0, height: Double = 8) -> PositionedText {
        PositionedText(text: text, page: page, x: x, y: y, width: 0.5 * height * Double(text.count), height: height)
    }

    /// A word turned to read bottom to top.
    private func turned(_ text: String, x: Double, bottom: Double) -> PositionedText {
        let length = 4 * Double(text.count)
        return PositionedText(text: text, x: x, y: bottom - length, width: 8, height: length)
    }

    /// Header cells 70 apart.
    private func header(_ texts: [String], y: Double, page: Int = 0, from x: Double = 100) -> [PositionedText] {
        texts.enumerated().map { run($1, x: x + 70 * Double($0), y: y, page: page) }
    }

    private func row(
        _ name: String, _ values: [String], y: Double, page: Int = 0, columns: [Double] = [112, 182, 252, 322, 392, 462]
    ) -> [PositionedText] {
        (name.isEmpty ? [] : [run(name, x: 0, y: y, page: page)])
            + zip(values, columns).map { run($0, x: $1, y: y, page: page) }
    }

    private func onlyTable(_ runs: [PositionedText]) throws -> MenuRawTable {
        let tables = MenuTableReader.tables(in: MenuDocument(kind: .pdf, runs: runs))
        #expect(tables.count == 1)
        return try #require(tables.first)
    }

    private func items(_ table: MenuRawTable) -> [(name: String, section: String?, cells: [String?])] {
        var section: String?
        return table.rows.compactMap { row in
            switch row {
            case .heading(let text):
                section = text
                return nil
            case .item(let name, let cells):
                return (name, section, cells)
            }
        }
    }

    private func headings(_ table: MenuRawTable) -> [String] {
        table.rows.compactMap { if case .heading(let text) = $0 { text } else { nil } }
    }
}

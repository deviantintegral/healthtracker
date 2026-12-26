import Foundation
import HealthCore
import Testing

struct MenuDraftTests {
    private static let folder = "Fixtures/RestaurantMenus"

    /// Every expected file, so later fixtures are covered too.
    static let fixtures: [String] = {
        guard let directory = Bundle.module.resourceURL?.appendingPathComponent("\(folder)/expected"),
              let files = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return [] }
        return files.filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }.sorted()
    }()

    @Test(arguments: fixtures)
    func fixtureReadsAsExpected(name: String) throws {
        let expected: [RestaurantMenuItem] = try decode("expected", name)
        let document: MenuDocument = try decode("positioned", name)
        if expected.isEmpty {
            #expect(throws: MenuReadError.noNutritionFound) { try MenuImportReader.read(document) }
            return
        }
        let items = try MenuImportReader.read(document).items
        #expect(items.map(\.name) == expected.map(\.name))
        #expect(items.map(\.key) == expected.map(\.key))
        for (item, wanted) in zip(items, expected) {
            #expect(item.section == wanted.section, "\(wanted.name)")
            #expect(item.servingText == wanted.servingText, "\(wanted.name)")
            #expect(item.servingGrams == wanted.servingGrams, "\(wanted.name)")
            #expect(item.servingMilliliters == wanted.servingMilliliters, "\(wanted.name)")
            #expect(Set(item.nutrients.keys) == Set(wanted.nutrients.keys), "\(wanted.name)")
            for (nutrient, value) in wanted.nutrients {
                #expect(abs((item.nutrients[nutrient] ?? -1) - value) <= 0.01, "\(wanted.name) \(nutrient)")
            }
        }
    }

    /// PDFKit gives a run per word, which a list's names and values are
    /// joined back from.
    @Test(arguments: ["item-single", "item-lists"])
    func listsReadFromWordRuns(name: String) throws {
        var document: MenuDocument = try decode("positioned", name)
        let whole = MenuNutrientListReader.items(in: document)
        document.runs = document.runs.flatMap { run in
            let advance = run.width / Double(run.text.count)
            var offset = 0
            return run.text.split(separator: " ").map { word in
                var part = run
                part.text = String(word)
                part.x = run.x + advance * Double(offset)
                part.width = advance * Double(word.count)
                offset += word.count + 1
                return part
            }
        }
        #expect(MenuNutrientListReader.items(in: document) == whole)
    }

    @Test func changingAColumnRecalculatesItems() throws {
        var draft = try MenuImportReader.read(try decode("positioned", "no-serving-allergens"))
        #expect(Set(draft.unrecognisedHeaders.map(\.headerText)) == ["Smart Pts", "Roughage (g)"])
        #expect(draft.unrecognisedHeaders.allSatisfy { $0.samples.count == 3 })
        let column = try #require(draft.tables[0].columns.firstIndex { $0.headerText == "Roughage (g)" })
        let before = draft.items

        draft.setRole(.nutrient(.dietaryFiber), table: 0, column: column)
        #expect(draft.items.allSatisfy { $0.nutrients[.dietaryFiber] != nil })
        #expect(draft.tables[0].columns[column].roleSource == .user)
        draft.setRole(.notUsed, table: 0, column: column)
        #expect(draft.items == before)

        // A guess never replaces a choice the user made.
        draft.applySuggestion(.dietaryFiber, forHeader: "Roughage (g)")
        #expect(draft.items == before)
        draft.applySuggestion(nil, forHeader: "Smart Pts")
        draft.applySuggestion(.potassium, forHeader: "Smart Pts")
        #expect(draft.items.allSatisfy { $0.nutrients[.potassium] != nil })
        #expect(draft.tables[0].columns.contains { $0.roleSource == .modelGuess })
        #expect(draft.unrecognisedHeaders.isEmpty)
    }

    @Test func valuesServingsKeysAndFlags() throws {
        var runs = header(["Portion (mL)", "Energy (kJ)", "Fat (g)", "Sodium (g)", "Protein (g)"])
        runs += row("Soup", ["250", "418.4", "<1", "1.2", "4"], y: 20)
        runs += row("Soup", ["250", "-", "12", "N/A", "see"], y: 33)
        runs += row("soup", ["250", "90 kcal", "2", "0.1", "3"], y: 46)
        runs += row("Stew", ["1 cup (300 mL)", "800", "2", "0.1", "3"], y: 59)
        runs += row("Broth", ["-", "80", "0", "0.5", "1"], y: 72)
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))

        let first = try #require(draft.items.first)
        #expect(first.servingText == "250 mL")
        #expect(first.servingMilliliters == 250)
        #expect(abs((first.nutrients[.energy] ?? 0) - 100) < 0.01)
        #expect(first.nutrients[.totalFat] == 1)
        #expect(first.nutrients[.sodium] == 1200)
        #expect(draft.items.map(\.key).prefix(3) == ["soup|250 ml", "soup|250 ml#2", "soup|250 ml#3"])

        let second = draft.items[1]
        #expect(second.nutrients == [.totalFat: 12])
        let flags = try #require(draft.flags[second.key])
        #expect(flags.contains(.missingEnergy))
        #expect(flags.contains(.fewValues))
        #expect(flags.filter { if case .notANumber = $0 { true } else { false } }
            == [.notANumber(.protein, text: "see")])
        #expect(draft.flags[first.key] == [.sameName])
        #expect(draft.items[2].nutrients[.energy] == 90)
        #expect(draft.items[3].servingText == "1 cup (300 mL)")
        #expect(draft.items[3].servingMilliliters == 300)
        #expect(draft.items[4].servingText == nil)
    }

    /// Two sizes, or kilocalories and kilojoules, aren't one number. A row of
    /// them is still a food.
    @Test(arguments: ["300/600", "300 / 600", "300⁄600"])
    func aCellWithTwoNumbersGivesNoValue(cell: String) throws {
        var runs = header(["Calories", "Fat (g)", "Protein (g)"])
        runs += row("Soup", [cell, "8", "3"], y: 20) + row("Stew", [cell, "4/8", "3/6"], y: 33)
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.items.map(\.name) == ["Soup", "Stew"])
        #expect(draft.items.map(\.nutrients) == [[.totalFat: 8, .protein: 3], [:]])
        #expect(draft.flags["soup|"]?.contains(.notANumber(.energy, text: cell)) == true)
        #expect(draft.flags["stew|"]?.contains(.notANumber(.protein, text: "3/6")) == true)
    }

    /// A percentage, or a unit the nutrient isn't measured in.
    @Test func cellsInAnotherMeasureAreFlagged() throws {
        var runs = header(["Calories", "Fat (g)", "Sodium (mg)", "Protein (g)"])
        runs += row("Soup", ["200", "12%", "31 mL", "3"], y: 20) + row("Stew", ["300", "12%", "31 mL", "5%"], y: 33)
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.items.map(\.nutrients) == [[.energy: 200, .protein: 3], [.energy: 300]])
        let soup = draft.flags["soup|"] ?? [], stew = draft.flags["stew|"] ?? []
        #expect(soup.contains(.notANumber(.totalFat, text: "12%")))
        #expect(soup.contains(.notANumber(.sodium, text: "31 mL")))
        #expect(!soup.contains(.fewValues))
        #expect(stew.contains(.fewValues))
        #expect(MenuItemFlag.notANumber(.sodium, text: "31 mL").message(energyUnit: .kilocalories)
            == "The menu shows “31 mL” for Sodium, which can’t be read as an amount.")
    }

    /// Unknown headers may be suggested a nutrient; those a rule refuses may
    /// not, but the user can still choose one.
    @Test func refusedColumnsAreNeverSuggested() throws {
        let refused = [
            "Vitamin D (IU)", "Salt (g)", "Cholesterol (g)", "Calories from Fat", "Net Carbs (g)", "Saturated + Trans Fat (g)",
            "Weight Watchers Points",
        ]
        var runs = header(["Calories", "Fat (g)", "Protein (g)", "Roughage (g)"] + refused)
        runs += row("Soup", (1...11).map(String.init), y: 20)
        var draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.tables[0].columns.map(\.headerText).suffix(7) == refused[...])
        #expect(draft.tables[0].columns.suffix(8).allSatisfy { $0.role == .notUsed })
        #expect(draft.unrecognisedHeaders.map(\.headerText) == ["Roughage (g)"])

        let before = draft.items
        for header in refused { draft.applySuggestion(.sodium, forHeader: header) }
        #expect(draft.items == before)
        draft.setRole(.nutrient(.sodium), table: 0, column: 5)
        #expect(draft.items[0].nutrients[.sodium] == 6000)
    }

    /// A table needs three nutrient columns. One a rule refuses still names
    /// a nutrient.
    @Test func refusedColumnsStillMakeATable() throws {
        let runs = header(["Calories", "Fat (g)", "Net Carbs (g)"]) + row("Soup", ["200", "8", "12"], y: 20)
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        #expect(draft.items.map(\.nutrients) == [[.energy: 200, .totalFat: 8]])
    }

    /// Same-named foods of different sections are told apart by the section,
    /// whatever their order, and within one by order.
    @Test func repeatedNamesAreKeyedByTheirSection() throws {
        func keys(_ foods: [(section: String?, energy: String)]) throws -> [String: Double] {
            var runs = header(["Calories", "Fat (g)", "Protein (g)"])
            for (index, food) in foods.enumerated() {
                let y = 20 + 40 * Double(index)
                if let section = food.section { runs.append(run(section, x: 0, y: y, height: 10)) }
                runs += row("Fries", [food.energy, "8", "3"], y: y + 16)
            }
            let items = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs)).items
            #expect(items.count == foods.count)
            return try Dictionary(items.map { ($0.key, try #require($0.nutrients[.energy])) }, uniquingKeysWith: { _, _ in
                Issue.record("Two foods share a key")
                return 0
            })
        }
        let kids = (section: String?.some("Kids  Menu"), energy: "200"), sides = (section: String?.some("Sides"), energy: "400")
        let menu = try keys([kids, sides])
        #expect(menu["fries|"] == nil)
        #expect(try keys([sides, kids]) == menu)
        #expect(try keys([(section: "KIDS MENU", energy: "200"), sides]) == menu)
        #expect(try keys([sides]) == ["fries|": 400])

        // Two in one section: the other section's key doesn't change.
        let three = try keys([kids, sides, (section: "Sides", energy: "500")])
        #expect(three.count == 3)
        #expect(menu.allSatisfy { three[$0.key] == $0.value })
        // Names with a key's own separators in them.
        let marked = [("Sides", "1"), ("Sides", "2"), ("Sides#2", "3"), ("Sides|#2", "4"), ("Sides|", "5")]
            .map { (section: String?.some($0.0), energy: $0.1) }
        #expect(try keys(marked) == keys([marked[4], marked[3], marked[2], marked[0], marked[1]]))
    }

    @Test func labelChecksAreKept() throws {
        var runs = header(["Calories", "Fat (g)", "Carbs (g)", "Protein (g)"])
        runs += row("Toast", ["900", "1", "20", "3"], y: 20)
        let draft = try MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs))
        let item = try #require(draft.items.first)
        #expect(item.servingText == nil)
        let flags = draft.flags[item.key] ?? []
        #expect(flags.contains(.label(LabelFlag(field: .servingWeight, reason: .missingServingWeight))))
        #expect(flags.contains(.label(LabelFlag(
            field: .nutrient(.energy), reason: .energyMismatch(stated: 900, computed: 101)))))
        #expect(flags.allSatisfy { !$0.message(energyUnit: .kilocalories).isEmpty })
    }

    @Test func tableWithoutEnergyIsRefused() {
        var runs = header(["Fat (g)", "Sodium (mg)", "Protein (g)"])
        runs += row("Toast", ["1", "120", "3"], y: 20)
        let document = MenuDocument(kind: .pdf, runs: runs)
        #expect(throws: MenuReadError.noEnergyColumn) { try MenuImportReader.read(document) }
    }

    @Test func threeLineNutrientList() throws {
        let lines = [("Calories", "540"), ("Fat", "29 g"), ("Protein", "22 g")]
        var runs = [run("Bacon Egger", x: 0, y: 0, height: 14)]
        for (index, line) in lines.enumerated() {
            let y = 24 + 13 * Double(index)
            runs += [run(line.0, x: 0, y: y), run(line.1, x: 200, y: y)]
        }
        let document = MenuDocument(kind: .webPage, runs: runs)
        #expect(MenuNutrientListReader.items(in: document).map(\.name) == ["Bacon Egger"])
        let item = try #require(try MenuImportReader.read(document).items.first)
        #expect(item.nutrients == [.energy: 540, .totalFat: 29, .protein: 22])
        #expect(item.section == "Bacon Egger")

        // Two lines, or three without energy, aren't a list.
        for dropped in [0, 2] {
            var short = document
            short.runs.removeAll { $0.text == lines[dropped].0 }
            #expect(throws: MenuReadError.noNutritionFound) { try MenuImportReader.read(short) }
        }
    }

    /// Each value printed before its label, in one line or several.
    @Test func listOfValuesBeforeTheirLabels() throws {
        let cells = ["540", "Calories", "29 g", "Fat", "40%", "45 g", "Carbs", "22 g", "Protein"]
        let oneLine = cells.enumerated().map { run($1, x: 80 * Double($0), y: 24) }
        let lines = cells.filter { $0 != "40%" }.enumerated().map { run($1, x: 80 * Double($0 % 2), y: 24 + 13 * Double($0 / 2)) }
        for runs in [oneLine, lines] {
            let document = MenuDocument(kind: .webPage, runs: [run("Bacon Egger", x: 0, y: 0, height: 14)] + runs)
            let item = try #require(try MenuImportReader.read(document).items.first)
            #expect(item.name == "Bacon Egger")
            #expect(item.nutrients == [.energy: 540, .totalFat: 29, .totalCarbohydrate: 45, .protein: 22])
        }
    }

    /// One large value and its label, beside a list with labels first.
    @Test func aValueBesideAListWithLabelsFirst() throws {
        let cells = ["540", "Calories", "Fat", "29 g", "Protein", "22 g"]
        let runs = [run("Bacon Egger", x: 0, y: 0, height: 14)] + cells.enumerated().map { run($1, x: 80 * Double($0), y: 24) }
        let item = try #require(try MenuImportReader.read(MenuDocument(kind: .webPage, runs: runs)).items.first)
        #expect(item.nutrients == [.energy: 540, .totalFat: 29, .protein: 22])
    }

    /// The daily value after an amount, with or without brackets, in the
    /// amount's cell or its own.
    @Test(arguments: ["40%", "(40%)", "40 % DV", "<1%"])
    func listAmountsBeforeAPercentage(percentage: String) throws {
        var runs = [run("Bacon Egger", x: 0, y: 0, height: 14), run("Calories 540", x: 0, y: 24)]
        runs += [run("Fat 29 g \(percentage)", x: 0, y: 37)]
        runs += [run("Carbs", x: 0, y: 50), run("45 g \(percentage)", x: 100, y: 50)]
        runs += [run("Protein", x: 0, y: 63), run("22 g", x: 100, y: 63), run(percentage, x: 200, y: 63)]
        let item = try #require(try MenuImportReader.read(MenuDocument(kind: .webPage, runs: runs)).items.first)
        #expect(item.nutrients == [.energy: 540, .totalFat: 29, .totalCarbohydrate: 45, .protein: 22])
    }

    /// A list's value for two sizes is flagged, as a table's is.
    @Test func listValuesWithTwoNumbersAreFlagged() throws {
        let lines = [("Calories", "540"), ("Fat", "29 g"), ("Carbs", "45 g"), ("Protein", "22/44")]
        var runs = [run("Bacon Egger", x: 0, y: 0, height: 14), run("Sodium 600/900 mg", x: 0, y: 76)]
        for (index, line) in lines.enumerated() {
            runs += [run(line.0, x: 0, y: 24 + 13 * Double(index)), run(line.1, x: 200, y: 24 + 13 * Double(index))]
        }
        let draft = try MenuImportReader.read(MenuDocument(kind: .webPage, runs: runs))
        #expect(draft.items.map(\.nutrients) == [[.energy: 540, .totalFat: 29, .totalCarbohydrate: 45]])
        #expect(draft.flags["bacon egger|"]?.contains(.notANumber(.protein, text: "22/44")) == true)
        #expect(draft.flags["bacon egger|"]?.contains(.notANumber(.sodium, text: "600/900 mg")) == true)
    }

    @Test(arguments: [
        (MenuNameHints(documentTitle: "Juniper Lane Grill", fileName: "other.pdf"), "Juniper Lane Grill"),
        (MenuNameHints(documentTitle: "Untitled", fileName: "juniper_lane-grill-nutrition-guide-2026.pdf"), "juniper lane grill"),
        (MenuNameHints(documentTitle: "final_v2.pdf", pageTitle: "Juniper Lane | Nutrition"), "Juniper Lane"),
        (MenuNameHints(documentTitle: "Nutritional Information", fileName: "menu-2025.pdf", host: "www.juniperlane.ca"), "Juniperlane"),
        (MenuNameHints(), ""),
    ])
    func suggestedNames(hints: MenuNameHints, name: String) throws {
        var runs = header(["Calories", "Fat (g)", "Sodium (mg)"])
        runs += row("Toast", ["90", "1", "120"], y: 20)
        let document = MenuDocument(kind: .pdf, runs: runs, hints: hints)
        #expect(try MenuImportReader.read(document).suggestedName == name)
    }

    // MARK: - Helpers

    private func run(_ text: String, x: Double, y: Double, height: Double = 7) -> PositionedText {
        PositionedText(text: text, x: x, y: y, width: 3.5 * Double(text.count), height: height)
    }

    /// Header cells 60 wide, 80 apart, from x 100.
    private func header(_ texts: [String]) -> [PositionedText] {
        texts.enumerated().map {
            PositionedText(text: $0.element, x: 100 + 80 * Double($0.offset), y: 0, width: 60, height: 7)
        }
    }

    private func row(_ name: String, _ values: [String], y: Double) -> [PositionedText] {
        [run(name, x: 0, y: y)]
            + values.enumerated().map { run($0.element, x: 105 + 80 * Double($0.offset), y: y) }
    }

    private func decode<Value: Decodable>(_ folder: String, _ name: String) throws -> Value {
        let url = try #require(Bundle.module.url(
            forResource: name, withExtension: "json", subdirectory: "\(Self.folder)/\(folder)"))
        return try JSONDecoder().decode(Value.self, from: Data(contentsOf: url))
    }
}

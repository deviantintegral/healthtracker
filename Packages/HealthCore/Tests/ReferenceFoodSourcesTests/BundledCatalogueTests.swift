import Foundation
import HealthCore
import HealthCoreReferenceData
import Testing
@testable import ReferenceFoodSources

/// Checks the committed ReferenceFoods.json, as the app loads it. Spot
/// values were copied from the source files' rows when the catalogue was
/// generated (December 2026).
@Suite("Bundled reference catalogue")
struct BundledCatalogueTests {
    let catalogue: ReferenceCatalogue

    init() throws {
        catalogue = try #require(ReferenceCatalogue.bundled)
    }

    @Test("Credits every source, as pinned")
    func header() {
        #expect(catalogue.sources == PinnedSources.sources)
        #expect(catalogue.sources.map(\.id) == [.cnf, .fdc, .cofid])
        for source in catalogue.sources {
            #expect(!source.citation.isEmpty)
            #expect(source.licenceURL.hasPrefix("https://"))
            #expect(source.endorsement.contains("ndorse"))
        }
        #expect(catalogue.source(.cnf)?.citation == "Canadian Nutrient File, Health Canada, 2026")
    }

    @Test("Every row of each source ships, less the rows the generator lists as skipped")
    func counts() {
        // The generator's report: every row of CNF and SR Legacy; Foundation
        // Foods less 50 rows without an energy value; FNDDS less "Milk,
        // human", which has no nutrients; CoFID less 33 rows without an
        // energy value (mostly spices, "N") and the two rows sharing 13-669.
        let counts = Dictionary(grouping: catalogue.foods, by: \.dataset).mapValues(\.count)
        #expect(counts == [.cnf: 5993, .fdcSRLegacy: 7793, .fdcFoundation: 374, .fdcSurvey: 5431, .cofid: 2852])
    }

    @Test("Every food is complete, unique and from a dataset it names")
    func integrity() {
        #expect(Set(catalogue.foods.map(\.id)).count == catalogue.foods.count)
        for food in catalogue.foods {
            #expect(!food.name.isEmpty)
            // Salt, water and plain tea have 0 kcal; every food states energy.
            #expect((food.nutrients[.energy] ?? -1) >= 0, "\(food.id) has no energy")
            #expect(ReferenceFood.source(ofID: food.id) == food.source)
            #expect(food.portions.allSatisfy { ($0.grams ?? 0) > 0 })
        }
        // Every dataset ships.
        #expect(Set(catalogue.foods.map(\.dataset)) == Set(ReferenceDataset.allCases))
    }

    @Test("Expected staples are found", arguments: [
        "apple raw", "banana raw", "carrot raw", "potato", "wheat flour white", "whole wheat flour",
        "sugars granulated", "sugar brown", "butter", "egg whole raw", "milk", "rice white", "oats", "chicken breast",
    ])
    func staples(query: String) {
        #expect(!catalogue.search(query, region: "CA").isEmpty, "Nothing for \(query)")
    }

    struct Spot: Sendable, CustomStringConvertible {
        var id: String
        var name: String
        var values: [Nutrient: Double]
        var portions: [ServingSize]?
        var description: String { id }
    }

    @Test("Spot values match the source rows", arguments: [
        // CNF 2026 Nutrient_Amount.csv rows for food 1696 and 4318.
        Spot(id: "cnf:1696", name: "Apple, raw, with skin", values: [.energy: 52, .protein: 0.26, .totalFat: 0.17, .totalCarbohydrate: 13.81, .sodium: 1]),
        Spot(id: "cnf:4318", name: "Sweets, sugars, granulated (white)", values: [.energy: 387, .protein: 0, .totalFat: 0, .totalCarbohydrate: 99.8, .sodium: 1]),
        // SR Legacy apple and white flour.
        Spot(id: "fdc:171688", name: "Apples, raw, with skin (Includes foods for USDA's Food Distribution Program)", values: [.energy: 52, .protein: 0.26, .totalFat: 0.17, .totalCarbohydrate: 13.8, .sodium: 1]),
        Spot(id: "fdc:168894", name: "Wheat flour, white, all-purpose, enriched, bleached", values: [.energy: 364, .protein: 10.3, .totalFat: 0.98, .totalCarbohydrate: 76.3, .sodium: 2]),
        // CoFID 2021 Proximates and Inorganics rows for 14-319.
        Spot(id: "cofid:14-319", name: "Apples, eating, raw, flesh and skin", values: [.energy: 51, .protein: 0.6, .totalFat: 0.5, .totalCarbohydrate: 11.6, .sodium: 1]),
        // Rows the old subset rules left out, from the same files: a CNF
        // row supplied by its manufacturer (food source 26) ...
        Spot(id: "cnf:1230", name: "Cereal, ready to eat, Alpen (muesli), Weetabix", values: [.energy: 386, .protein: 11, .totalFat: 5.5, .totalCarbohydrate: 73, .sodium: 50]),
        // ... a branded breakfast cereal ...
        Spot(id: "cnf:1475", name: "Cereal, ready to eat, Cheerios, General Mills", values: [.energy: 397, .protein: 12.88, .totalFat: 6.35, .totalCarbohydrate: 72.73, .sodium: 690]),
        // ... a USDA fast food ...
        Spot(id: "fdc:173292", name: "Fast Food, Pizza Chain, 14\" pizza, cheese topping, regular crust", values: [.energy: 266, .protein: 11.4, .totalFat: 9.69, .totalCarbohydrate: 33.3, .sodium: 598]),
        // ... a beer ...
        Spot(id: "fdc:168746", name: "Alcoholic beverage, beer, regular, all", values: [.energy: 43, .protein: 0.46, .totalFat: 0, .totalCarbohydrate: 3.55, .sodium: 4]),
        // ... and a CoFID row weighed with its bones.
        Spot(id: "cofid:18-298", name: "Chicken, whole, raw, meat and skin, weighed with bone", values: [.energy: 131, .protein: 12.4, .totalFat: 9, .totalCarbohydrate: 0, .sodium: 45]),
        // A Foundation Food with only Atwater energy (Specific: 58.2).
        Spot(id: "fdc:1750340", name: "Apples, fuji, with skin, raw", values: [.energy: 58.2, .protein: 0.148, .totalFat: 0.162, .totalCarbohydrate: 15.7, .sodium: 1.01]),
        // FNDDS rows from surveyDownload.json (2024-10-31): a stir-fry, a
        // sandwich and a drink.
        Spot(
            id: "fndds:27445110",
            name: "Chicken or turkey and vegetables including carrots, broccoli, and/or dark-green leafy; no potatoes, soy-based sauce",
            values: [.energy: 95, .protein: 8.18, .totalFat: 4.56, .totalCarbohydrate: 5.38, .sodium: 413],
            portions: [ServingSize(name: "1 cup", grams: 217, milliliters: 236.588)]
        ),
        Spot(
            id: "fndds:27510155", name: "Cheeseburger, NFS",
            values: [.energy: 296, .protein: 17.9, .totalFat: 16.2, .totalCarbohydrate: 18.7, .sodium: 438],
            portions: [ServingSize(name: "1 cheeseburger", grams: 165)]
        ),
        Spot(
            id: "fndds:92101900", name: "Coffee, Latte",
            values: [.energy: 43, .protein: 2.81, .totalFat: 1.61, .totalCarbohydrate: 4.35, .sodium: 35, .dietaryFiber: 0],
            portions: [
                ServingSize(name: "1 fl oz", grams: 30, milliliters: 29.574), ServingSize(name: "1 cup (8 fl oz)", grams: 240, milliliters: 236.588),
                ServingSize(name: "1 small", grams: 360), ServingSize(name: "1 medium", grams: 480), ServingSize(name: "1 large", grams: 600),
            ]
        ),
    ])
    func spotValues(spot: Spot) throws {
        let food = try #require(catalogue.food(id: spot.id))
        #expect(food.name == spot.name)
        for (nutrient, value) in spot.values {
            #expect(food.nutrients[nutrient] == value, "\(spot.id) \(nutrient)")
        }
        if let portions = spot.portions {
            #expect(food.portions == portions)
        }
    }

    struct Ranking: Sendable, CustomStringConvertible {
        var query: String
        /// The first results: the staple's everyday forms (`EverydayForms`).
        var first: [String]
        /// A plain food that must stay near the top, and how near.
        var staple: String
        var within: Int
        var description: String { query }
    }

    @Test("Plain queries in Canada still lead with plain foods", arguments: [
        Ranking(query: "apple", first: ["cnf:1696", "fdc:171688", "cofid:14-319"], staple: "cnf:7218", within: 15),
        // Fluid milk, not condensed or dried milk.
        Ranking(query: "milk", first: ["cnf:61", "cnf:63", "cnf:113", "cnf:114", "fdc:171267"], staple: "cofid:12-313", within: 10),
        Ranking(query: "flour", first: ["cnf:6642", "cnf:4501", "fdc:168894", "cofid:11-886"], staple: "fdc:789890", within: 30),
        Ranking(query: "chicken", first: ["cnf:841", "cnf:842", "fdc:171077"], staple: "cnf:832", within: 10),
        Ranking(query: "rice", first: ["cnf:4523", "cnf:4471", "fdc:168878"], staple: "fdc:168877", within: 5),
        // CNF's "Sweets, sugars, brown" follows the everyday forms.
        Ranking(query: "sugar", first: ["cnf:4318", "fdc:169655", "cofid:17-063"], staple: "cnf:4317", within: 5),
        // Queries with no everyday forms, which CNF names group first.
        Ranking(query: "barley", first: ["cnf:4873", "cnf:4486"], staple: "fdc:170283", within: 10),
        Ranking(query: "quinoa", first: ["cnf:5917"], staple: "fdc:168917", within: 5),
        Ranking(query: "salmon", first: ["cnf:3183", "cnf:3182"], staple: "cnf:3049", within: 5),
    ])
    func ranking(_ ranking: Ranking) {
        let ids = catalogue.search(ranking.query, region: "CA").map(\.id)
        #expect(Array(ids.prefix(ranking.first.count)) == ranking.first)
        #expect(ids.prefix(ranking.within).contains(ranking.staple), "\(ranking.staple) isn't in the first \(ranking.within)")
        // Mixed dishes and branded rows don't lead: after the everyday
        // forms, the first ten all start with the food searched for, after
        // their source's group if they have one ("Apple, canned" and
        // "Grains, rice, brown", not "Pie, apple").
        let everyday = Set(EverydayForms.byQuery[ranking.query] ?? [])
        let leading = ids.prefix(10).filter { !everyday.contains($0) }.compactMap { catalogue.food(id: $0) }
        #expect(leading.allSatisfy { Self.ownName(of: $0).first?.hasPrefix(ranking.query) == true }, "\(leading.map(\.name))")
    }

    /// The words of a food's name, without its source's group before it.
    static func ownName(of food: ReferenceFood) -> [String] {
        let parts = food.name.split(separator: ",", maxSplits: 1).map(String.init)
        guard parts.count == 2, GroupPrefixes.bySource[food.source]?.contains(GroupPrefixes.key(for: parts[0])) == true else {
            return SearchText.words(in: food.name)
        }
        return SearchText.words(in: parts[1])
    }

    @Test("Every listed group is in use, before a food's own name", arguments: GroupPrefixes.bySource.flatMap { source, names in
        names.sorted().map { GroupUse(source: source, name: $0) }
    })
    func groupPrefixesInUse(_ use: GroupUse) {
        let rows = catalogue.foods.filter { food in
            food.source == use.source && food.name.contains(",") && GroupPrefixes.key(for: String(food.name.prefix { $0 != "," })) == use.name
        }
        #expect(!rows.isEmpty, "No \(use.source) name starts with \(use.name)")
    }

    struct GroupUse: Sendable, CustomStringConvertible {
        var source: ReferenceSource
        var name: String
        var description: String { "\(source.rawValue): \(name)" }
    }

    @Test("A group before the name doesn't promote unrelated foods")
    func groupPrefixNoise() {
        // "Alcohol, rice (sake)" and "Snacks, rice cakes" match only part
        // of their own first segment, so they stay out of the first ten.
        let rice = catalogue.search("rice", region: "CA").prefix(10).map(\.name)
        #expect(!rice.contains { $0.hasPrefix("Alcohol") || $0.hasPrefix("Snacks") }, "\(rice)")
        // Beer, not Beerwurst; tuna, not tuna salad.
        #expect(catalogue.search("beer", region: "CA").first?.name.hasPrefix("Alcohol, beer") == true)
        #expect(catalogue.search("tuna", region: "CA").first?.name.hasPrefix("Fish, tuna") == true)
        // USDA names tuna both ways ("Tuna, ahi", "Fish, tuna, light"): no
        // tuna salad or casserole among the first ten.
        let tuna = catalogue.search("tuna", region: "US").prefix(10)
        #expect(tuna.allSatisfy { Self.ownName(of: $0).first == "tuna" }, "\(tuna.map(\.name))")
        #expect(tuna.contains { $0.name.hasPrefix("Fish, tuna") })
        // CNF's honey, then the other sources' "Honey".
        #expect(catalogue.search("honey", region: "CA").prefix(2).map(\.id) == ["cnf:4294", "fdc:169640"])
        // Fresh before dried: the processed-form rule still applies.
        #expect(catalogue.search("parsley", region: "CA").prefix(2).map(\.id) == ["cnf:2405", "cnf:197"])
        // CNF's cornmeal is "Grains, cornmeal (yellow), …": an everyday form.
        #expect(catalogue.search("cornmeal", region: "CA").first?.id == "cnf:4470")
    }

    @Test("Every everyday form exists and leads its staple's search", arguments: EverydayForms.staples.flatMap(\.queries))
    func everydayFormsExist(query: String) throws {
        let ids = try #require(EverydayForms.byQuery[query])
        for id in ids {
            #expect(catalogue.food(id: id) != nil, "\(id) isn't in the catalogue")
        }
        // Each matches the query, so all of them make the first places.
        let results = catalogue.search(query, region: "CA").map(\.id)
        #expect(Set(results.prefix(ids.count)) == Set(ids), "\(Set(ids).subtracting(results.prefix(ids.count)))")
    }

    struct Lead: Sendable, CustomStringConvertible {
        var query: String
        var region: String
        var description: String { "\(query) in \(region)" }
    }

    @Test("Each region sees its own source's everyday form first", arguments: EverydayForms.staples.flatMap { staple in
        staple.queries.flatMap { query in ["CA", "US", "GB"].map { Lead(query: query, region: $0) } }
    })
    func everydayFormLeads(_ lead: Lead) throws {
        let own = try #require(ReferenceSource.ranking(forRegion: lead.region).first)
        let ids = try #require(EverydayForms.byQuery[lead.query])
        let expected = try #require(ids.first { ReferenceFood.source(ofID: $0) == own }, "no \(own) form for \(lead.query)")
        #expect(catalogue.search(lead.query, region: lead.region).first?.id == expected)
    }

    @Test("Searching milk leads with fluid milk in every region")
    func milkSearch() {
        let canada = catalogue.search("milk", region: "CA")
        #expect(canada.first?.name == "Milk, fluid, partly skimmed, 2% M.F.")
        let processed = ["condensed", "dry", "powder", "evaporated"]
        #expect(!canada.prefix(10).contains { food in processed.contains { SearchText.words(in: food.name).contains($0) } }, "\(canada.prefix(10).map(\.name))")
        #expect(catalogue.search("milk", region: "US").first?.id == "fdc:171267")
        #expect(catalogue.search("milk", region: "GB").first?.id == "cofid:12-313")
        // Asking for a processed form still finds it first.
        #expect(catalogue.search("condensed milk", region: "CA").first?.id == "cnf:68")
    }

    @Test("Searching pizza finds the mixed dishes that used to be left out")
    func pizzaSearch() {
        let results = catalogue.search("pizza", region: "CA")
        #expect(results.count == ReferenceCatalogue.searchLimit)
        #expect(results.first?.id == "cnf:7654")
        // CNF's frozen pizzas, then USDA's and CoFID's pizzas.
        #expect(Set(results.map(\.source)) == [.cnf, .fdc, .cofid])
        #expect(results.contains { $0.id == "cofid:11-936" })
    }

    @Test("Dishes as eaten come from FNDDS", arguments: ["US", "CA"])
    func dishSearches(region: String) throws {
        // No FNDDS name says "stir fry"; its category "Stir-fry and
        // soy-based sauce mixtures" does. CNF's "Stir fry with chicken"
        // matches by name, so it comes first.
        let stirFry = catalogue.search("chicken stir fry", region: region)
        #expect(stirFry.first?.id == "cnf:6770")
        #expect(stirFry.dropFirst().allSatisfy { $0.dataset == .fdcSurvey && $0.group == "Stir-fry and soy-based sauce mixtures" })
        #expect(stirFry.contains { $0.id == "fndds:27445110" })
        // Its "1 cup" logs in grams.
        let dish = try #require(catalogue.food(id: "fndds:27445110"))
        #expect(dish.portions.first { $0.name == "1 cup" }?.grams == 217)

        // Cheeseburgers: FNDDS leads, CNF's and USDA's other rows follow.
        let cheeseburger = catalogue.search("cheeseburger", region: region)
        #expect(cheeseburger.prefix(10).allSatisfy { $0.dataset == .fdcSurvey })
        #expect(cheeseburger.contains { $0.id == "fndds:27510155" })

        // Lattes: CNF's latte matches the whole first segment ("Coffee
        // latte") and ranks first; FNDDS's lattes follow.
        let latte = catalogue.search("latte", region: region)
        #expect(latte.first?.id == "cnf:6704")
        #expect(latte.contains { $0.id == "fndds:92101900" })
        #expect(latte.filter { $0.dataset == .fdcSurvey }.count >= 20)
    }

    @Test("Searching apple in Canada shows CNF first and every dataset but FNDDS")
    func appleSearch() {
        let results = catalogue.search("apple", region: "CA")
        #expect(results.first?.dataset == .cnf)
        // FNDDS's apples come after USDA's other apples, which fill USDA's
        // share of the list.
        #expect(Set(results.map(\.dataset)) == Set(ReferenceDataset.allCases).subtracting([.fdcSurvey]))
        // The plain apples of every source, including CoFID's, make the list.
        let ids = Set(results.map(\.id))
        #expect(ids.isSuperset(of: ["cnf:1696", "fdc:171688", "fdc:1750340", "cofid:14-319"]))
    }

    @Test("Searching all-purpose flour in Canada finds each source's flour")
    func flourSearch() {
        let ids = Set(catalogue.search("all purpose flour", region: "CA").map(\.id))
        #expect(ids.isSuperset(of: ["cnf:6642", "fdc:168894", "fdc:789890"]))
        // The flour the UI test logs by the cup.
        let cup = catalogue.search("all-purpose flour bleached enriched", region: "CA")
        #expect(cup.contains { $0.id == "fdc:168894" && $0.portions.contains { $0.name == "1 cup" } })
    }

    @Test("Milk offers millilitres from its own measures, and starts in them")
    func milkInMillilitres() throws {
        let milk = try #require(catalogue.food(id: "cnf:61"))
        #expect(milk.name == "Milk, fluid, partly skimmed, 2% M.F.")
        let glass = try #require(milk.portions.first { $0.name == "250 ml" })
        #expect(glass.milliliters == 250)
        #expect(glass.grams == 257.819)
        let rules = AmountRules(basis: milk.labelBasis, servings: milk.portions, foodName: milk.name)
        #expect(rules.units == [.grams, .milliliters])
        #expect(rules.defaultAmount(lastAmount: nil) == .milliliters(100))
        // USDA's "1 cup" measures a volume too.
        let usMilk = try #require(catalogue.food(id: "fdc:171267"))
        #expect(usMilk.portions.first { $0.name == "1 cup" }?.milliliters == 236.588)
        #expect(AmountRules(basis: usMilk.labelBasis, servings: usMilk.portions, foodName: usMilk.name).units.contains(.milliliters))
    }

    @Test("Rows show energy for one item where the source has one, and odd portion names are tidied")
    func naturalPortionsAndTidiedNames() throws {
        let canada = Locale(identifier: "en_CA")
        // CNF's apple: 52 kcal per 100 g, re-expressed for its 182 g medium fruit.
        let apple = try #require(catalogue.food(id: "cnf:1696"))
        let medium = try #require(apple.naturalPortion)
        #expect(medium.name == "1 medium fruit (7cm dia)")
        #expect(PortionText.natural(medium, locale: canada) == "1 medium fruit (182 g)")
        #expect(apple.nutrients[.energy] == 52)
        #expect(abs(try #require(apple.kilocalories(in: medium)) - 94.64) < 1e-9)
        // CoFID has no portions, and USDA's flour only a cup: per 100 g.
        #expect(try #require(catalogue.food(id: "cofid:14-319")).naturalPortion == nil)
        #expect(try #require(catalogue.food(id: "fdc:168894")).naturalPortion == nil)

        // FNDDS's whole milk: its add-in amounts ship as published but
        // aren't offered as units.
        let milk = try #require(catalogue.food(id: "fndds:11111000"))
        #expect(milk.portions.contains { $0.name == "Guideline amount per fl oz of beverage" })
        #expect(milk.naturalPortion == nil)
        let units = AmountRules(basis: milk.labelBasis, servings: milk.portions, foodName: milk.name).units
        #expect(units == [.grams, .milliliters, .serving("1 cup"), .serving("1 fl oz"), .serving("1 individual school container")])

        // CNF's dehydrated gravy keeps its source name and reads tidied.
        let gravy = try #require(catalogue.food(id: "cnf:1000"))
        let makes = try #require(gravy.portions.first { $0.name == "amount to make 100ml" })
        #expect(PortionText.tidied(makes.name) == "Makes 100 ml")
        #expect(PortionText.servings(2, of: makes.name, size: makes, locale: canada) == "2 × Makes 100 ml · 8 g")
        #expect(gravy.naturalPortion == nil)

        // Every natural portion is one counted item with a weight.
        for food in catalogue.foods {
            guard let portion = food.naturalPortion else { continue }
            #expect(portion.name.hasPrefix("1 "), "\(food.id): \(portion.name)")
            #expect((portion.grams ?? 0) > 0, "\(food.id): \(portion.name)")
        }
    }
}

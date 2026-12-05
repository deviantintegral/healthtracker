import Foundation
import HealthCore
import Testing
@testable import ReferenceFoodSources

/// The mappers on small committed excerpts of each source format (a few
/// rows each, some changed to exercise a case), not the full files.
@Suite("Reference food source mappers")
struct SourceMapperTests {
    static func fixture(_ path: String) -> URL {
        Bundle.module.url(forResource: "Fixtures", withExtension: nil)!.appendingPathComponent(path)
    }

    @Test("USDA: nutrient codes, energy fallback, unit conversion and portions")
    func fdc() throws {
        let foundation = try FDCMapper.decode(Data(contentsOf: Self.fixture("fdc/foundation.json")))
            .compactMap { try FDCMapper.map($0, dataset: .fdcFoundation) }
        let byID = Dictionary(uniqueKeysWithValues: foundation.map { ($0.id, $0) })

        // No 208 Energy: Atwater Specific (958) before General (957).
        let fuji = try #require(byID["fdc:1750340"])
        #expect(fuji.dataset == .fdcFoundation)
        #expect(fuji.nutrients == NutrientValues([
            .energy: 58.2, .protein: 0.148, .totalFat: 0.162, .totalCarbohydrate: 15.7, .totalSugars: 13.3, .sodium: 1.01,
        ]))
        // RACC is a reference amount, not a portion.
        #expect(fuji.portions == [ServingSize(name: "1 cup, sliced", grams: 109)])

        // Only General energy; vitamin C published in g becomes mg exactly.
        let lentils = try #require(byID["fdc:2000001"])
        #expect(lentils.nutrients[.energy] == 360)
        #expect(lentils.nutrients[.vitaminC] == 4.5)
        // "100 g" adds nothing over entering grams.
        #expect(lentils.portions == [ServingSize(name: "2 tbsp", grams: 24)])

        // No energy at all: left out.
        #expect(byID["fdc:2000002"] == nil)

        let legacy = try FDCMapper.decode(Data(contentsOf: Self.fixture("fdc/srlegacy.json")))
            .compactMap { try FDCMapper.map($0, dataset: .fdcSRLegacy) }
        // Every row with energy ships: candy, a brand in capitals, beer and
        // baby food too.
        #expect(legacy.map(\.id) == ["fdc:171688", "fdc:169655", "fdc:169564", "fdc:171000", "fdc:171001", "fdc:171002"])
        let apple = legacy[0]
        #expect(apple.nutrients == NutrientValues([.energy: 52, .protein: 0.26, .totalFat: 0.17, .totalCarbohydrate: 13.8, .sodium: 1]))
        #expect(apple.portions == [
            ServingSize(name: "1 cup slices", grams: 109),
            ServingSize(name: "1 medium (3\" dia)", grams: 182),
            ServingSize(name: "0.5 cup, quartered or chopped", grams: 62.5),
        ])
        #expect(legacy[1].portions == [ServingSize(name: "1 cup", grams: 200)])
    }

    @Test("CNF: values as published, measures without refuse, every row")
    func cnf() throws {
        let foods = try CNFMapper.map(CNFMapper.Tables(directory: Self.fixture("cnf")))
        // Every row with energy ships: candy, a manufacturer-supplied row,
        // baby food and a branded cereal too.
        #expect(foods.map(\.id) == ["cnf:1696", "cnf:4318", "cnf:4319", "cnf:9001", "cnf:9002", "cnf:9003"])
        #expect(foods.first { $0.id == "cnf:9001" }?.name == "Juice, apple, store brand")
        let apple = foods[0]
        #expect(apple.name == "Apple, raw, with skin")
        #expect(apple.group == "Fruits and fruit juices")
        // kJ (268) isn't mapped; 0 is a published value, not unknown.
        #expect(apple.nutrients == NutrientValues([
            .energy: 52, .protein: 0.26, .totalFat: 0.17, .totalCarbohydrate: 13.81, .dietaryFiber: 1.9, .sodium: 1, .vitaminD: 0,
        ]))
        // Refuse and 100 g are dropped.
        #expect(apple.portions == [
            ServingSize(name: "100 ml slices", grams: 46.072),
            ServingSize(name: "100 ml chopped", grams: 52.832),
            ServingSize(name: "1 medium fruit (7cm dia)", grams: 182),
            ServingSize(name: "1 large fruit (8.3cm dia)", grams: 223),
        ])
        #expect(foods[1].name == "Sweets, sugars, granulated (white)")
        #expect(foods[1].portions.isEmpty)
    }

    @Test("CoFID: Tr is 0, N is unknown, every row ships")
    func cofid() throws {
        let workbook = try Workbook(directory: Self.fixture("cofid"))
        let foods = try CoFIDMapper.map(
            proximates: workbook.rows(ofSheet: CoFIDMapper.proximatesSheet),
            inorganics: workbook.rows(ofSheet: CoFIDMapper.inorganicsSheet),
            vitamins: workbook.rows(ofSheet: CoFIDMapper.vitaminsSheet)
        )
        // Rows weighed with inedible parts and alcoholic drinks ship too;
        // their names say what the 100 g covers.
        #expect(foods.map(\.id) == ["cofid:14-319", "cofid:17-063", "cofid:14-320", "cofid:17-001"])
        #expect(foods[2].name == "Apples, eating, raw, flesh and skin, weighed with core")
        #expect(foods[2].nutrients == NutrientValues([.energy: 41]))
        let apple = foods[0]
        #expect(apple.name == "Apples, eating, raw, flesh and skin")
        #expect(apple.group == "FA")
        #expect(apple.portions.isEmpty)
        // Retinol equivalents aren't RAE, so vitamin A stays unknown. The
        // stored 0.11999999999999999 (Excel writes 17 digits) is the number shown as 0.12.
        #expect(apple.nutrients == NutrientValues([
            .energy: 51, .protein: 0.6, .totalFat: 0.5, .totalCarbohydrate: 11.6, .totalSugars: 11.6, .dietaryFiber: 1.2,
            .saturatedFat: 0.12, .sodium: 1, .potassium: 100, .iron: 0.09, .vitaminD: 0, .vitaminC: 6,
        ]))
        #expect(apple.carbohydrateExcludesFibre)
        let sugar = foods[1]
        #expect(sugar.nutrients[.protein] == 0)
        #expect(sugar.nutrients[.iron] == 0)
        #expect(sugar.nutrients[.monounsaturatedFat] == nil)
    }

    @Test("Portion rules drop reference amounts and 100 g")
    func portionRules() {
        #expect(PortionRules.isDroppedPortion(name: "1 RACC"))
        #expect(PortionRules.isDroppedPortion(name: "1 NLEA serving"))
        #expect(PortionRules.isDroppedPortion(name: "100 g"))
        #expect(!PortionRules.isDroppedPortion(name: "100 ml chopped"))
    }

    @Test("Writes deterministic JSON that decodes to the same foods")
    func writer() throws {
        let foods = [
            ReferenceFood(id: "fdc:2", dataset: .fdcSRLegacy, name: "Apples, \"raw\"", group: "Fruits", nutrients: NutrientValues([.energy: 52, .protein: 0.26, .iron: 1e-05]), portions: [ServingSize(name: "1 medium (3\" dia)", grams: 182)]),
            ReferenceFood(id: "cnf:1", dataset: .cnf, name: "Crème fraîche", group: "Dairy", nutrients: NutrientValues([.energy: 9.54415])),
        ]
        let file = ReferenceCatalogueFile(sources: PinnedSources.sources, foods: foods)
        let data = try CatalogueWriter.write(file)
        #expect(try CatalogueWriter.write(file) == data)
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains(#"{"i":"cnf:1","d":"cnf","n":"Crème fraîche","g":"Dairy","v":{"energy":9.54415}}"#))
        #expect(text.contains(#""v":{"energy":52,"iron":1e-05,"protein":0.26},"p":[["1 medium (3\" dia)",182]]"#))
        let catalogue = try ReferenceCatalogue(data: data)
        #expect(catalogue.foods.map(\.id) == ["cnf:1", "fdc:2"])
        #expect(catalogue.food(id: "fdc:2")?.nutrients == foods[0].nutrients)
        #expect(catalogue.food(id: "fdc:2")?.name == "Apples, \"raw\"")
        #expect(catalogue.sources == PinnedSources.sources)
    }
}

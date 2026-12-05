import Foundation
import HealthCore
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

    @Test("Every food is complete, unique and from a dataset it names")
    func integrity() {
        #expect(catalogue.foods.count > 5000)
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

    @Test("Only the generic subset ships")
    func subset() {
        for food in catalogue.foods {
            switch food.dataset {
            case .fdcFoundation, .fdcSRLegacy:
                #expect(SubsetRules.fdcCategories.contains(food.group), "\(food.id) \(food.group)")
                #expect(!SubsetRules.hasFDCBrand(food.name), "\(food.id) \(food.name)")
            case .cnf:
                #expect(!["Babyfoods", "Fast Foods", "Mixed Dishes", "Snacks", "Breakfast cereals", "Baked Products", "Soups, Sauces and Gravies", "Sausages and Luncheon meats"].contains(food.group), "\(food.id) \(food.group)")
            case .cofid:
                #expect(SubsetRules.cofidGroups.contains(food.group), "\(food.id) \(food.group)")
                #expect(!SubsetRules.isCoFIDExcludedName(food.name), "\(food.id) \(food.name)")
            }
            #expect(!SubsetRules.isDenyListed(food.name), "\(food.id) \(food.name)")
            #expect(!SubsetRules.isAlcoholic(food.name), "\(food.id) \(food.name)")
        }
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
        // A Foundation Food with only Atwater energy (Specific: 58.2).
        Spot(id: "fdc:1750340", name: "Apples, fuji, with skin, raw", values: [.energy: 58.2, .protein: 0.148, .totalFat: 0.162, .totalCarbohydrate: 15.7, .sodium: 1.01]),
    ])
    func spotValues(spot: Spot) throws {
        let food = try #require(catalogue.food(id: spot.id))
        #expect(food.name == spot.name)
        for (nutrient, value) in spot.values {
            #expect(food.nutrients[nutrient] == value, "\(spot.id) \(nutrient)")
        }
    }

    @Test("Searching apple in Canada shows CNF first and every dataset")
    func appleSearch() {
        let results = catalogue.search("apple", region: "CA")
        #expect(results.first?.dataset == .cnf)
        #expect(Set(results.map(\.dataset)) == Set(ReferenceDataset.allCases))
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
}

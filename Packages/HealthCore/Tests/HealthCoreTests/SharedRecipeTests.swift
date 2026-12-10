import Foundation
import Testing
@testable import HealthCore

struct SharedRecipeTests {
    private static func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    private func fixture(_ name: String, extension ext: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    /// An 8×8 baseline JPEG (red), so tools can open the photo.
    private static let red = Data(base64Encoded: "/9j/4AAQSkZJRgABAgAAAQABAAD//gAQTGF2YzYxLjE5LjEwMQD/2wBDAAg+Pkk+SVVVVVVVVWRdZGhoaGRkZGRoaGhwcHCDg4NwcHBoaHBwfHyDg4+Tj4eHg4eTk5ubm7q6srLZ2eD/////xABMAAEBAAAAAAAAAAAAAAAAAAAABgEBAQAAAAAAAAAAAAAAAAAABgcQAQAAAAAAAAAAAAAAAAAAAAARAQAAAAAAAAAAAAAAAAAAAAD/wAARCAAIAAgDASIAAhEAAxEA/9oADAMBAAIRAxEAPwCLAFF/f//Z")!

    private static let serving = ServingSize(name: "serving")
    private static let halfCup = ServingSize(name: "1/2 cup", grams: 125)

    /// "Canadian Nutrient File, Health Canada, 2026": food 3393 as the
    /// bundled catalogue holds it, unchanged.
    private static let lentilValues: [Nutrient: Double] = [
        .calcium: 19, .cholesterol: 0, .dietaryFiber: 4.25, .energy: 116, .iron: 3.33, .monounsaturatedFat: 0.064,
        .polyunsaturatedFat: 0.175, .potassium: 369, .protein: 9.02, .saturatedFat: 0.053, .sodium: 2,
        .totalCarbohydrate: 20.13, .totalFat: 0.38, .totalSugars: 1.8, .transFat: 0, .vitaminA: 0, .vitaminC: 1.5, .vitaminD: 0,
    ]

    /// The recipe in `Fixtures/shared-recipe-v1.htrecipe`: Lentil Soup (with
    /// a photo) containing Vegetable Stock (a nested recipe of carrot and
    /// onion), a reference food, a barcoded food and an ingredient whose
    /// food the sender deleted. The stored labels are what the sender's app
    /// calculated; the recipient recalculates.
    private static var lentilSoup: SharedRecipe {
        let carrot = NutrientValues([.energy: 41, .protein: 0.93])
        let onion = NutrientValues([.energy: 40, .protein: 1.1])
        let stock = NutrientValues([.energy: 35.5, .protein: 0.8775])
        let lentils = NutrientValues(lentilValues)
        let tomatoes = NutrientValues([.energy: 25, .protein: 1, .sodium: 200])
        let oil = NutrientValues([.energy: 884, .totalFat: 100])
        let lentilPortions = [
            ServingSize(name: "100 ml", grams: 83.686), ServingSize(name: "125 ml", grams: 104.607),
            ServingSize(name: "250 ml", grams: 209.214), ServingSize(name: "175 ml", grams: 146.45),
        ]
        return SharedRecipe(
            exportedAt: date("2026-12-06T16:00:00Z").addingTimeInterval(0.25),
            appVersion: "0.10.0",
            recipeID: "food-1",
            foods: [
                HealthBackup.Food(
                    id: "food-1", name: "Lentil Soup", labelBasis: .serving(ServingSize(name: "serving", grams: 300)),
                    nutrients: NutrientValues([.energy: 206.7, .protein: 11.05075, .sodium: 320.4, .totalFat: 4.13]),
                    thumbnail: red, recipeServings: 4, recipeCookedWeightGrams: 1200,
                    incompleteNutrients: ["protein", "sodium", "totalFat"],
                    ingredients: [
                        HealthBackup.RecipeIngredient(
                            foodID: "food-2", amount: .servings(2, servingName: "serving"), name: "Vegetable Stock",
                            labelBasis: .serving(serving), servingSizes: [], nutrients: stock, incompleteNutrients: []
                        ),
                        HealthBackup.RecipeIngredient(
                            foodID: "food-5", amount: .grams(400), name: "Lentils, mature seeds, boiled",
                            labelBasis: .per100Grams, servingSizes: lentilPortions, nutrients: lentils, incompleteNutrients: []
                        ),
                        HealthBackup.RecipeIngredient(
                            foodID: "food-6", amount: .servings(1, servingName: "1 can"), name: "Diced Tomatoes", brand: "Pantry Co.",
                            labelBasis: .serving(halfCup), servingSizes: [ServingSize(name: "1 can", grams: 796)], nutrients: tomatoes,
                            incompleteNutrients: []
                        ),
                        HealthBackup.RecipeIngredient(
                            amount: .milliliters(15), name: "Olive Oil", labelBasis: .per100Milliliters, servingSizes: [],
                            nutrients: oil, incompleteNutrients: []
                        ),
                    ]
                ),
                HealthBackup.Food(
                    id: "food-2", name: "Vegetable Stock", labelBasis: .serving(serving), nutrients: stock,
                    recipeServings: 4, incompleteNutrients: [],
                    ingredients: [
                        HealthBackup.RecipeIngredient(
                            foodID: "food-3", amount: .grams(200), name: "Carrot", labelBasis: .per100Grams, servingSizes: [],
                            nutrients: carrot, incompleteNutrients: []
                        ),
                        HealthBackup.RecipeIngredient(
                            foodID: "food-4", amount: .grams(150), name: "Onion", labelBasis: .per100Grams, servingSizes: [],
                            nutrients: onion, incompleteNutrients: []
                        ),
                    ]
                ),
                HealthBackup.Food(id: "food-3", name: "Carrot", labelBasis: .per100Grams, servingSizes: [], nutrients: carrot),
                HealthBackup.Food(id: "food-4", name: "Onion", labelBasis: .per100Grams, servingSizes: [], nutrients: onion),
                HealthBackup.Food(
                    id: "food-5", name: "Lentils, mature seeds, boiled", labelBasis: .per100Grams, servingSizes: lentilPortions,
                    nutrients: lentils, referenceID: "cnf:3393"
                ),
                HealthBackup.Food(
                    id: "food-6", name: "Diced Tomatoes", brand: "Pantry Co.", labelBasis: .serving(halfCup),
                    servingSizes: [ServingSize(name: "1 can", grams: 796)], nutrients: tomatoes, barcode: "00068700100017"
                ),
            ]
        )
    }

    /// The fixture recipe with the food `id` changed by `change`.
    private func editing(_ id: String, _ change: (inout HealthBackup.Food) -> Void) -> SharedRecipe {
        var recipe = Self.lentilSoup
        let index = recipe.foods.firstIndex { $0.id == id }!
        change(&recipe.foods[index])
        return recipe
    }

    private func expectDamaged(_ recipe: SharedRecipe, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let file = try SharedRecipeCodec.encode(recipe)
        #expect(throws: SharedRecipeError.damaged, sourceLocation: sourceLocation) { try SharedRecipeCodec.decode(file) }
    }

    /// Rewrites the committed fixture from `lentilSoup`. Run with
    /// `WRITE_RECIPE_FIXTURES=<Fixtures folder>`.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["WRITE_RECIPE_FIXTURES"] != nil))
    func writeVersion1Fixture() throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["WRITE_RECIPE_FIXTURES"]))
        try SharedRecipeCodec.encode(Self.lentilSoup).write(to: folder.appendingPathComponent("shared-recipe-v1.htrecipe"))
    }

    @Test func aRecipeRoundTripsAsAnArchiveWithItsPhotoAsAFile() throws {
        let data = try SharedRecipeCodec.encode(Self.lentilSoup)
        #expect(try SharedRecipeCodec.decode(data) == Self.lentilSoup)

        let entries = try ZipArchive.read(data)
        #expect(entries.keys.sorted() == ["photos/food-1.jpg", "recipe.json"])
        #expect(data[30..<41].elementsEqual(Data("recipe.json".utf8)))
        #expect(entries["photos/food-1.jpg"] == Self.red)
        let document = try #require(entries["recipe.json"])
        let text = try #require(String(data: document, encoding: .utf8))
        #expect(text.contains("\"format\" : \"healthtracker-recipe\""))
        #expect(text.contains("\"thumbnail\" : \"photos/food-1.jpg\""))
        #expect(text.contains("\"exportedAt\" : \"2026-12-06T16:00:00.250Z\""))
    }

    @Test func theCommittedFixtureDecodesAndReencodesToTheSameBytes() throws {
        let file = try fixture("shared-recipe-v1", extension: "htrecipe")
        let recipe = try SharedRecipeCodec.decode(file)
        #expect(recipe == Self.lentilSoup)
        #expect(recipe.root?.name == "Lentil Soup")
        #expect(recipe.root?.thumbnail == Self.red)
        #expect(recipe.food(id: "food-5")?.referenceID == "cnf:3393")
        #expect(recipe.food(id: "food-6")?.barcode.flatMap { GTIN($0) }?.digits == "00068700100017")
        #expect(recipe.root?.ingredients?.last?.foodID == nil)
        #expect(try SharedRecipeCodec.encode(recipe) == file)

        // Private fields are absent, and only recipes have a photo.
        let json = try #require(try ZipArchive.read(file)["recipe.json"])
        let object = try #require(try JSONSerialization.jsonObject(with: json) as? [String: Any])
        let foods = try #require(object["foods"] as? [[String: Any]])
        for food in foods {
            for key in ["notes", "isFavorite", "createdAt", "modifiedAt", "rating"] {
                #expect(food[key] == nil, "\(key) in \(food["id"] ?? "")")
            }
            #expect((food["thumbnail"] != nil) == (food["id"] as? String == "food-1"))
        }
    }

    @Test func otherFilesAreRefusedWithAReason() throws {
        #expect(throws: SharedRecipeError.notARecipe) { try SharedRecipeCodec.decode(Data("Lentil Soup".utf8)) }
        #expect(throws: SharedRecipeError.notARecipe) {
            try SharedRecipeCodec.decode(try ZipArchive.write([ZipArchive.Entry(name: "a.txt", data: Data([1]), compressed: false)], modified: nil))
        }
        #expect(throws: SharedRecipeError.notARecipe) {
            try SharedRecipeCodec.decode(try ZipArchive.write([ZipArchive.Entry(name: "recipe.json", data: Data(#"{"format": "x"}"#.utf8), compressed: true)], modified: nil))
        }
        #expect(throws: SharedRecipeError.isBackup) { try SharedRecipeCodec.decode(try HealthBackupCodec.encode(HealthBackup())) }
        #expect(throws: SharedRecipeError.tooLarge) { try SharedRecipeCodec.decode(Data(count: SharedRecipeCodec.maximumFileSize + 1)) }

        let file = try SharedRecipeCodec.encode(Self.lentilSoup)
        var flipped = file
        flipped[60] ^= 0xFF
        #expect(throws: SharedRecipeError.damaged) { try SharedRecipeCodec.decode(flipped) }

        func document(_ text: String) throws -> Data {
            try ZipArchive.write([ZipArchive.Entry(name: "Lentil Soup/recipe.json", data: Data(text.utf8), compressed: true)], modified: nil)
        }
        #expect(throws: SharedRecipeError.newerVersion(2)) {
            try SharedRecipeCodec.decode(document(#"{"format": "healthtracker-recipe", "formatVersion": 2, "foods": []}"#))
        }
        #expect(throws: SharedRecipeError.damaged) {
            try SharedRecipeCodec.decode(document(#"{"format": "healthtracker-recipe", "foods": []}"#))
        }
    }

    @Test func aFileIsToldApartByItsContentNotItsName() throws {
        #expect(SharedRecipeCodec.isRecipeFile(try SharedRecipeCodec.encode(Self.lentilSoup)))
        #expect(!SharedRecipeCodec.isRecipeFile(try HealthBackupCodec.encode(HealthBackup())))
        #expect(!SharedRecipeCodec.isRecipeFile(Data(#"{"format": "healthtracker-backup"}"#.utf8)))
        #expect(!SharedRecipeCodec.isRecipeFile(Data()))
        #expect(!SharedRecipeCodec.isRecipeFile(Data(count: SharedRecipeCodec.maximumFileSize + 1)))
        let wrapped = try ZipArchive.write([ZipArchive.Entry(name: "Soup/recipe.json", data: Data([1]), compressed: true)], modified: nil)
        #expect(SharedRecipeCodec.isRecipeFile(wrapped))
    }

    @Test func theBackupCodecNamesARecipeFile() throws {
        let file = try SharedRecipeCodec.encode(Self.lentilSoup)
        #expect(throws: HealthBackupError.isSharedRecipe) { try HealthBackupCodec.decode(file) }
    }

    @Test func aDamagedRecipeIsRefusedWhole() throws {
        var missingRoot = Self.lentilSoup
        missingRoot.recipeID = "food-42"
        try expectDamaged(missingRoot)
        var rootNotARecipe = Self.lentilSoup
        rootNotARecipe.recipeID = "food-3"
        try expectDamaged(rootNotARecipe)
        try expectDamaged(editing("food-2") { $0.recipeServings = 0 })
        try expectDamaged(editing("food-2") { $0.ingredients = [] })
        try expectDamaged(editing("food-4") { $0.name = "  " })
        try expectDamaged(editing("food-4") { $0.nutrients = nil })
        // A dangling food, a zero amount, and an amount the food can't convert.
        try expectDamaged(editing("food-2") { $0.ingredients?[0].foodID = "food-99" })
        try expectDamaged(editing("food-2") { $0.ingredients?[0].amount = .grams(0) })
        try expectDamaged(editing("food-1") { $0.ingredients?[2].amount = .milliliters(100) })
        // A deleted food's snapshot must convert too.
        try expectDamaged(editing("food-1") { $0.ingredients?[3].amount = .grams(15) })
        // Vegetable Stock containing Lentil Soup.
        try expectDamaged(editing("food-2") {
            $0.ingredients?.append(HealthBackup.RecipeIngredient(foodID: "food-1", amount: .servings(1, servingName: "serving")))
        })
        // Two foods in use with one id.
        var duplicate = Self.lentilSoup
        duplicate.foods.append(HealthBackup.Food(id: "food-3", name: "Parsnip", labelBasis: .per100Grams, nutrients: NutrientValues()))
        try expectDamaged(duplicate)
    }

    @Test func hostileValuesAreRefused() throws {
        // Negative or huge numbers would store negative or infinite nutrition.
        try expectDamaged(editing("food-4") { $0.nutrients = NutrientValues([.energy: -5]) })
        try expectDamaged(editing("food-4") { $0.nutrients = NutrientValues([.energy: 1e308]) })
        try expectDamaged(editing("food-2") { $0.ingredients?[0].amount = .grams(1e300) })
        try expectDamaged(editing("food-2") { $0.recipeServings = 1e300 })
        // A nested recipe is used by its calculated serving, which has no
        // weight without a cooked weight: grams of it can't be calculated,
        // whatever label the file stores for it.
        var gramsOfStock = editing("food-2") {
            $0.labelBasis = .per100Grams
            $0.recipeCookedWeightGrams = nil
        }
        let soupIndex = try #require(gramsOfStock.foods.firstIndex { $0.id == "food-1" })
        let stockIndex = try #require(gramsOfStock.foods[soupIndex].ingredients?.firstIndex { $0.foodID == "food-2" })
        gramsOfStock.foods[soupIndex].ingredients?[stockIndex].amount = .grams(250)
        try expectDamaged(gramsOfStock)
        // Too many foods for a recipe.
        var crowded = Self.lentilSoup
        crowded.foods += (0..<2001).map { HealthBackup.Food(id: "extra-\($0)", name: "Extra") }
        try expectDamaged(crowded)
    }

    @Test func aPhotoThatIsNotASmallJPEGIsDropped() throws {
        let notAPhoto = editing("food-1") { $0.thumbnail = Data("<html>".utf8) }
        let decoded = try SharedRecipeCodec.decode(try SharedRecipeCodec.encode(notAPhoto))
        #expect(decoded.root?.thumbnail == nil)
        #expect(decoded.root?.name == Self.lentilSoup.root?.name)
    }

    @Test func aLabelPhotoIsDropped() throws {
        let withPanel = editing("food-3") { $0.panelPhoto = Data([0xFF, 0xD8, 0xFF, 1]) }
        let decoded = try SharedRecipeCodec.decode(try SharedRecipeCodec.encode(withPanel))
        #expect(decoded.foods.allSatisfy { $0.panelPhoto == nil })
        #expect(decoded == Self.lentilSoup)
    }

    @Test func aPlainFoodsIngredientsAreNotFollowed() {
        // Only recipes have ingredients; a plain food listing some doesn't
        // pull more foods into the import.
        var recipe = Self.lentilSoup
        recipe.foods.append(HealthBackup.Food(id: "stray", name: "Stray", labelBasis: .per100Grams, nutrients: NutrientValues()))
        if let index = recipe.foods.firstIndex(where: { $0.id == "food-4" }) {
            recipe.foods[index].ingredients = [HealthBackup.RecipeIngredient(foodID: "stray", amount: .grams(1))]
        }
        #expect(!recipe.foodsInUse.contains { $0.id == "stray" })
    }

    @Test func foodsTheRecipeDoesNotUseAreIgnored() throws {
        var recipe = Self.lentilSoup
        // Unused foods aren't validated (no name; a recipe containing
        // itself) and are left out of the decoded recipe.
        recipe.foods.append(HealthBackup.Food(id: "food-9", name: nil))
        recipe.foods.insert(HealthBackup.Food(id: "food-10", recipeServings: 1, ingredients: [HealthBackup.RecipeIngredient(foodID: "food-10")]), at: 0)
        #expect(try SharedRecipeCodec.decode(try SharedRecipeCodec.encode(recipe)) == Self.lentilSoup)
    }

    @Test func recipesImportInnermostFirst() {
        let soup = Self.lentilSoup
        #expect(soup.importOrder == ["food-2", "food-1"])
        #expect(soup.foodsInUse.map(\.id) == ["food-1", "food-2", "food-3", "food-4", "food-5", "food-6"])
        #expect(soup.amounts(usingFood: "food-6") == [.servings(1, servingName: "1 can")])

        // Three levels: Stew contains Sauce and Base; Sauce contains Base.
        func recipe(_ id: String, _ ingredients: [String]) -> HealthBackup.Food {
            HealthBackup.Food(
                id: id, name: id, labelBasis: .serving(Self.serving), nutrients: NutrientValues(), recipeServings: 1,
                ingredients: ingredients.map { HealthBackup.RecipeIngredient(foodID: $0, amount: .servings(1, servingName: "serving")) }
            )
        }
        let nested = SharedRecipe(recipeID: "stew", foods: [
            recipe("stew", ["salt", "sauce", "base"]),
            recipe("base", ["salt"]),
            recipe("sauce", ["base"]),
            HealthBackup.Food(id: "salt", name: "Salt", labelBasis: .serving(Self.serving), nutrients: NutrientValues()),
            recipe("unused", ["stew"]),
        ])
        #expect(nested.importOrder == ["base", "sauce", "stew"])
        #expect(nested.foodsInUse.map(\.id) == ["stew", "salt", "sauce", "base"])
        #expect(nested.amounts(usingFood: "base").count == 2)
    }

    @Test func thePreviewUsesTheLabelsThatWillBeUsed() throws {
        let soup = Self.lentilSoup
        let preview = soup.preview(labels: [:])
        let root = try #require(preview["food-1"])
        #expect(root.isValid)
        #expect(abs((root.perServing[.energy] ?? 0) - 206.7) < 0.0001)
        #expect(root.basis == .serving(ServingSize(name: "serving", grams: 300, kind: .serving)))
        #expect(root.incomplete.contains(.protein))
        #expect(abs((preview["food-2"]?.perServing[.energy] ?? 0) - 35.5) < 0.0001)

        // The recipient's own carrot has twice the energy: 82 kcal more in
        // the stock, 41 in the two servings of it, 10.25 a serving of soup.
        let carrotFood = try #require(soup.food(id: "food-3"))
        var carrot = try #require(SharedRecipe.Label(carrotFood))
        carrot.nutrients = NutrientValues([.energy: 82, .protein: 0.93])
        let substituted = try #require(soup.preview(labels: ["food-3": carrot])["food-1"])
        #expect(abs((substituted.perServing[.energy] ?? 0) - 216.95) < 0.0001)
    }
}

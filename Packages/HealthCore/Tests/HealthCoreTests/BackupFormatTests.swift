import Foundation
import Testing
@testable import HealthCore

struct BackupFormatTests {
    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    private func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    private func json(_ text: String) -> Data { Data(text.utf8) }

    /// A document using every field.
    private var fullBackup: HealthBackup {
        let half = ServingSize(name: "1/2 cup", grams: 40)
        let label = NutrientValues([.energy: 150, .protein: 5, .sodium: 0])
        return HealthBackup(
            exportedAt: date("2026-12-03T18:30:00Z").addingTimeInterval(0.25),
            appVersion: "0.1.0",
            foods: [
                HealthBackup.Food(
                    id: "food-1", name: "Large Flake Oats", brand: "Quaker", notes: "Cook with water",
                    labelBasis: .serving(half), servingSizes: [ServingSize(name: "1 cup", grams: 80)], nutrients: label,
                    createdAt: date("2026-10-30T12:00:00Z"), modifiedAt: date("2026-10-31T12:00:00Z")
                ),
                HealthBackup.Food(
                    id: "food-2", name: "Milk, 2%", labelBasis: .per100Milliliters, nutrients: NutrientValues([.energy: 50]),
                    thumbnail: Data([0xFF, 0xD8, 0xFF, 0xD9]), isFavorite: true, referenceID: "cnf:61"
                ),
                HealthBackup.Food(
                    id: "food-3", name: "Porridge", labelBasis: .serving(ServingSize(name: "serving", grams: 300)),
                    nutrients: NutrientValues([.energy: 250]), recipeServings: 2, recipeCookedWeightGrams: 600,
                    incompleteNutrients: ["sodium"],
                    ingredients: [
                        HealthBackup.RecipeIngredient(
                            foodID: "food-1", amount: .servings(2, servingName: "1/2 cup"), name: "Large Flake Oats", brand: "Quaker",
                            labelBasis: .serving(half), servingSizes: [], nutrients: label, incompleteNutrients: [],
                            createdAt: date("2026-11-01T12:00:00Z")
                        ),
                        HealthBackup.RecipeIngredient(name: "Old honey", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 300])),
                    ],
                    rating: 4,
                    recipeMethod: "Simmer the oats.\n\nStir in the honey.", recipeSourceURL: "https://example.com/porridge"
                ),
            ],
            meals: [
                HealthBackup.Meal(
                    timestamp: date("2026-11-02T12:30:00Z"), timeZone: "America/Toronto", mealType: "breakfast", note: "Before the run",
                    entries: [
                        HealthBackup.FoodEntry(
                            syncID: UUID(), healthSyncVersion: 2, foodID: "food-1", name: "Large Flake Oats", brand: "Quaker",
                            amount: .servings(1.5, servingName: "1/2 cup"), labelBasis: .serving(half), servingSizes: [],
                            labelNutrients: label, createdAt: date("2026-11-02T12:31:00Z")
                        ),
                        HealthBackup.FoodEntry(foodID: "food-2", name: "Milk, 2%", amount: .milliliters(250), labelBasis: .per100Milliliters),
                        HealthBackup.FoodEntry(
                            foodID: "food-3", name: "Porridge", amount: .servings(1, servingName: "serving"),
                            labelBasis: .serving(ServingSize(name: "serving", grams: 300)), labelNutrients: NutrientValues([.energy: 250]),
                            incompleteNutrients: ["sodium"]
                        ),
                    ]
                ),
            ],
            weights: [
                HealthBackup.Weight(syncID: UUID(), healthSyncVersion: 3, timestamp: date("2026-11-02T11:45:00Z"), kilograms: 72.4, note: "Morning", origin: "app"),
                HealthBackup.Weight(syncID: UUID(), timestamp: date("2026-11-03T11:40:00Z"), kilograms: 72.1, origin: "health", healthSourceName: "Smart Scale", healthSampleUUID: UUID()),
            ],
            calorieGoals: [HealthBackup.CalorieGoal(effectiveFrom: date("2026-11-01T04:00:00Z"), timeZone: "America/Toronto", kilocalories: 2100, createdAt: date("2026-11-01T14:05:00Z"))],
            dailyActivity: [HealthBackup.DailyActivity(day: date("2026-11-02T05:00:00Z"), timeZone: "America/Toronto", activeKilocalories: 412.5, updatedAt: date("2026-11-03T02:00:00Z"))]
        )
    }

    @Test func aFullBackupRoundTripsAsReadableJSON() throws {
        let backup = fullBackup
        let data = try HealthBackupCodec.encode(backup)
        let decoded = try HealthBackupCodec.decode(data)
        #expect(decoded.backup == backup)
        #expect(decoded.formatVersion == 1)

        let text = try #require(String(data: data, encoding: .utf8))
        #expect(text.contains("\"format\" : \"healthtracker-backup\""))
        #expect(text.contains("\"exportedAt\" : \"2026-12-03T18:30:00.250Z\""))
        // Nutrients stay keyed by their raw value; keys are sorted.
        #expect(text.contains("\"energy\" : 150"))
        // A thumbnail is base64.
        #expect(text.contains("\"thumbnail\" : \"/9j/2Q==\""))
        #expect(text.range(of: "\"appVersion\"")!.lowerBound < text.range(of: "\"weights\"")!.lowerBound)
        #expect(backup.summary == HealthBackup.Summary(
            exportedAt: backup.exportedAt, appVersion: "0.1.0", foods: 3, meals: 1, foodEntries: 3, weights: 2, calorieGoals: 1, activityDays: 1,
            recipeIngredients: 2
        ))
        // A recipe's ingredients sit inside its food, in order.
        #expect(text.contains("\"recipeServings\" : 2"))
        #expect(decoded.backup.foods.last?.ingredients?.map(\.name) == ["Large Flake Oats", "Old honey"])
        // A reference food's copy keeps the reference's ID.
        #expect(text.contains("\"referenceID\" : \"cnf:61\""))
        #expect(decoded.backup.foods.map(\.referenceID) == [nil, "cnf:61", nil])
        // A recipe's rating; unrated foods leave it out.
        #expect(text.contains("\"rating\" : 4"))
        #expect(decoded.backup.foods.map(\.rating) == [nil, nil, 4])
        // A recipe keeps its method and source link.
        #expect(text.contains("\"recipeSourceURL\" : \"https://example.com/porridge\""))
        #expect(decoded.backup.foods.map(\.recipeMethod) == [nil, nil, "Simmer the oats.\n\nStir in the honey."])
    }

    @Test func theCommittedVersion1FixtureStillDecodes() throws {
        let decoded = try HealthBackupCodec.decode(try fixture("backup-v1"))
        let backup = decoded.backup
        #expect(decoded.formatVersion == 1)
        #expect(backup.exportedAt == date("2026-12-03T18:30:00Z").addingTimeInterval(0.25))
        #expect(backup.foods.first?.labelBasis == .serving(ServingSize(name: "1/2 cup", grams: 40)))
        #expect(backup.foods.first?.nutrients?[.energy] == 150)
        let entry = try #require(backup.meals.first?.entries?.first)
        #expect(entry.foodID == "food-1")
        #expect(entry.syncID == UUID(uuidString: "7C1F0E5A-2B7D-4E58-9A51-3C1D6F0B8A11"))
        #expect(entry.amount == .servings(1.5, servingName: "1/2 cup"))
        #expect(entry.nutrientsEaten?[.energy] == 225)
        #expect(backup.weights.map(\.origin) == ["app", "health"])
        #expect(backup.weights.last?.healthSourceName == "Smart Scale")
        #expect(backup.calorieGoals.first?.kilocalories == 2100)
        #expect(backup.dailyActivity.first?.activeKilocalories == 412.5)
        #expect(backup.summary.foodEntries == 1)
        // Written before label scanning and favourites.
        #expect(backup.foods.allSatisfy { $0.thumbnail == nil && $0.isFavorite == nil })
        // And before recipes: no food is a recipe and nothing is incomplete.
        #expect(backup.foods.allSatisfy { $0.recipeServings == nil && $0.recipeCookedWeightGrams == nil && $0.incompleteNutrients == nil && $0.ingredients == nil })
        #expect(entry.incompleteNutrients == nil)
        #expect(backup.summary.recipeIngredients == 0)
        // And before reference foods: no food is a reference copy.
        #expect(backup.foods.allSatisfy { $0.referenceID == nil })
        // And before ratings: every recipe restores unrated.
        #expect(backup.foods.allSatisfy { $0.rating == nil })
        // And before recipe methods and source links.
        #expect(backup.foods.allSatisfy { $0.recipeMethod == nil && $0.recipeSourceURL == nil })
    }

    @Test func missingAndUnreadableFieldsFallBackWithoutFailingTheFile() throws {
        let decoded = try HealthBackupCodec.decode(json("""
        {"format": "healthtracker-backup", "formatVersion": 1,
         "foods": [{"name": "Apple", "labelBasis": {"perServingOfSomethingNew": {}}, "createdAt": "yesterday"}],
         "meals": [{"timestamp": "2026-11-02T12:30:00Z", "entries": [{"name": "Apple", "amount": 3}]}],
         "weights": [{"kilograms": "heavy"}], "calorieGoals": [], "dailyActivity": []}
        """))
        let food = try #require(decoded.backup.foods.first)
        #expect(food.name == "Apple")
        #expect(food.labelBasis == nil)
        #expect(food.createdAt == nil)
        #expect(food.id == nil)
        // Whole seconds are accepted, as a person might type them.
        #expect(decoded.backup.meals.first?.timestamp == date("2026-11-02T12:30:00Z"))
        #expect(decoded.backup.meals.first?.entries?.first?.amount == nil)
        #expect(decoded.backup.weights.first?.kilograms == nil)
        #expect(decoded.backup.exportedAt == nil)
    }

    @Test func unknownFieldsAreIgnored() throws {
        let decoded = try HealthBackupCodec.decode(json("""
        {"format": "healthtracker-backup", "formatVersion": 1, "newTopLevel": {"a": 1},
         "foods": [{"id": "f", "name": "Pear", "aisle": "Produce", "glycemicIndex": 55}],
         "meals": [], "weights": [{"kilograms": 70, "bodyFat": 0.2}], "calorieGoals": [], "dailyActivity": [], "recipes": []}
        """))
        #expect(decoded.formatVersion == 1)
        #expect(decoded.backup.foods == [HealthBackup.Food(id: "f", name: "Pear")])
        #expect(decoded.backup.weights.first?.kilograms == 70)
    }

    @Test func datesSurviveRepeatedRoundTripsUnchanged() throws {
        // A restored backup exported again must hold the same dates.
        for step in 0..<2_000 {
            let date = Date(timeIntervalSince1970: 1_796_000_000 + Double(step) * 0.0137 + 0.00031)
            let once = try HealthBackupCodec.decode(HealthBackupCodec.encode(HealthBackup(exportedAt: date))).backup
            let twice = try HealthBackupCodec.decode(HealthBackupCodec.encode(once)).backup
            #expect(twice.exportedAt == once.exportedAt)
            #expect(abs(try #require(once.exportedAt).timeIntervalSince(date)) <= 0.0005)
            // The sort key the exporter uses survives the trip too.
            #expect(HealthBackupCodec.milliseconds(try #require(once.exportedAt)) == HealthBackupCodec.milliseconds(date))
        }
        #expect(HealthBackupCodec.millisecondString(Date(timeIntervalSince1970: 1_796_000_000.9996)) == "2026-11-30T00:53:21.000Z")
        #expect(HealthBackupCodec.millisecondString(Date(timeIntervalSince1970: -0.25)) == "1969-12-31T23:59:59.750Z")
    }

    @Test func newerFormatVersionsAreRefused() {
        // A later version means existing fields are read differently, so
        // reading the file as version 1 could restore wrong values.
        let newer = HealthBackup.currentFormatVersion + 1
        #expect(throws: HealthBackupError.newerVersion(newer)) {
            try HealthBackupCodec.decode(json(#"{"format": "healthtracker-backup", "formatVersion": \#(newer), "foods": [], "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": []}"#))
        }
        #expect(throws: HealthBackupError.damaged) {
            try HealthBackupCodec.decode(json(#"{"format": "healthtracker-backup", "formatVersion": 0, "foods": [], "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": []}"#))
        }
    }

    @Test func otherFilesAreRejectedWithAReason() {
        #expect(throws: HealthBackupError.notJSON) { try HealthBackupCodec.decode(json("Date,Weight\n2026-11-02,72.4")) }
        #expect(throws: HealthBackupError.notABackup) { try HealthBackupCodec.decode(json(#"{"foods": []}"#)) }
        #expect(throws: HealthBackupError.notABackup) { try HealthBackupCodec.decode(json(#"[1, 2]"#)) }
        #expect(throws: HealthBackupError.notABackup) { try HealthBackupCodec.decode(json(#"{"format": "another-app"}"#)) }
        #expect(throws: HealthBackupError.damaged) { try HealthBackupCodec.decode(json(#"{"format": "healthtracker-backup", "formatVersion": 1}"#)) }
        #expect(throws: HealthBackupError.damaged) { try HealthBackupCodec.decode(json(#"{"format": "healthtracker-backup", "foods": []}"#)) }
    }
}

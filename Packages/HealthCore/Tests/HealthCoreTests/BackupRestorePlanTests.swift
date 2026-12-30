import Foundation
import Testing
@testable import HealthCore

struct BackupRestorePlanTests {
    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func decode(_ text: String) throws -> HealthBackup {
        try HealthBackupCodec.decode(Data(text.utf8)).backup
    }

    @Test func pendingScansNeedPhotosOrAResultAndCorrectionsTheirFood() throws {
        let backup = try decode("""
        {"format": "healthtracker-backup", "formatVersion": 1,
         "foods": [
           {"id": "food-1", "name": "Oats", "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 380}, "barcode": "00055577102145"},
           {"id": "food-2", "name": "Mystery", "labelBasis": {"perServingOfSomethingNew": {}}, "nutrients": {"energy": 1}}
         ],
         "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": [],
         "pendingScans": [
           {"isCorrection": true, "foodID": "food-1", "panelPhoto": "AQID", "state": "waiting"},
           {"isCorrection": true, "foodID": "food-2", "panelPhoto": "AQID"},
           {"isCorrection": true, "panelPhoto": "AQID"},
           {"barcode": "00055577102145", "result": {"failed": {"message": "No model"}}, "state": "failed"},
           {"barcode": "00055577102145", "state": "waiting"}
         ]}
        """)
        #expect(backup.foods.first?.barcode == "00055577102145")
        #expect(backup.pendingScans?.first?.panelPhoto == Data([1, 2, 3]))
        #expect(backup.pendingScans?[3].result == .failed(message: "No model"))
        let plan = backup.restorePlan
        #expect(plan.records.pendingScans?.map(\.foodID) == ["food-1", nil])
        #expect(plan.records.summary.pendingScans == 2)
        // The skipped food, two orphaned corrections and the empty scan.
        #expect(plan.unreadable == 4)
    }

    @Test func aBackupWithoutPendingScansHasNone() throws {
        let backup = try decode("""
        {"format": "healthtracker-backup", "formatVersion": 1, "foods": [], "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": []}
        """)
        #expect(backup.pendingScans == nil)
        #expect(backup.restorePlan.records.pendingScans == nil)
    }

    @Test func aWeightGoalNeedsItsGoalWeightAndAProfileIsKeptAsItIs() throws {
        let missing = try decode("""
        {"format": "healthtracker-backup", "formatVersion": 2, "foods": [], "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": [],
         "weightGoal": {"startKilograms": 82, "targetDay": "2027-06-01T04:00:00Z"},
         "userProfile": {"sex": "male"}}
        """)
        #expect(missing.restorePlan.records.weightGoal == nil)
        #expect(missing.restorePlan.records.userProfile == HealthBackup.UserProfile(sex: "male"))
        #expect(missing.restorePlan.unreadable == 1)

        let zero = HealthBackup(weightGoal: HealthBackup.WeightGoal(goalKilograms: 0))
        #expect(zero.restorePlan.records.weightGoal == nil)
        #expect(zero.restorePlan.unreadable == 1)

        // Only the goal weight is required.
        let bare = HealthBackup(weightGoal: HealthBackup.WeightGoal(goalKilograms: 75))
        #expect(bare.restorePlan.records == bare)
        #expect(bare.restorePlan.unreadable == 0)
    }

    @Test func aBackupFromBeforeWeightGoalsHasNoGoalOrProfile() throws {
        let backup = try decode("""
        {"format": "healthtracker-backup", "formatVersion": 2, "foods": [], "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": []}
        """)
        #expect(backup.restorePlan.records.weightGoal == nil)
        #expect(backup.restorePlan.records.userProfile == nil)
        #expect(backup.summary.isEmpty)
    }

    @Test func aRestaurantMenuNeedsItsIdentifierAndAName() {
        func menu(_ identifier: UUID?, _ name: String?) -> HealthBackup.RestaurantMenu {
            HealthBackup.RestaurantMenu(identifier: identifier, name: name, items: [RestaurantMenuItem(name: "Fries", nutrients: [.energy: 450])])
        }
        // Only the identifier and name are required.
        let bare = HealthBackup.RestaurantMenu(identifier: UUID(), name: "Bare")
        let kept = menu(UUID(), "Prairie Grill")
        let plan = HealthBackup(restaurantMenus: [kept, menu(nil, "No identifier"), menu(UUID(), nil), menu(UUID(), " \n"), bare]).restorePlan
        #expect(plan.records.restaurantMenus == [kept, bare])
        #expect(plan.unreadable == 3)
    }

    @Test func aNutrientGoalWithADamagedAmountIsSkippedNotReadAsCleared() throws {
        let backup = try decode("""
        {"format": "healthtracker-backup", "formatVersion": 4, "foods": [], "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": [],
         "nutrientGoals": [
           {"nutrient": "protein", "effectiveFrom": "2026-12-01T05:00:00Z", "amount": 120},
           {"nutrient": "sodium", "effectiveFrom": "2026-12-01T05:00:00Z", "amount": 0},
           {"nutrient": "protein", "effectiveFrom": "2026-12-05T05:00:00Z", "cleared": true},
           {"nutrient": "sodium", "effectiveFrom": "2026-12-05T05:00:00Z", "cleared": true, "amount": 1500},
           {"nutrient": "protein", "effectiveFrom": "2026-12-06T05:00:00Z", "amount": "lots"},
           {"nutrient": "protein", "effectiveFrom": "2026-12-06T05:00:00Z", "amount": "lots", "cleared": false},
           {"nutrient": "protein", "effectiveFrom": "2026-12-06T05:00:00Z", "cleared": "yes"},
           {"nutrient": "protein", "effectiveFrom": "2026-12-06T05:00:00Z", "amount": -1},
           {"nutrient": "protein", "effectiveFrom": "someday", "amount": 120},
           {"nutrient": "", "effectiveFrom": "2026-12-06T05:00:00Z", "amount": 120},
           {"effectiveFrom": "2026-12-06T05:00:00Z", "cleared": true}
         ]}
        """)
        let plan = backup.restorePlan
        #expect(plan.records.nutrientGoals?.map(\.nutrient) == ["protein", "sodium", "protein", "sodium"])
        // A limit of zero is a goal, and a cleared record has no amount.
        #expect(plan.records.nutrientGoals?.map(\.amount) == [120, 0, nil, nil])
        #expect(plan.unreadable == 7)
    }

    @Test func recordsWithUnreadableRequiredFieldsAreSkippedNotDefaulted() throws {
        // Each kind has one good record and bad ones: a string weight, a
        // missing date, an entry with no amount, an unknown label basis.
        let backup = try decode("""
        {"format": "healthtracker-backup", "formatVersion": 1,
         "foods": [
           {"name": "Oats", "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 380}},
           {"name": "Mystery", "labelBasis": {"perServingOfSomethingNew": {}}, "nutrients": {"energy": 1}}
         ],
         "meals": [
           {"timestamp": "2026-11-02T12:30:00Z", "entries": [
             {"name": "Oats", "amount": {"grams": {"_0": 40}}, "labelBasis": {"per100Grams": {}}, "labelNutrients": {"energy": 380}},
             {"name": "Oats", "amount": 3, "labelBasis": {"per100Grams": {}}, "labelNutrients": {"energy": 380}},
             {"name": "Oats", "amount": {"grams": {"_0": 40}}, "labelBasis": {"per100Grams": {}}}
           ]},
           {"timestamp": "lunchtime", "entries": [
             {"name": "Oats", "amount": {"grams": {"_0": 40}}, "labelBasis": {"per100Grams": {}}, "labelNutrients": {"energy": 380}}
           ]}
         ],
         "weights": [
           {"timestamp": "2026-11-02T11:45:00Z", "kilograms": 72.4, "origin": "app"},
           {"timestamp": "2026-11-02T11:45:00Z", "kilograms": "heavy", "origin": "app"},
           {"kilograms": 72.4, "origin": "app"},
           {"timestamp": "2026-11-02T11:45:00Z", "kilograms": 0, "origin": "app"}
         ],
         "calorieGoals": [
           {"effectiveFrom": "2026-11-01T04:00:00Z", "kilocalories": 2100},
           {"effectiveFrom": "someday", "kilocalories": 1800},
           {"effectiveFrom": "2026-11-05T04:00:00Z", "kilocalories": "lots"}
         ],
         "dailyActivity": [
           {"day": "2026-11-02T05:00:00Z", "activeKilocalories": 412.5},
           {"activeKilocalories": 100}
         ]}
        """)
        let plan = backup.restorePlan
        #expect(plan.records.foods.map(\.name) == ["Oats"])
        #expect(plan.records.meals.count == 1)
        #expect(plan.records.meals.first?.entries?.count == 1)
        #expect(plan.records.weights.map(\.kilograms) == [72.4])
        #expect(plan.records.calorieGoals.map(\.kilocalories) == [2100])
        #expect(plan.records.dailyActivity.map(\.activeKilocalories) == [412.5])
        // 1 food, 1 meal with its entry, 2 entries, 3 weights, 2 goals, 1 day.
        #expect(plan.unreadable == 11)
        #expect(plan.healthWeights == 0)
        #expect(plan.records.summary == HealthBackup.Summary(
            exportedAt: nil, appVersion: nil, foods: 1, meals: 1, foodEntries: 1, weights: 1, calorieGoals: 1, activityDays: 1
        ))
    }

    @Test func aRecipeKeepsItsReadableIngredientsAndSkipsTheRest() throws {
        let backup = try decode("""
        {"format": "healthtracker-backup", "formatVersion": 1,
         "foods": [
           {"id": "food-1", "name": "Oats", "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 380}},
           {"id": "food-2", "name": "Porridge", "labelBasis": {"serving": {"_0": {"name": "serving", "grams": 300}}},
            "nutrients": {"energy": 250}, "recipeServings": 2, "incompleteNutrients": ["sodium", "somethingNew"],
            "ingredients": [
              {"foodID": "food-1", "amount": {"grams": {"_0": 80}}, "name": "Oats", "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 380}},
              {"foodID": "food-1", "amount": {"grams": {"_0": 0}}, "name": "Oats", "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 380}},
              {"name": "Honey", "amount": {"grams": {"_0": 20}}, "labelBasis": {"per100Grams": {}}}
            ]},
           {"name": "Broken recipe", "recipeServings": 1, "nutrients": {"energy": 1},
            "ingredients": [{"amount": {"grams": {"_0": 20}}, "labelBasis": {"per100Grams": {}}, "nutrients": {"energy": 1}}]}
         ],
         "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": []}
        """)
        let plan = backup.restorePlan
        #expect(plan.records.foods.map(\.name) == ["Oats", "Porridge"])
        let porridge = try #require(plan.records.foods.last)
        #expect(porridge.recipeServings == 2)
        // Unknown nutrient names are kept in the file's values; the store
        // drops the ones it doesn't know.
        #expect(porridge.incompleteNutrients == ["sodium", "somethingNew"])
        #expect(porridge.ingredients?.map(\.amount) == [.grams(80)])
        // A zero amount and a missing label, then the broken recipe and its
        // one ingredient.
        #expect(plan.unreadable == 4)
    }

    @Test func onlyAppWeightsAreRestored() {
        // Health's own weights are left to Health sync, and a weight whose
        // origin can't be read mustn't be written to Health as the app's.
        let backup = HealthBackup(weights: [
            HealthBackup.Weight(syncID: UUID(), timestamp: now, kilograms: 72, origin: "app"),
            HealthBackup.Weight(syncID: UUID(), timestamp: now, kilograms: 71, origin: "health", healthSampleUUID: UUID()),
            HealthBackup.Weight(syncID: UUID(), timestamp: now, kilograms: 70, origin: "watch"),
            HealthBackup.Weight(syncID: UUID(), timestamp: now, kilograms: 69),
        ])
        let plan = backup.restorePlan
        #expect(plan.records.weights.map(\.kilograms) == [72])
        #expect(plan.healthWeights == 3)
        #expect(plan.unreadable == 0)
    }

    @Test func aCompleteBackupIsRestoredWhole() {
        let entry = HealthBackup.FoodEntry(
            syncID: UUID(), amount: .servings(1.5, servingName: "1/2 cup"), labelBasis: .per100Grams, labelNutrients: NutrientValues([.energy: 150])
        )
        let backup = HealthBackup(
            exportedAt: now,
            foods: [HealthBackup.Food(name: "Oats", labelBasis: .per100Grams, nutrients: NutrientValues())],
            meals: [HealthBackup.Meal(timestamp: now, entries: [entry]), HealthBackup.Meal(timestamp: now)],
            weights: [HealthBackup.Weight(timestamp: now, kilograms: 72, origin: "app")],
            calorieGoals: [HealthBackup.CalorieGoal(effectiveFrom: now, kilocalories: 0)],
            dailyActivity: [HealthBackup.DailyActivity(day: now, activeKilocalories: 0)]
        )
        let plan = backup.restorePlan
        #expect(plan.records == backup)
        #expect(plan.unreadable == 0)
    }
}

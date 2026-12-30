import Foundation
import Testing
@testable import HealthCore

struct BackupFormatTests {
    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    private func fixture(_ name: String, extension ext: String = "json") throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    private func json(_ text: String) -> Data { Data(text.utf8) }

    /// `backup.json` from an encoded archive.
    private func document(_ archive: Data) throws -> Data {
        try #require(try ZipArchive.read(archive)["backup.json"])
    }

    /// 8×8 baseline JPEGs (red, green, blue), so tools can open the photos.
    private static let red = Data(base64Encoded: "/9j/4AAQSkZJRgABAgAAAQABAAD//gAQTGF2YzYxLjE5LjEwMQD/2wBDAAg+Pkk+SVVVVVVVVWRdZGhoaGRkZGRoaGhwcHCDg4NwcHBoaHBwfHyDg4+Tj4eHg4eTk5ubm7q6srLZ2eD/////xABMAAEBAAAAAAAAAAAAAAAAAAAABgEBAQAAAAAAAAAAAAAAAAAABgcQAQAAAAAAAAAAAAAAAAAAAAARAQAAAAAAAAAAAAAAAAAAAAD/wAARCAAIAAgDASIAAhEAAxEA/9oADAMBAAIRAxEAPwCLAFF/f//Z")!
    private static let green = Data(base64Encoded: "/9j/4AAQSkZJRgABAgAAAQABAAD//gAQTGF2YzYxLjE5LjEwMQD/2wBDAAg+Pkk+SVVVVVVVVWRdZGhoaGRkZGRoaGhwcHCDg4NwcHBoaHBwfHyDg4+Tj4eHg4eTk5ubm7q6srLZ2eD/////xABLAAEBAAAAAAAAAAAAAAAAAAAABgEBAAAAAAAAAAAAAAAAAAAABhABAAAAAAAAAAAAAAAAAAAAABEBAAAAAAAAAAAAAAAAAAAAAP/AABEIAAgACAMBIgACEQADEQD/2gAMAwEAAhEDEQA/AIsAVCX/2Q==")!
    private static let blue = Data(base64Encoded: "/9j/4AAQSkZJRgABAgAAAQABAAD//gAQTGF2YzYxLjE5LjEwMQD/2wBDAAg+Pkk+SVVVVVVVVWRdZGhoaGRkZGRoaGhwcHCDg4NwcHBoaHBwfHyDg4+Tj4eHg4eTk5ubm7q6srLZ2eD/////xABMAAEBAAAAAAAAAAAAAAAAAAAABwEBAQAAAAAAAAAAAAAAAAAABQcQAQAAAAAAAAAAAAAAAAAAAAARAQAAAAAAAAAAAAAAAAAAAAD/wAARCAAIAAgDASIAAhEAAxEA/9oADAMBAAIRAxEAPwCOAL+Lf//Z")!

    /// The backup in `Fixtures/backup-v2.htbackup`: two foods (one with a
    /// thumbnail), a meal with an entry, a weight and a pending scan with
    /// both photos.
    private var version2Backup: HealthBackup {
        HealthBackup(
            exportedAt: date("2026-12-05T15:00:00Z").addingTimeInterval(0.5),
            appVersion: "0.9.0",
            foods: [
                HealthBackup.Food(
                    id: "food-1", name: "Large Flake Oats", brand: "Quaker", labelBasis: .per100Grams,
                    nutrients: NutrientValues([.energy: 380, .protein: 13]), createdAt: date("2026-10-30T12:00:00Z"),
                    thumbnail: Self.red, barcode: "00055577102145"
                ),
                HealthBackup.Food(id: "food-2", name: "Milk, 2%", labelBasis: .per100Milliliters, nutrients: NutrientValues([.energy: 50])),
            ],
            meals: [
                HealthBackup.Meal(
                    timestamp: date("2026-11-02T12:30:00Z"), timeZone: "America/Toronto", mealType: "breakfast",
                    entries: [HealthBackup.FoodEntry(
                        syncID: UUID(uuidString: "7C1F0E5A-2B7D-4E58-9A51-3C1D6F0B8A11"), healthSyncVersion: 1, foodID: "food-1",
                        name: "Large Flake Oats", brand: "Quaker", amount: .grams(40), labelBasis: .per100Grams,
                        labelNutrients: NutrientValues([.energy: 380, .protein: 13]), createdAt: date("2026-11-02T12:31:00Z")
                    )]
                ),
            ],
            weights: [HealthBackup.Weight(
                syncID: UUID(uuidString: "0B5D3A2C-6E1F-4A7B-8C9D-1E2F3A4B5C6D"), healthSyncVersion: 1,
                timestamp: date("2026-11-02T11:45:00Z"), kilograms: 72.4, origin: "app"
            )],
            pendingScans: [HealthBackup.PendingScan(
                createdAt: date("2026-12-04T18:00:00Z"), deviceID: "device-1", barcode: "00068700100017",
                isCorrection: false, frontPhoto: Self.green, panelPhoto: Self.blue, state: "waiting"
            )]
        )
    }

    /// The backup in `Fixtures/backup-v3.htbackup`: a menu with three items
    /// from a link, a food copied from one of them (with a thumbnail), a
    /// plain food, and a meal with an entry of the copy.
    private var version3Backup: HealthBackup {
        let menuID = UUID(uuidString: "4F2E9C1B-7A35-4D0E-B6C8-92D1E5A7F304")!
        let sirloin = RestaurantMenuItem(
            name: "Sirloin", section: "Steaks", servingText: "219 g", servingGrams: 219,
            nutrients: [.energy: 390, .protein: 45, .sodium: 620]
        )
        let label = NutrientValues([.energy: 390, .protein: 45, .sodium: 620])
        let basis = LabelBasis.serving(ServingSize(name: "219 g", grams: 219))
        return HealthBackup(
            exportedAt: date("2026-12-24T15:00:00Z").addingTimeInterval(0.5),
            appVersion: "0.40.0",
            foods: [
                HealthBackup.Food(
                    id: "food-1", name: "Sirloin", brand: "Prairie Grill", labelBasis: basis, nutrients: label,
                    createdAt: date("2026-12-23T18:00:00Z"), thumbnail: Self.red, menuItemID: sirloin.itemID(menuIdentifier: menuID.uuidString)
                ),
                HealthBackup.Food(id: "food-2", name: "Milk, 2%", labelBasis: .per100Milliliters, nutrients: NutrientValues([.energy: 50])),
            ],
            meals: [HealthBackup.Meal(
                timestamp: date("2026-12-23T18:00:00Z"), timeZone: "America/Toronto", mealType: "dinner",
                entries: [HealthBackup.FoodEntry(
                    syncID: UUID(uuidString: "7C1F0E5A-2B7D-4E58-9A51-3C1D6F0B8A12"), healthSyncVersion: 1, foodID: "food-1",
                    name: "Sirloin", brand: "Prairie Grill", amount: .servings(1, servingName: "219 g"), labelBasis: basis,
                    labelNutrients: label, createdAt: date("2026-12-23T18:01:00Z")
                )]
            )],
            restaurantMenus: [HealthBackup.RestaurantMenu(
                identifier: menuID, name: "Prairie Grill", createdAt: date("2026-12-20T12:00:00Z"),
                modifiedAt: date("2026-12-21T12:00:00Z"), importedAt: date("2026-12-21T12:00:00Z"),
                sourceURL: "https://example.com/nutrition.pdf",
                items: [
                    sirloin,
                    RestaurantMenuItem(name: "Crème brûlée", nutrients: [.energy: 510]),
                    RestaurantMenuItem(name: "Iced Tea", section: "Drinks", servingText: "355 ml", servingMilliliters: 355, nutrients: [.energy: 0]),
                ]
            )]
        )
    }

    /// The backup in `Fixtures/backup-v4.htbackup`: a protein goal, a sodium
    /// limit later cleared, and a goal for a nutrient this version doesn't
    /// know, beside a calorie goal.
    private var version4Backup: HealthBackup {
        func goal(_ nutrient: String, _ amount: Double?, from day: String, written: String) -> HealthBackup.NutrientGoal {
            HealthBackup.NutrientGoal(
                nutrient: nutrient, amount: amount, cleared: amount == nil ? true : nil, effectiveFrom: date(day),
                timeZone: "America/Toronto", createdAt: date(written), updatedAt: date(written).addingTimeInterval(60)
            )
        }
        return HealthBackup(
            exportedAt: date("2026-12-29T15:00:00Z").addingTimeInterval(0.5),
            appVersion: "0.50.0",
            calorieGoals: [HealthBackup.CalorieGoal(
                effectiveFrom: date("2026-12-01T05:00:00Z"), timeZone: "America/Toronto", kilocalories: 2100, createdAt: date("2026-12-01T14:00:00Z")
            )],
            nutrientGoals: [
                goal("protein", 120, from: "2026-12-01T05:00:00Z", written: "2026-12-01T14:05:00Z"),
                goal("sodium", 2300, from: "2026-12-01T05:00:00Z", written: "2026-12-01T14:06:00Z"),
                goal("somethingNewer", 1.5, from: "2026-12-10T05:00:00Z", written: "2026-12-10T14:00:00Z"),
                goal("sodium", nil, from: "2026-12-20T05:00:00Z", written: "2026-12-20T14:00:00Z"),
            ]
        )
    }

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
                    thumbnail: Data([0xFF, 0xD8, 0xFF, 0xD9]), isFavorite: true, referenceID: "cnf:61",
                    panelPhoto: Data([0xFF, 0xD8, 0x01, 0xFF, 0xD9])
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

    @Test func aFullBackupRoundTripsAsAnArchiveOfReadableJSON() throws {
        var backup = fullBackup
        backup.pendingScans = [HealthBackup.PendingScan(frontPhoto: Self.green, panelPhoto: Self.blue, state: "ready")]
        let data = try HealthBackupCodec.encode(backup)
        let decoded = try HealthBackupCodec.decode(data)
        #expect(decoded.backup == backup)
        #expect(decoded.formatVersion == 4)

        // backup.json first, then the photos in record order.
        let entries = try ZipArchive.read(data)
        #expect(entries.keys.sorted() == [
            "backup.json", "photos/food-2-panel.jpg", "photos/food-2.jpg", "photos/scan-1-front.jpg", "photos/scan-1-panel.jpg",
        ])
        #expect(data[30..<41].elementsEqual(Data("backup.json".utf8)))
        #expect(entries["photos/food-2.jpg"] == Data([0xFF, 0xD8, 0xFF, 0xD9]))
        #expect(entries["photos/food-2-panel.jpg"] == Data([0xFF, 0xD8, 0x01, 0xFF, 0xD9]))
        #expect(entries["photos/scan-1-panel.jpg"] == Self.blue)

        let text = try #require(String(data: try document(data), encoding: .utf8))
        #expect(text.contains("\"formatVersion\" : 4"))
        // A photo is its path in the archive.
        #expect(text.contains("\"thumbnail\" : \"photos/food-2.jpg\""))
        #expect(text.contains("\"panelPhoto\" : \"photos/food-2-panel.jpg\""))
        #expect(decoded.backup.foods.map(\.panelPhoto) == [nil, Data([0xFF, 0xD8, 0x01, 0xFF, 0xD9]), nil])
        #expect(text.contains("\"frontPhoto\" : \"photos/scan-1-front.jpg\""))
        #expect(backup.summary.pendingScans == 1)
        backup.pendingScans = nil
        #expect(text.contains("\"format\" : \"healthtracker-backup\""))
        #expect(text.contains("\"exportedAt\" : \"2026-12-03T18:30:00.250Z\""))
        // Nutrients stay keyed by their raw value; keys are sorted.
        #expect(text.contains("\"energy\" : 150"))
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
        #expect(backup.foods.allSatisfy { $0.thumbnail == nil && $0.isFavorite == nil && $0.panelPhoto == nil })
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
        // And before weight goals: no goal and no profile.
        #expect(backup.weightGoal == nil)
        #expect(backup.userProfile == nil)
        // And before restaurant menus.
        #expect(backup.restaurantMenus == nil)
        #expect(backup.foods.allSatisfy { $0.menuItemID == nil })
        // And before nutrient goals.
        #expect(backup.nutrientGoals == nil)
    }

    /// Rewrites the committed version-2 fixtures from `version2Backup`. Run
    /// with `WRITE_BACKUP_FIXTURES=<Fixtures folder>`, then re-zip the
    /// archive with Info-ZIP inside a folder to make
    /// `backup-v2-infozip.zip`:
    /// `unzip -d "x/HealthTracker Backup" backup-v2.htbackup && (cd x && zip -r -X ../backup-v2-infozip.zip "HealthTracker Backup")`.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["WRITE_BACKUP_FIXTURES"] != nil))
    func writeVersion2Fixture() throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["WRITE_BACKUP_FIXTURES"]))
        var backup = version2Backup
        backup.formatVersion = 2
        try HealthBackupCodec.encode(backup).write(to: folder.appendingPathComponent("backup-v2.htbackup"))
    }

    /// Rewrites the committed version-3 fixture from `version3Backup`, as
    /// `writeVersion2Fixture` does.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["WRITE_BACKUP_FIXTURES"] != nil))
    func writeVersion3Fixture() throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["WRITE_BACKUP_FIXTURES"]))
        var backup = version3Backup
        backup.formatVersion = 3
        try HealthBackupCodec.encode(backup).write(to: folder.appendingPathComponent("backup-v3.htbackup"))
    }

    /// Rewrites the committed version-4 fixture from `version4Backup`, as
    /// `writeVersion2Fixture` does.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["WRITE_BACKUP_FIXTURES"] != nil))
    func writeVersion4Fixture() throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["WRITE_BACKUP_FIXTURES"]))
        try HealthBackupCodec.encode(version4Backup).write(to: folder.appendingPathComponent("backup-v4.htbackup"))
    }

    @Test func theCommittedVersion2FixtureDecodesAndReencodesToTheSameBytes() throws {
        let file = try fixture("backup-v2", extension: "htbackup")
        let decoded = try HealthBackupCodec.decode(file)
        #expect(decoded.formatVersion == 2)
        #expect(decoded.backup == version2Backup)
        let backup = decoded.backup
        #expect(backup.exportedAt == date("2026-12-05T15:00:00Z").addingTimeInterval(0.5))
        #expect(backup.foods.map(\.thumbnail) == [Self.red, nil])
        // Written before foods kept their panel photo.
        #expect(backup.foods.allSatisfy { $0.panelPhoto == nil })
        #expect(backup.meals.first?.entries?.first?.nutrientsEaten?[.energy] == 152)
        #expect(backup.weights.first?.kilograms == 72.4)
        #expect(backup.pendingScans?.first?.frontPhoto == Self.green)
        #expect(backup.pendingScans?.first?.panelPhoto == Self.blue)
        // Written before weight goals.
        #expect(backup.weightGoal == nil)
        #expect(backup.userProfile == nil)
        // Written before restaurant menus.
        #expect(backup.restaurantMenus == nil)
        #expect(backup.foods.allSatisfy { $0.menuItemID == nil })
        // Encoding is deterministic, so the fixture also checks the writer.
        // Decoding raises the version to this app's; put back the file's,
        // which is all that later versions write differently here.
        var asWritten = backup
        asWritten.formatVersion = 2
        #expect(try HealthBackupCodec.encode(asWritten) == file)

        // The same archive re-zipped by Info-ZIP, inside a folder.
        let rezipped = try HealthBackupCodec.decode(try fixture("backup-v2-infozip", extension: "zip"))
        #expect(rezipped == decoded)
    }

    @Test func theCommittedVersion3FixtureDecodesAndReencodesToTheSameBytes() throws {
        let file = try fixture("backup-v3", extension: "htbackup")
        let decoded = try HealthBackupCodec.decode(file)
        #expect(decoded.formatVersion == 3)
        #expect(decoded.backup == version3Backup)
        // Written before nutrient goals.
        #expect(decoded.backup.nutrientGoals == nil)
        var asWritten = decoded.backup
        asWritten.formatVersion = 3
        #expect(try HealthBackupCodec.encode(asWritten) == file)

        let menu = try #require(decoded.backup.restaurantMenus?.first)
        #expect(menu.items?.map(\.name) == ["Sirloin", "Crème brûlée", "Iced Tea"])
        // The food's link names an item that's in the menu.
        let link = try #require(decoded.backup.foods.first?.menuItemID)
        #expect(menu.items?.first?.itemID(menuIdentifier: try #require(menu.identifier).uuidString) == link)
        #expect(decoded.backup.summary.restaurantMenus == 1)
        // A backup of nothing but menus isn't empty.
        #expect(!HealthBackup(restaurantMenus: [menu]).summary.isEmpty)
    }

    @Test func theCommittedVersion4FixtureDecodesAndReencodesToTheSameBytes() throws {
        let file = try fixture("backup-v4", extension: "htbackup")
        let decoded = try HealthBackupCodec.decode(file)
        #expect(decoded.formatVersion == 4)
        #expect(decoded.backup == version4Backup)
        #expect(try HealthBackupCodec.encode(decoded.backup) == file)

        // Every goal restores: the cleared one, and the one for a nutrient
        // this version doesn't know.
        let plan = decoded.backup.restorePlan
        #expect(plan.records == decoded.backup)
        #expect(plan.records.nutrientGoals?.map(\.cleared) == [nil, nil, nil, true])
        #expect(plan.unreadable == 0)
        #expect(decoded.backup.summary.nutrientGoals == 4)
        // A backup of nothing but nutrient goals isn't empty.
        #expect(!HealthBackup(nutrientGoals: decoded.backup.nutrientGoals).summary.isEmpty)
    }

    @Test func anUnreadableMenuItemIsLeftOutAndTheRestOfTheMenuReads() throws {
        let decoded = try HealthBackupCodec.decode(json("""
        {"format": "healthtracker-backup", "formatVersion": 3, "foods": [{"name": "Fries", "menuItemID": 7}],
         "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": [],
         "restaurantMenus": [
           {"identifier": "4F2E9C1B-7A35-4D0E-B6C8-92D1E5A7F304", "name": "Prairie Grill", "importedAt": "yesterday", "items": [
             {"key": "fries|", "name": "Fries", "nutrients": {"energy": 450}},
             {"name": "No key or values"},
             "Salad",
             {"key": "soup|", "name": "Soup", "nutrients": {"energy": 180}}
           ]},
           {"identifier": "not a UUID", "name": 3, "items": "none"}
         ]}
        """))
        let menus = try #require(decoded.backup.restaurantMenus)
        #expect(menus.first?.items?.map(\.name) == ["Fries", "Soup"])
        #expect(menus.first?.importedAt == nil)
        #expect(menus.last == HealthBackup.RestaurantMenu())
        #expect(decoded.backup.foods.first?.menuItemID == nil)
    }

    @Test func damagedOrForeignArchivesAreRejectedWithAReason() throws {
        let file = try HealthBackupCodec.encode(version2Backup)
        // A flipped byte in the deflated JSON fails its CRC.
        var flipped = file
        flipped[60] ^= 0xFF
        #expect(throws: HealthBackupError.damaged) { try HealthBackupCodec.decode(flipped) }
        // Cut short.
        #expect(throws: HealthBackupError.damaged) { try HealthBackupCodec.decode(file.prefix(file.count - 10)) }

        let photo = ZipArchive.Entry(name: "photos/food-1.jpg", data: Self.red, compressed: false)
        func archive(_ name: String, _ text: String) throws -> Data {
            try ZipArchive.write([ZipArchive.Entry(name: name, data: Data(text.utf8), compressed: true), photo], modified: nil)
        }
        let header = #"{"format": "healthtracker-backup", "formatVersion": %d, "foods": [], "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": []}"#
        // Some other zip, or a backup.json too deep or in __MACOSX.
        #expect(throws: HealthBackupError.notABackup) { try HealthBackupCodec.decode(try ZipArchive.write([photo], modified: nil)) }
        #expect(throws: HealthBackupError.notABackup) { try HealthBackupCodec.decode(archive("a/b/backup.json", String(format: header, 2))) }
        #expect(throws: HealthBackupError.notABackup) { try HealthBackupCodec.decode(archive("__MACOSX/backup.json", String(format: header, 2))) }
        // backup.json that isn't JSON, or isn't ours.
        #expect(throws: HealthBackupError.notABackup) { try HealthBackupCodec.decode(archive("backup.json", "Date,Weight")) }
        #expect(throws: HealthBackupError.notABackup) { try HealthBackupCodec.decode(archive("backup.json", #"{"format": "another-app"}"#)) }
        #expect(throws: HealthBackupError.newerVersion(5)) { try HealthBackupCodec.decode(archive("backup.json", String(format: header, 5))) }
        // One top-level folder is fine, as is macOS's metadata beside it.
        let folder = try ZipArchive.write([
            ZipArchive.Entry(name: "__MACOSX/Backup/._backup.json", data: Data([0]), compressed: false),
            ZipArchive.Entry(name: "Backup/backup.json", data: Data(String(format: header, 2).utf8), compressed: true),
        ], modified: nil)
        #expect(try HealthBackupCodec.decode(folder).formatVersion == 2)
    }

    @Test func missingPhotosReadAsNilAndTheRestRestores() throws {
        let file = try HealthBackupCodec.encode(version2Backup)
        var entries = try ZipArchive.read(file)
        entries["photos/scan-1-front.jpg"] = nil
        let archive = try ZipArchive.write(
            entries.sorted { $0.key < $1.key }.map { ZipArchive.Entry(name: $0.key, data: $0.value, compressed: false) },
            modified: nil
        )
        var expected = version2Backup
        expected.pendingScans?[0].frontPhoto = nil
        #expect(try HealthBackupCodec.decode(archive).backup == expected)

        // backup.json taken out of the archive restores without its photos.
        let bare = try HealthBackupCodec.decode(try #require(entries["backup.json"]))
        #expect(bare.formatVersion == HealthBackup.currentFormatVersion)
        expected.foods[0].thumbnail = nil
        expected.pendingScans?[0].panelPhoto = nil
        #expect(bare.backup == expected)
    }

    @Test func photoNamesComeFromFoodIDsWhenSafeAndUnique() throws {
        let foods = [
            HealthBackup.Food(id: "a", thumbnail: Self.red),
            HealthBackup.Food(id: "../etc", thumbnail: Self.red),
            HealthBackup.Food(id: "a", thumbnail: Self.red),
            HealthBackup.Food(thumbnail: Self.red),
            HealthBackup.Food(id: "4", thumbnail: Self.red),
            HealthBackup.Food(id: "no-photo"),
            // A panel without a thumbnail still gets the food's name.
            HealthBackup.Food(id: "panel-only", panelPhoto: Self.blue),
            HealthBackup.Food(id: "a", thumbnail: Self.green, panelPhoto: Self.blue),
            // `food-b-panel.jpg` is food b's panel, so this id can't have it.
            HealthBackup.Food(id: "b", panelPhoto: Self.blue),
            HealthBackup.Food(id: "b-panel", thumbnail: Self.green),
        ]
        let entries = try ZipArchive.read(try HealthBackupCodec.encode(HealthBackup(foods: foods)))
        #expect(entries.keys.sorted() == [
            "backup.json", "photos/food-10.jpg", "photos/food-2.jpg", "photos/food-3.jpg", "photos/food-4-2.jpg", "photos/food-4.jpg",
            "photos/food-8-panel.jpg", "photos/food-8.jpg", "photos/food-a.jpg", "photos/food-b-panel.jpg", "photos/food-panel-only-panel.jpg",
        ])
        #expect(entries["photos/food-8-panel.jpg"] == Self.blue)
        #expect(entries["photos/food-10.jpg"] == Self.green)
        let decoded = try HealthBackupCodec.decode(try HealthBackupCodec.encode(HealthBackup(foods: foods))).backup
        #expect(decoded.foods == foods)
    }

    @Test func photosAreStoredAsFilesNotBase64() throws {
        // A year of meals and 200 20 KB photos: the archive is close to the
        // photo bytes plus compressed JSON, not 4/3 of the photos as base64
        // made it. Photos are stored, so their content doesn't matter.
        let photos = (0..<200).map { Data(repeating: UInt8($0), count: 20_000) }
        let foods = photos.enumerated().map { HealthBackup.Food(id: "food-\($0.offset + 1)", name: "Food \($0.offset)", thumbnail: $0.element) }
        let backup = HealthBackup(foods: foods, meals: syntheticMeals(days: 365))
        let photoBytes = photos.reduce(0) { $0 + $1.count }
        let archive = try HealthBackupCodec.encode(backup)
        let json = try document(archive)
        print("Backup with photos: \(photoBytes) photo bytes, JSON \(json.count) bytes, archive \(archive.count) bytes")
        #expect(archive.count < photoBytes + json.count / 4 + 100_000)
        #expect(Double(archive.count) < Double(photoBytes) * 4 / 3)
    }

    @Test func aMultiYearBackupEncodesQuickly() throws {
        // About five years of logging: 4 meals a day, 3 entries each.
        let backup = HealthBackup(meals: syntheticMeals(days: 5 * 365))
        let clock = ContinuousClock()
        var archive = Data()
        let elapsed = try clock.measure { archive = try HealthBackupCodec.encode(backup) }
        let json = try document(archive)
        print("Multi-year backup: \(backup.summary.foodEntries) entries, JSON \(json.count) bytes, archive \(archive.count) bytes, encoded in \(elapsed)")
        #expect(elapsed < .seconds(30))
        #expect(try HealthBackupCodec.decode(archive).backup.summary.foodEntries == 5 * 365 * 12)
    }

    private func syntheticMeals(days: Int) -> [HealthBackup.Meal] {
        let start = date("2022-01-01T12:00:00Z")
        let types = ["breakfast", "lunch", "dinner", "snack"]
        return (0..<days * 4).map { index in
            let time = start.addingTimeInterval(Double(index) * 21_600)
            return HealthBackup.Meal(
                timestamp: time, timeZone: "America/Toronto", mealType: types[index % 4],
                entries: (0..<3).map { (item: Int) -> HealthBackup.FoodEntry in
                    let energy = Double(100 + item * 37)
                    let grams = Double(30 + index % 50)
                    let label = NutrientValues([.energy: energy, .protein: 4, .totalFat: 2.5])
                    return HealthBackup.FoodEntry(
                        syncID: UUID(), healthSyncVersion: 1, foodID: "food-\(item + 1)", name: "Food \(item)",
                        amount: .grams(grams), labelBasis: .per100Grams, labelNutrients: label, createdAt: time
                    )
                }
            )
        }
    }

    @Test func missingAndUnreadableFieldsFallBackWithoutFailingTheFile() throws {
        let decoded = try HealthBackupCodec.decode(json("""
        {"format": "healthtracker-backup", "formatVersion": 1,
         "foods": [{"name": "Apple", "labelBasis": {"perServingOfSomethingNew": {}}, "createdAt": "yesterday", "panelPhoto": 12},
                   {"name": "Pear", "panelPhoto": "/9j/2Q=="}],
         "meals": [{"timestamp": "2026-11-02T12:30:00Z", "entries": [{"name": "Apple", "amount": 3}]}],
         "weights": [{"kilograms": "heavy"}], "calorieGoals": [], "dailyActivity": []}
        """))
        let food = try #require(decoded.backup.foods.first)
        #expect(food.name == "Apple")
        #expect(food.labelBasis == nil)
        #expect(food.createdAt == nil)
        #expect(food.panelPhoto == nil)
        // Version 1 carries a panel photo as base64.
        #expect(decoded.backup.foods.last?.panelPhoto == Data([0xFF, 0xD8, 0xFF, 0xD9]))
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

    @Test func aWeightGoalAndProfileRoundTripAsSingleObjects() throws {
        let backup = HealthBackup(
            exportedAt: date("2026-12-09T12:00:00Z"),
            weightGoal: HealthBackup.WeightGoal(
                goalKilograms: 75, startKilograms: 82.4, targetDay: date("2027-06-01T04:00:00Z"), timeZone: "America/Toronto",
                createdAt: date("2026-12-01T15:00:00Z"), updatedAt: date("2026-12-02T15:00:00Z")
            ),
            userProfile: HealthBackup.UserProfile(
                birthDate: date("1985-04-12T00:00:00Z"), sex: "female", heightCentimetres: 170.5,
                createdAt: date("2026-12-01T15:00:00Z"), updatedAt: date("2026-12-01T15:00:00Z")
            )
        )
        let archive = try HealthBackupCodec.encode(backup)
        #expect(try HealthBackupCodec.decode(archive).backup == backup)
        let text = try #require(String(data: try document(archive), encoding: .utf8))
        #expect(text.contains("\"goalKilograms\" : 75"))
        #expect(text.contains("\"targetDay\" : \"2027-06-01T04:00:00.000Z\""))
        #expect(text.contains("\"sex\" : \"female\""))
        #expect(backup.summary.weightGoals == 1)
        #expect(backup.summary.userProfiles == 1)
        #expect(!backup.summary.isEmpty)
        // Without them, the keys are left out, as older files have them.
        let plain = String(data: try document(HealthBackupCodec.encode(HealthBackup())), encoding: .utf8) ?? ""
        #expect(!plain.contains("weightGoal") && !plain.contains("userProfile"))
    }

    @Test func aQuickCaloriesEntryKeepsItsFlagAndOlderOrDamagedEntriesReadAsAbsent() throws {
        let quick = HealthBackup.FoodEntry(
            syncID: UUID(), name: "Pizza", amount: .servings(2, servingName: "slice"),
            labelBasis: .serving(ServingSize(name: "slice")), labelNutrients: NutrientValues([.energy: 260]), isQuickCalories: true
        )
        let backup = HealthBackup(meals: [HealthBackup.Meal(timestamp: date("2026-12-16T18:00:00Z"), entries: [quick])])
        let archive = try HealthBackupCodec.encode(backup)
        #expect(try HealthBackupCodec.decode(archive).backup == backup)
        let text = try #require(String(data: try document(archive), encoding: .utf8))
        #expect(text.contains("\"isQuickCalories\" : true"))
        // Absent (older files) or unreadable, it reads as nil: a food's entry.
        let decoded = try HealthBackupCodec.decode(json("""
        {"format": "healthtracker-backup", "formatVersion": 2, "foods": [], "weights": [], "calorieGoals": [], "dailyActivity": [],
         "meals": [{"timestamp": "2026-12-16T18:00:00Z", "entries": [{"name": "Apple"}, {"name": "Tea", "isQuickCalories": "yes"}]}]}
        """))
        #expect(decoded.backup.meals.first?.entries?.map(\.isQuickCalories) == [nil, nil])
    }

    @Test func aDamagedWeightGoalOrProfileReadsAsAbsentWithoutFailingTheFile() throws {
        let decoded = try HealthBackupCodec.decode(json("""
        {"format": "healthtracker-backup", "formatVersion": 2, "foods": [], "meals": [], "weights": [], "calorieGoals": [], "dailyActivity": [],
         "weightGoal": 75, "userProfile": {"heightCentimetres": "tall", "sex": "female"}}
        """))
        #expect(decoded.backup.weightGoal == nil)
        #expect(decoded.backup.userProfile == HealthBackup.UserProfile(sex: "female"))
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
        // A later version means existing fields are read differently, or
        // that this app would silently drop a whole kind of record.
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

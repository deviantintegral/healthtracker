import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct MigrationTests {
    @Test func v2StoreMigratesToV3WithDistinctSyncIDsAndUnchangedData() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreMigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let morning = try Date("2026-03-01T13:00:00Z", strategy: .iso8601)

        // A store written by the V2 app.
        do {
            let schema = Schema(versionedSchema: SchemaV2.self)
            let container = try ModelContainer(
                for: schema,
                configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)]
            )
            let context = ModelContext(container)
            let food = SchemaV2.Food(
                name: "Oats",
                labelBasis: .serving(ServingSize(name: "1 cup", grams: 40)),
                nutrients: NutrientValues([.energy: 150])
            )
            let meal = SchemaV2.Meal(timestamp: morning, mealType: .breakfast)
            context.insert(food)
            context.insert(meal)
            for servings in [1.0, 2.0] {
                let entry = try SchemaV2.FoodEntry.make(food: food, amount: .servings(servings, servingName: "1 cup"))
                context.insert(entry)
                entry.meal = meal
            }
            context.insert(SchemaV2.WeightEntry(timestamp: morning, kilograms: 80, note: "Before"))
            context.insert(SchemaV2.WeightEntry(timestamp: morning.addingTimeInterval(86_400), kilograms: 79.5))
            try context.save()
        }

        let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))

        let weights = try context.fetch(WeightEntry.newestFirst)
        #expect(weights.map(\.kilograms) == [79.5, 80])
        #expect(weights.map(\.note) == [nil, "Before"])
        #expect(weights.allSatisfy { $0.origin == .app && $0.healthSampleUUID == nil && $0.healthSourceName == nil })

        let entries = try context.fetch(FetchDescriptor<FoodEntry>())
        #expect(entries.count == 2)
        #expect(entries.map(\.nutrients).sorted { ($0[.energy] ?? 0) < ($1[.energy] ?? 0) }
            == [NutrientValues([.energy: 150]), NutrientValues([.energy: 300])])
        #expect(entries.allSatisfy { $0.meal?.mealType == .breakfast && $0.food?.name == "Oats" })

        // Every migrated row has its own identity, distinct across types.
        let ids = weights.map(\.syncID) + entries.map(\.syncID)
        #expect(Set(ids).count == 4)
    }

    @Test func twoDevicesMigratingTheSameV2RowsGetTheSameSyncIDs() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreSharedSyncIDTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        // Sub-millisecond times, as a device records them.
        let morning = try Date("2026-03-01T13:00:00Z", strategy: .iso8601).addingTimeInterval(0.123_756)
        let lunch = morning.addingTimeInterval(4 * 3600 + 0.000_7)

        /// Writes the same V2 rows to a store, passing every date through
        /// `round` (what an iCloud round trip leaves of it).
        func writeV2Store(at url: URL, round: (Date) -> Date) throws {
            let schema = Schema(versionedSchema: SchemaV2.self)
            let container = try ModelContainer(
                for: schema,
                configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)]
            )
            let context = ModelContext(container)
            let food = SchemaV2.Food(
                name: "Oats",
                labelBasis: .serving(ServingSize(name: "1 cup", grams: 40)),
                nutrients: NutrientValues([.energy: 150])
            )
            let meal = SchemaV2.Meal(timestamp: round(morning), mealType: .breakfast)
            context.insert(food)
            context.insert(meal)
            for (servings, createdAt) in [(1.0, morning), (2.0, lunch)] {
                let entry = try SchemaV2.FoodEntry.make(food: food, amount: .servings(servings, servingName: "1 cup"))
                entry.createdAt = round(createdAt)
                context.insert(entry)
                entry.meal = meal
            }
            // Two weights that can't be told apart, and one more.
            context.insert(SchemaV2.WeightEntry(timestamp: round(morning), kilograms: 80))
            context.insert(SchemaV2.WeightEntry(timestamp: round(morning), kilograms: 80))
            context.insert(SchemaV2.WeightEntry(timestamp: round(lunch), kilograms: 79.5, note: "After"))
            try context.save()
        }

        func migratedSyncIDs(at url: URL) throws -> (weights: Set<UUID>, entries: Set<UUID>) {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let weights = try context.fetch(FetchDescriptor<WeightEntry>())
            #expect(weights.allSatisfy { $0.origin == .app })
            return (Set(weights.map(\.syncID)), Set(try context.fetch(FetchDescriptor<FoodEntry>()).map(\.syncID)))
        }

        // The creating device, and two that received the rows through
        // iCloud: CloudKit keeps milliseconds, rounded or truncated.
        let first = directory.appending(path: "First.store")
        let rounded = directory.appending(path: "Rounded.store")
        let truncated = directory.appending(path: "Truncated.store")
        try writeV2Store(at: first) { $0 }
        try writeV2Store(at: rounded) { Date(timeIntervalSince1970: ($0.timeIntervalSince1970 * 1000).rounded() / 1000) }
        try writeV2Store(at: truncated) { Date(timeIntervalSince1970: ($0.timeIntervalSince1970 * 1000).rounded(.down) / 1000) }

        let one = try migratedSyncIDs(at: first)
        // Every row has its own identity, and every device agrees on them.
        #expect(one.weights.count == 3)
        #expect(one.entries.count == 2)
        #expect(one.weights.isDisjoint(with: one.entries))
        for other in [try migratedSyncIDs(at: rounded), try migratedSyncIDs(at: truncated)] {
            #expect(other.weights == one.weights)
            #expect(other.entries == one.entries)
        }
    }

    @Test func nameBasedUUIDsFollowRFC9562() {
        // RFC 9562 appendix A.4: "www.example.com" in the DNS namespace.
        let dns = UUID(uuidString: "6BA7B810-9DAD-11D1-80B4-00C04FD430C8")!
        #expect(MigrationSyncID.nameBased("www.example.com", namespace: dns)
            == UUID(uuidString: "2ED6657D-E927-568B-95E1-2665A8AEA6A2"))
    }

    @Test func v3StoreMigratesToV4AndKeepsAFoodThumbnail() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV4MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let syncID: UUID

        // A store written by the V3 app, laid out as HealthStoreContainer
        // lays it out: the main store plus the device-local sync state.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV3.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV3.mainStoreModels, version: SchemaV3.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV3.deviceLocalModels, version: SchemaV3.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let food = SchemaV3.Food(
                name: "Oats",
                brand: "Acme",
                labelBasis: .serving(ServingSize(name: "1 cup", grams: 40)),
                nutrients: NutrientValues([.energy: 150, .protein: 5])
            )
            context.insert(food)
            let entry = try SchemaV3.FoodEntry.make(food: food, amount: .servings(2, servingName: "1 cup"))
            context.insert(entry)
            syncID = entry.syncID
            let state = try SchemaV3.HealthSyncState.current(in: context)
            state.isConnected = true
            try context.save()
        }

        // Opening it with the current container migrates it in place.
        let thumbnail = Data((0..<300_000).map { UInt8($0 % 251) })
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let food = try #require(try context.fetch(FetchDescriptor<Food>()).first)
            #expect(food.name == "Oats")
            #expect(food.brand == "Acme")
            #expect(food.nutrients == NutrientValues([.energy: 150, .protein: 5]))
            #expect(food.thumbnailData == nil)
            let entry = try #require(food.entries?.first)
            #expect(entry.syncID == syncID)
            #expect(entry.nutrients == NutrientValues([.energy: 300, .protein: 10]))
            #expect(try HealthSyncState.current(in: context).isConnected)

            food.thumbnailData = thumbnail
            try context.save()
        }

        // The thumbnail survives reopening the store.
        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        let food = try #require(try reopened.fetch(FetchDescriptor<Food>()).first)
        #expect(food.thumbnailData == thumbnail)
    }

    @Test func v4StoreMigratesToV5WithFoodsNotFavourite() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV5MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let thumbnail = Data([0xFF, 0xD8, 0xFF, 0xE0])

        // A store written by the V4 app: main store plus device-local state.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV4.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV4.mainStoreModels, version: SchemaV4.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV4.deviceLocalModels, version: SchemaV4.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let oats = SchemaV4.Food(
                name: "Rolled oats",
                labelBasis: .serving(ServingSize(name: "½ cup (40 g)", grams: 40)),
                nutrients: NutrientValues([.energy: 150])
            )
            oats.thumbnailData = thumbnail
            context.insert(oats)
            context.insert(SchemaV4.Food(name: "Banana", nutrients: NutrientValues([.energy: 89])))
            let entry = try SchemaV4.FoodEntry.make(food: oats, amount: .servings(1, servingName: "½ cup (40 g)"))
            context.insert(entry)
            try SchemaV4.HealthSyncState.current(in: context).isConnected = true
            try context.save()
        }

        // The current container migrates it; every food reads as not
        // favourite and keeps its data.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let foods = try context.fetch(Food.byName)
            #expect(foods.map(\.name) == ["Banana", "Rolled oats"])
            #expect(foods.allSatisfy { !$0.isFavorite })
            let oats = try #require(foods.last)
            #expect(oats.thumbnailData == thumbnail)
            #expect(oats.entries?.count == 1)
            #expect(try HealthSyncState.current(in: context).isConnected)

            oats.isFavorite = true
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try reopened.fetch(Food.byName).map(\.isFavorite) == [false, true])
    }

    @Test func v5StoreMigratesToV6WithNoRecipesAndNothingIncomplete() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV6MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let syncID: UUID

        // A store written by the V5 app: main store plus device-local state.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV5.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV5.mainStoreModels, version: SchemaV5.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV5.deviceLocalModels, version: SchemaV5.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let oats = SchemaV5.Food(
                name: "Rolled oats",
                labelBasis: .serving(ServingSize(name: "½ cup (40 g)", grams: 40)),
                nutrients: NutrientValues([.energy: 150, .totalFat: 2.5])
            )
            oats.isFavorite = true
            context.insert(oats)
            let meal = SchemaV5.Meal(mealType: .breakfast)
            context.insert(meal)
            let entry = try SchemaV5.FoodEntry.make(food: oats, amount: .servings(2, servingName: "½ cup (40 g)"))
            context.insert(entry)
            entry.meal = meal
            syncID = entry.syncID
            try SchemaV5.HealthSyncState.current(in: context).isConnected = true
            try context.save()
        }

        // The current container migrates it. The food isn't a recipe, and
        // the entry has nothing incomplete.
        let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        let oats = try #require(try context.fetch(Food.byName).first)
        #expect(oats.name == "Rolled oats")
        #expect(oats.isFavorite)
        #expect(!oats.isRecipe)
        #expect(oats.recipeCookedWeightGrams == nil)
        #expect(oats.incompleteNutrients.isEmpty)
        #expect(oats.sortedIngredients.isEmpty)
        #expect(oats.usedIn?.isEmpty ?? true)
        let entry = try #require(oats.entries?.first)
        #expect(entry.syncID == syncID)
        #expect(entry.nutrients == NutrientValues([.energy: 300, .totalFat: 5]))
        #expect(entry.incompleteNutrients.isEmpty)
        #expect(try HealthSyncState.current(in: context).isConnected)
        #expect(try context.fetchCount(FetchDescriptor<RecipeIngredient>()) == 0)

        // The migrated food can go into a new recipe.
        let recipe = try RecipeStore.save(
            nil,
            name: "Overnight oats",
            servings: 2,
            cookedWeightGrams: nil,
            photo: nil,
            rating: nil,
            ingredients: [RecipeIngredientDraft(food: oats, amount: .servings(2, servingName: "½ cup (40 g)"))],
            in: context
        )
        try context.save()
        #expect(recipe.nutrients == NutrientValues([.energy: 150, .totalFat: 2.5]))
    }

    @Test func v6StoreMigratesToV7WithNoReferenceCopies() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV7MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let syncID: UUID

        // A store written by the V6 app: main store plus device-local state.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV6.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV6.mainStoreModels, version: SchemaV6.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV6.deviceLocalModels, version: SchemaV6.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let apple = SchemaV6.Food(
                name: "Apple",
                labelBasis: .per100Grams,
                servingSizes: [ServingSize(name: "1 medium", grams: 182)],
                nutrients: NutrientValues([.energy: 52, .totalCarbohydrate: 14])
            )
            apple.isFavorite = true
            context.insert(apple)
            let meal = SchemaV6.Meal(mealType: .snack)
            context.insert(meal)
            let entry = try SchemaV6.FoodEntry.make(food: apple, amount: .grams(200))
            context.insert(entry)
            entry.meal = meal
            syncID = entry.syncID
            try SchemaV6.HealthSyncState.current(in: context).isConnected = true
            try context.save()
        }

        // The current container migrates it. The food isn't a reference
        // copy, and everything else is unchanged.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let apple = try #require(try context.fetch(Food.byName).first)
            #expect(apple.name == "Apple")
            #expect(apple.referenceID == nil)
            #expect(apple.isFavorite)
            #expect(apple.servingSizes == [ServingSize(name: "1 medium", grams: 182)])
            let entry = try #require(apple.entries?.first)
            #expect(entry.syncID == syncID)
            #expect(entry.nutrients == NutrientValues([.energy: 104, .totalCarbohydrate: 28]))
            #expect(try HealthSyncState.current(in: context).isConnected)

            // The new field can be set and is saved.
            apple.referenceID = "cnf:1696"
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try reopened.fetch(Food.byName).map(\.referenceID) == ["cnf:1696"])
    }

    @Test func v7StoreMigratesToV8KeepingSyncStateWithNoLeftovers() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV8MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let foodIdentifier = HealthSyncIdentifier.make(kind: .food, id: UUID())
        let protein = "HKQuantityTypeIdentifierDietaryProtein"

        // A store written by the V7 app, with this device's sync state.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV7.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV7.mainStoreModels, version: SchemaV7.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV7.deviceLocalModels, version: SchemaV7.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            context.insert(SchemaV7.WeightEntry(kilograms: 80))
            let state = try SchemaV7.HealthSyncState.current(in: context)
            state.isConnected = true
            state.setAnchor(Data([1, 2, 3]), for: "HKQuantityTypeIdentifierBodyMass")
            state.setWrittenVersion(2, for: foodIdentifier)
            try context.save()
        }

        // The current container migrates it. The sync state is kept, and
        // starts with no remembered types and no leftovers.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 1)
            let state = try HealthSyncState.current(in: context)
            #expect(state.isConnected)
            #expect(state.anchor(for: "HKQuantityTypeIdentifierBodyMass") == Data([1, 2, 3]))
            #expect(state.writtenVersion(for: foodIdentifier) == 2)
            #expect(state.allowedDietaryTypes.isEmpty)
            #expect(state.foodLeftovers.isEmpty)

            // The new columns can be set and are saved.
            state.allowedDietaryTypes = [protein]
            var leftovers = state.foodLeftovers
            leftovers.record(syncIdentifier: foodIdentifier, revoked: [protein])
            state.foodLeftovers = leftovers
            try context.save()
        }

        let state = try HealthSyncState.current(in: ModelContext(try HealthStoreContainer.make(.local(url: url))))
        #expect(state.allowedDietaryTypes == [protein])
        #expect(state.foodLeftovers.types == [foodIdentifier: [protein]])
    }

    @Test func v8StoreMigratesToV9WithNoBarcodesOrPendingScans() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV9MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")

        // A store written by the V8 app, with a reference copy.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV8.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV8.mainStoreModels, version: SchemaV8.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV8.deviceLocalModels, version: SchemaV8.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let apple = SchemaV8.Food(
                name: "Apple, raw, with skin",
                labelBasis: .per100Grams,
                nutrients: NutrientValues([.energy: 52])
            )
            apple.referenceID = "cnf:1696"
            context.insert(apple)
            try SchemaV8.HealthSyncState.current(in: context).isConnected = true
            try context.save()
        }

        // The current container migrates it: no food has a barcode, there
        // are no pending scans, and everything else is unchanged.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let apple = try #require(try context.fetch(Food.byName).first)
            #expect(apple.referenceID == "cnf:1696")
            #expect(apple.barcode == nil)
            #expect(apple.pendingScans?.isEmpty ?? true)
            #expect(try context.fetchCount(FetchDescriptor<PendingScan>()) == 0)
            #expect(try HealthSyncState.current(in: context).isConnected)

            // The new field and model can be written and are saved.
            apple.barcode = "00065633073296"
            PendingScan.queue(deviceID: "mac", barcode: nil, food: apple, frontPhotoData: Data([1]), panelPhotoData: nil, in: context)
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try reopened.fetch(Food.byName).map(\.barcode) == ["00065633073296"])
        #expect(try reopened.fetch(FetchDescriptor<PendingScan>()).first?.frontPhotoData == Data([1]))
    }

    @Test func v9StoreMigratesToV10WithRecipesUnratedAndPhotosKept() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV10MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let photo = Data((0..<4_000).map { UInt8($0 % 251) })

        // A store written by the V9 app, with a recipe that has a photo.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV9.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV9.mainStoreModels, version: SchemaV9.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV9.deviceLocalModels, version: SchemaV9.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let soup = SchemaV9.Food(name: "Soup", labelBasis: .serving(ServingSize(name: "serving")), nutrients: NutrientValues([.energy: 150]))
            soup.recipeServings = 3
            soup.thumbnailData = photo
            context.insert(soup)
            try context.save()
        }

        // The current container migrates it: the recipe is unrated and its
        // photo is intact.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let soup = try #require(try context.fetch(Food.byName).first)
            #expect(soup.isRecipe)
            #expect(soup.rating == nil)
            #expect(soup.thumbnailData == photo)

            // The new field can be set and is saved.
            soup.rating = 4
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try reopened.fetch(Food.byName).map(\.rating) == [4])
    }

    @Test func v10StoreMigratesToV11WithRecipesHavingNoMethodOrLink() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV11MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")

        // A store written by the V10 app, with a recipe of one ingredient.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV10.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV10.mainStoreModels, version: SchemaV10.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV10.deviceLocalModels, version: SchemaV10.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let lentils = SchemaV10.Food(name: "Lentils", nutrients: NutrientValues([.energy: 116]))
            context.insert(lentils)
            let soup = SchemaV10.Food(name: "Lentil soup", notes: "Freezes well")
            soup.recipeServings = 4
            context.insert(soup)
            let row = SchemaV10.RecipeIngredient(
                snapshot: IngredientSnapshot(name: "Lentils", basis: .per100Grams, nutrients: NutrientValues([.energy: 116])),
                amount: .grams(400),
                position: 0
            )
            context.insert(row)
            row.recipe = soup
            row.food = lentils
            try context.save()
        }

        // The current container migrates it. The recipe has no method and
        // no link, and keeps its ingredients and notes.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let soup = try #require(try context.fetch(Food.byName).first { $0.name == "Lentil soup" })
            #expect(soup.isRecipe)
            #expect(soup.notes == "Freezes well")
            #expect(soup.sortedIngredients.map { $0.food?.name } == ["Lentils"])
            #expect(soup.recipeMethod == nil)
            #expect(soup.recipeSourceURL == nil)

            // The new fields can be set and are saved.
            soup.recipeMethod = "Simmer."
            soup.recipeSourceURL = "https://example.com/soup"
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        let soup = try #require(try reopened.fetch(Food.byName).first { $0.name == "Lentil soup" })
        #expect(soup.recipeMethod == "Simmer.")
        #expect(soup.recipeSourceURL == "https://example.com/soup")
    }

    @Test func v11StoreMigratesToV12WithPhotosKeptAndNoPanel() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV12MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let front = Data([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 0xFF, 0xD9])

        // A store written by the V11 app, with a scanned food's front photo.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV11.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV11.mainStoreModels, version: SchemaV11.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV11.deviceLocalModels, version: SchemaV11.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let cheerios = SchemaV11.Food(name: "Cheerios", nutrients: NutrientValues([.energy: 100]))
            cheerios.thumbnailData = front
            context.insert(cheerios)
            try context.save()
        }

        // The current container migrates it. The front photo is intact and
        // the food has no panel.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let cheerios = try #require(try context.fetch(Food.byName).first)
            #expect(cheerios.thumbnailData == front)
            #expect(cheerios.panelPhotoData == nil)

            // The new field can be set and is saved.
            cheerios.panelPhotoData = Data([9, 9])
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        let cheerios = try #require(try reopened.fetch(Food.byName).first)
        #expect(cheerios.thumbnailData == front)
        #expect(cheerios.panelPhotoData == Data([9, 9]))
    }

    @Test func v12StoreMigratesToV13WithNoGoalOrProfile() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV13MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let day = LoggedDay(year: 2026, month: 12, day: 1)

        // A store written by the V12 app, with a calorie goal.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV12.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV12.mainStoreModels, version: SchemaV12.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV12.deviceLocalModels, version: SchemaV12.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            context.insert(SchemaV12.CalorieGoal(effectiveFrom: day, kilocalories: 2000))
            try context.save()
        }

        // The current container migrates it: the goal is intact, and there
        // is no weight goal or profile until the user sets them.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            #expect(try context.fetch(FetchDescriptor<CalorieGoal>()).map(\.kilocalories) == [2000])
            #expect(try WeightGoal.current(in: context) == nil)
            #expect(try UserProfile.current(in: context) == nil)

            try WeightGoal.set(goalKilograms: 70, trendKilograms: 80, targetDay: day.adding(days: 90), in: context)
            try UserProfile.update(in: context) { $0.heightCentimetres = 170 }
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try WeightGoal.current(in: reopened)?.goalKilograms == 70)
        #expect(try UserProfile.current(in: reopened)?.heightCentimetres == 170)
    }

    @Test func v13StoreMigratesToV14WithEveryEntryAFoodsEntry() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV14MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let syncID = UUID()

        // A store written by the V13 app, with a logged food.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV13.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV13.mainStoreModels, version: SchemaV13.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV13.deviceLocalModels, version: SchemaV13.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let meal = SchemaV13.Meal()
            context.insert(meal)
            let entry = SchemaV13.FoodEntry(
                name: "Apple", brand: nil, basis: .per100Grams, servingSizes: [],
                labelNutrients: NutrientValues([.energy: 52]), amount: .grams(150)
            )
            entry.syncID = syncID
            context.insert(entry)
            entry.meal = meal
            try context.save()
        }

        // The current container migrates it: the entry is intact and isn't a
        // quick calories entry. A quick entry can then be stored.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let apple = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
            #expect(apple.syncID == syncID)
            #expect(apple.nutrients[.energy] == 78)
            #expect(!apple.isQuickCalories)
            apple.isQuickCalories = true
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try reopened.fetch(FetchDescriptor<FoodEntry>()).first?.isQuickCalories == true)
    }

    @Test func v14StoreMigratesToV15WithEveryGoalEntered() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV15MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let day = LoggedDay(year: 2026, month: 12, day: 1)

        // A store written by the V14 app, with a daily goal.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV14.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV14.mainStoreModels, version: SchemaV14.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV14.deviceLocalModels, version: SchemaV14.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            context.insert(SchemaV14.CalorieGoal(effectiveFrom: day, kilocalories: 2000))
            try context.save()
        }

        // The current container migrates it: the goal is intact and reads as
        // entered by hand. A source can then be stored.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let goal = try #require(try context.fetch(FetchDescriptor<CalorieGoal>()).first)
            #expect(goal.kilocalories == 2000)
            #expect(goal.effectiveDay == day)
            #expect(goal.sourceRaw == nil)
            #expect(goal.source == .entered)
            try CalorieGoal.set(kilocalories: 1820, from: day, source: .weightGoal, in: context)
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try reopened.fetch(FetchDescriptor<CalorieGoal>()).map(\.source) == [.weightGoal])
    }

    @Test func v15StoreMigratesToV16WithEverythingKept() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV16MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let day = LoggedDay(year: 2026, month: 12, day: 1)
        let utc = try #require(TimeZone(identifier: "UTC"))
        let noon = day.start(in: utc).addingTimeInterval(43_200)
        let photo = Data([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 0xFF, 0xD9])
        // Large enough to be stored outside the database file.
        let panel = Data(repeating: 7, count: 500_000)
        let entryID = UUID()
        let weightID = UUID()

        // A store written by the V15 app, with a row of every model.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV15.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV15.mainStoreModels, version: SchemaV15.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV15.deviceLocalModels, version: SchemaV15.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let lentils = SchemaV15.Food(name: "Lentils", brand: "Acme", nutrients: NutrientValues([.energy: 116]))
            lentils.thumbnailData = photo
            lentils.panelPhotoData = panel
            lentils.barcode = "00012345678905"
            context.insert(lentils)
            let soup = SchemaV15.Food(name: "Soup")
            soup.recipeServings = 4
            soup.rating = 5
            context.insert(soup)
            let ingredient = SchemaV15.RecipeIngredient(
                snapshot: IngredientSnapshot(name: "Lentils", basis: .per100Grams, nutrients: NutrientValues([.energy: 116])),
                amount: .grams(400),
                position: 0
            )
            context.insert(ingredient)
            ingredient.recipe = soup
            ingredient.food = lentils
            let meal = SchemaV15.Meal(timestamp: noon, timeZone: utc, mealType: .lunch, note: "Leftovers")
            context.insert(meal)
            let entry = try SchemaV15.FoodEntry.make(food: lentils, amount: .grams(150))
            entry.syncID = entryID
            entry.healthSyncVersion = 3
            context.insert(entry)
            entry.meal = meal
            let weight = SchemaV15.WeightEntry(timestamp: noon, kilograms: 80, note: "Morning")
            weight.syncID = weightID
            context.insert(weight)
            context.insert(SchemaV15.CalorieGoal(effectiveFrom: day, timeZone: utc, kilocalories: 2000, source: .weightGoal))
            context.insert(SchemaV15.DailyActivity(day: day, timeZone: utc, activeKilocalories: 420))
            context.insert(SchemaV15.PendingHealthDeletion(syncIdentifier: "food-1", kind: .food))
            context.insert(SchemaV15.PendingScan(deviceID: "phone", barcode: nil, food: lentils, frontPhotoData: photo, panelPhotoData: nil))
            context.insert(SchemaV15.WeightGoal(goalKilograms: 70, startKilograms: 80, targetDay: day, timeZone: utc))
            let profile = SchemaV15.UserProfile()
            profile.heightCentimetres = 170
            context.insert(profile)
            let state = try SchemaV15.HealthSyncState.current(in: context)
            state.isConnected = true
            state.setAnchor(Data([1, 2, 3]), for: "HKQuantityTypeIdentifierBodyMass")
            try context.save()
        }

        // The current container migrates it. Only the CloudKit copy is
        // encrypted, so every value and relationship is as it was.
        let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        let foods = try context.fetch(Food.byName)
        #expect(foods.map(\.name) == ["Lentils", "Soup"])
        let lentils = try #require(foods.first)
        #expect(lentils.brand == "Acme")
        #expect(lentils.nutrients == NutrientValues([.energy: 116]))
        #expect(lentils.thumbnailData == photo)
        #expect(lentils.panelPhotoData == panel)
        #expect(lentils.barcode == "00012345678905")
        let soup = try #require(foods.last)
        #expect(soup.recipeServings == 4)
        #expect(soup.rating == 5)
        #expect(soup.sortedIngredients.map(\.amount) == [.grams(400)])
        #expect(soup.sortedIngredients.first?.food === lentils)

        let meal = try #require(try context.fetch(FetchDescriptor<Meal>()).first)
        #expect(meal.timestamp == noon)
        #expect(meal.mealType == .lunch)
        #expect(meal.note == "Leftovers")
        let entry = try #require(meal.sortedEntries.first)
        #expect(entry.syncID == entryID)
        #expect(entry.healthSyncVersion == 3)
        #expect(entry.amount == .grams(150))
        #expect(entry.food === lentils)

        // A predicate on an encrypted attribute still works locally.
        let weights = try context.fetch(FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.syncID == weightID }))
        #expect(weights.map(\.kilograms) == [80])
        #expect(weights.first?.note == "Morning")
        let goal = try #require(try context.fetch(FetchDescriptor<CalorieGoal>()).first)
        #expect(goal.kilocalories == 2000)
        #expect(goal.source == .weightGoal)
        #expect(goal.effectiveDay == day)
        let activity = try #require(try context.fetch(FetchDescriptor<DailyActivity>()).first)
        #expect(activity.activeKilocalories == 420)
        #expect(activity.loggedDay == day)
        let deletion = try #require(try context.fetch(FetchDescriptor<PendingHealthDeletion>()).first)
        #expect(deletion.syncIdentifier == "food-1")
        #expect(deletion.kind == .food)
        let scan = try #require(try context.fetch(FetchDescriptor<PendingScan>()).first)
        #expect(scan.deviceID == "phone")
        #expect(scan.isCorrection)
        #expect(scan.food === lentils)
        #expect(scan.frontPhotoData == photo)
        #expect(try WeightGoal.current(in: context)?.goalKilograms == 70)
        #expect(try WeightGoal.current(in: context)?.targetLoggedDay == day)
        #expect(try UserProfile.current(in: context)?.heightCentimetres == 170)

        let state = try HealthSyncState.current(in: context)
        #expect(state.isConnected)
        #expect(state.anchor(for: "HKQuantityTypeIdentifierBodyMass") == Data([1, 2, 3]))
    }

    @Test func v16StoreMigratesToV17WithFoodsKeptAndNoMenus() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV17MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        // Large enough to be stored outside the database file.
        let panel = Data(repeating: 7, count: 500_000)

        // A store written by the V16 app.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV16.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV16.mainStoreModels, version: SchemaV16.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV16.deviceLocalModels, version: SchemaV16.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let lentils = SchemaV16.Food(name: "Lentils", brand: "Acme", nutrients: NutrientValues([.energy: 116]))
            lentils.panelPhotoData = panel
            lentils.referenceID = "cnf:1696"
            context.insert(lentils)
            let meal = SchemaV16.Meal(mealType: .lunch)
            context.insert(meal)
            let entry = try SchemaV16.FoodEntry.make(food: lentils, amount: .grams(150))
            context.insert(entry)
            entry.meal = meal
            let state = try SchemaV16.HealthSyncState.current(in: context)
            state.isConnected = true
            try context.save()
        }

        // The current container migrates it.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let foods = try context.fetch(Food.byName)
            #expect(foods.map(\.name) == ["Lentils"])
            let lentils = try #require(foods.first)
            #expect(lentils.brand == "Acme")
            #expect(lentils.nutrients == NutrientValues([.energy: 116]))
            #expect(lentils.panelPhotoData == panel)
            #expect(lentils.referenceID == "cnf:1696")
            #expect(lentils.menuItemID == nil)
            let entry = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
            #expect(entry.amount == .grams(150))
            #expect(entry.food === lentils)
            #expect(entry.meal?.mealType == .lunch)
            #expect(try HealthSyncState.current(in: context).isConnected)
            #expect(try RestaurantMenuStore.menus(in: context).isEmpty)

            // The migrated store takes a menu.
            try RestaurantMenuStore.save(
                name: "Juniper", items: [RestaurantMenuItem(name: "Fries", nutrients: [.energy: 450])],
                source: .file(name: "menu.pdf"), in: context)
            try context.save()
        }
        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try RestaurantMenuStore.menus(in: reopened).map { $0.items.map(\.name) } == [["Fries"]])
    }

    @Test func v17StoreMigratesToV18WithDataKeptAndNoNutrientGoals() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreV18MigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let day = LoggedDay(year: 2026, month: 12, day: 1)

        // A store written by the V17 app.
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: SchemaV17.self),
                configurations: [
                    ModelConfiguration(
                        schema: Schema(SchemaV17.mainStoreModels, version: SchemaV17.versionIdentifier),
                        url: url,
                        cloudKitDatabase: .none
                    ),
                    ModelConfiguration(
                        HealthStoreContainer.syncStateConfigurationName,
                        schema: Schema(SchemaV17.deviceLocalModels, version: SchemaV17.versionIdentifier),
                        url: HealthStoreContainer.syncStateURL(besides: url),
                        cloudKitDatabase: .none
                    ),
                ]
            )
            let context = ModelContext(container)
            let fries = SchemaV17.Food(name: "Fries", brand: "Juniper", nutrients: NutrientValues([.energy: 300, .sodium: 210]))
            fries.menuItemID = "juniper/fries"
            context.insert(fries)
            let meal = SchemaV17.Meal(mealType: .lunch)
            context.insert(meal)
            let entry = try SchemaV17.FoodEntry.make(food: fries, amount: .grams(150))
            context.insert(entry)
            entry.meal = meal
            context.insert(SchemaV17.CalorieGoal(effectiveFrom: day, kilocalories: 2000))
            let menu = SchemaV17.RestaurantMenu(name: "Juniper")
            menu.items = [RestaurantMenuItem(name: "Fries", nutrients: [.energy: 450])]
            context.insert(menu)
            let state = try SchemaV17.HealthSyncState.current(in: context)
            state.isConnected = true
            try context.save()
        }

        // The current container migrates it.
        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let fries = try #require(try context.fetch(Food.byName).first)
            #expect(fries.name == "Fries")
            #expect(fries.nutrients == NutrientValues([.energy: 300, .sodium: 210]))
            #expect(fries.menuItemID == "juniper/fries")
            let entry = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
            #expect(entry.amount == .grams(150))
            #expect(entry.food === fries)
            #expect(entry.meal?.mealType == .lunch)
            #expect(try CalorieGoal.inEffect(on: day, in: context)?.kilocalories == 2000)
            #expect(try RestaurantMenuStore.menus(in: context).map { $0.items.map(\.name) } == [["Fries"]])
            #expect(try HealthSyncState.current(in: context).isConnected)
            #expect(try context.fetchCount(NutrientGoal.history) == 0)

            // The migrated store takes a nutrient goal.
            try NutrientGoal.set(.sodium, amount: 2300, from: day, in: context)
            try context.save()
        }
        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        #expect(try DaySummary.load(day: day, in: reopened).nutrientGoals[.sodium]?.amount == 2300)
    }

    @Test func newRowsGetTheirOwnSyncIDs() throws {
        let context = ModelContext(try HealthStoreContainer.make(.inMemory))
        let first = WeightEntry(kilograms: 80)
        let second = WeightEntry(kilograms: 81)
        context.insert(first)
        context.insert(second)
        try context.save()
        #expect(first.syncID != second.syncID)
        #expect(first.origin == .app)
    }

    @Test func syncStateLivesInItsOwnStoreFile() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreSyncStateTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")

        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            let state = try HealthSyncState.current(in: context)
            state.isConnected = true
            state.setAnchor(Data([1, 2, 3]), for: "HKQuantityTypeIdentifierBodyMass")
            try context.save()
        }

        let syncStateURL = HealthStoreContainer.syncStateConfiguration(for: .local(url: url)).url
        #expect(syncStateURL != url)
        #expect(FileManager.default.fileExists(atPath: syncStateURL.path(percentEncoded: false)))

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        let state = try HealthSyncState.current(in: reopened)
        #expect(state.isConnected)
        #expect(state.anchor(for: "HKQuantityTypeIdentifierBodyMass") == Data([1, 2, 3]))
        #expect(try reopened.fetchCount(FetchDescriptor<HealthSyncState>()) == 1)
    }
}

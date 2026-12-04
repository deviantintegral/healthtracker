import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct HealthStoreContainerTests {
    @Test func localStorePersistsFoodsAcrossContainers() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")

        do {
            let context = ModelContext(try HealthStoreContainer.make(.local(url: url)))
            context.insert(Food(
                name: "Oats",
                labelBasis: .serving(ServingSize(name: "40 g", grams: 40)),
                servingSizes: [ServingSize(name: "1 cup", grams: 80)],
                nutrients: NutrientValues([.energy: 150, .dietaryFiber: 4])
            ))
            try context.save()
        }

        let reopened = ModelContext(try HealthStoreContainer.make(.local(url: url)))
        let food = try #require(try reopened.fetch(FetchDescriptor<Food>()).first)
        #expect(food.name == "Oats")
        #expect(food.labelBasis == .serving(ServingSize(name: "40 g", grams: 40)))
        #expect(food.servingSizes == [ServingSize(name: "1 cup", grams: 80)])
        #expect(food.nutrients == NutrientValues([.energy: 150, .dietaryFiber: 4]))
    }

    @Test func configurationsTargetTheRightCloudKitContainer() {
        let cloudKit = HealthStoreContainer.modelConfiguration(
            for: .cloudKit(containerIdentifier: HealthStoreContainer.cloudKitContainerIdentifier)
        )
        #expect(cloudKit.cloudKitContainerIdentifier == "iCloud.ca.furrypaws.healthtracker")

        // Local and in-memory stores must never mirror to CloudKit.
        #expect(HealthStoreContainer.modelConfiguration(for: .local()).cloudKitContainerIdentifier == nil)
        #expect(HealthStoreContainer.modelConfiguration(for: .inMemory).cloudKitContainerIdentifier == nil)
    }

    @Test func syncStateIsDeviceLocalInEveryConfiguration() {
        let cloudKit = StoreConfiguration.cloudKit(containerIdentifier: HealthStoreContainer.cloudKitContainerIdentifier)
        for configuration in [cloudKit, .local(), .inMemory] {
            let main = HealthStoreContainer.modelConfiguration(for: configuration)
            let syncState = HealthStoreContainer.syncStateConfiguration(for: configuration)
            #expect(syncState.cloudKitContainerIdentifier == nil)
            #expect(syncState.schema?.entities.map(\.name) == ["HealthSyncState"])
            #expect(main.schema?.entities.contains { $0.name == "HealthSyncState" } == false)
            #expect(HealthStoreContainer.modelConfigurations(for: configuration).count == 2)
        }
        // The synced models still mirror to the app's container.
        #expect(HealthStoreContainer.modelConfiguration(for: cloudKit).cloudKitContainerIdentifier == "iCloud.ca.furrypaws.healthtracker")
    }
}

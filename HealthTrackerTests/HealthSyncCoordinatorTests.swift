#if os(iOS)
import Foundation
import HealthCore
import HealthStore
import HealthSync
import SwiftData
import Testing
@testable import HealthTracker

@MainActor
struct HealthSyncCoordinatorTests {
    private let uiTestArguments = ["HealthTracker", "-ui-testing", "YES", "-fake-health", "YES"]

    @Test func fakeHealthNeedsBothLaunchArguments() {
        #expect(HealthSyncCoordinator.usesFakeHealth(arguments: uiTestArguments))
        // A normal launch always uses HealthKit, even with the flag.
        #expect(!HealthSyncCoordinator.usesFakeHealth(arguments: ["HealthTracker", "-fake-health", "YES"]))
        #expect(!HealthSyncCoordinator.usesFakeHealth(arguments: ["HealthTracker", "-ui-testing", "YES"]))
    }

    @Test func nothingSyncsBeforeConnecting() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let coordinator = HealthSyncCoordinator.make(container: container, arguments: uiTestArguments)

        await coordinator.syncNow()

        #expect(!coordinator.isConnected)
        #expect(coordinator.lastSyncDate == nil)
        #expect(coordinator.statuses.values.allSatisfy { $0 == .notConnected })
        #expect(try ModelContext(container).fetch(FetchDescriptor<WeightEntry>()).isEmpty)
    }

    @Test func connectingTheUITestFakeImportsItsScaleWeight() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let coordinator = HealthSyncCoordinator.make(container: container, arguments: uiTestArguments)

        await coordinator.connect()

        #expect(coordinator.isConnected)
        #expect(coordinator.lastError == nil)
        #expect(coordinator.lastSyncDate != nil)
        #expect(coordinator.firstSyncProgress == nil)
        #expect(coordinator.statuses == [.weight: .connected, .activeEnergy: .connected, .nutrition: .connected])
        let context = ModelContext(container)
        let weights = try context.fetch(FetchDescriptor<WeightEntry>())
        #expect(weights.map(\.healthSourceName) == [HealthSyncCoordinator.fakeScaleSourceName])
        #expect(try HealthSyncState.current(in: context).isConnected)
    }

    @Test func aBackgroundUpdateCompletesOnlyAfterItsSync() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let fake = FakeHealthGateway()
        let coordinator = HealthSyncCoordinator(container: container, gateway: fake, isAvailable: true)
        await coordinator.connect()
        #expect(await fake.backgroundDeliveryEnabled)

        await fake.addExternalWeight(kilograms: 80, date: .now, sourceName: "Smart Scale")
        // Returns once the coordinator has called the update's completion.
        await fake.sendObserverUpdate(for: .bodyMass)

        let weights = try ModelContext(container).fetch(FetchDescriptor<WeightEntry>())
        #expect(weights.map(\.kilograms) == [80])
    }

    @Test func connectionPersistsAcrossLaunches() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let first = HealthSyncCoordinator(container: container, gateway: FakeHealthGateway(), isAvailable: true)
        await first.connect()

        let relaunched = HealthSyncCoordinator(container: container, gateway: FakeHealthGateway(authorized: true), isAvailable: true)

        #expect(relaunched.isConnected)
        #expect(first.lastSyncDate != nil)
        #expect(relaunched.lastSyncDate != nil)
    }

    /// Settings > Backup & Restore > Developer > Sample Data turns sync off before generating,
    /// so nothing it saves reaches Health, now or after a relaunch.
    @Test func nothingSyncsAfterDisconnecting() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let fake = FakeHealthGateway()
        let coordinator = HealthSyncCoordinator(container: container, gateway: fake, isAvailable: true, saveDebounce: .milliseconds(50))
        await coordinator.connect()
        let lastSync = try #require(coordinator.lastSyncDate)
        let writes = await fake.writeCount

        try await coordinator.disconnect()

        #expect(!coordinator.isConnected)
        #expect(coordinator.statuses.values.allSatisfy { $0 == .notConnected })
        // A save that would normally sync after the debounce, a direct
        // request and a background update: none runs a pass.
        container.mainContext.insert(WeightEntry(kilograms: 70))
        try container.mainContext.save()
        try await Task.sleep(for: .milliseconds(300))
        await coordinator.syncNow()
        await fake.sendObserverUpdate(for: .bodyMass)
        #expect(coordinator.lastSyncDate == lastSync)
        #expect(await fake.writeCount == writes)
        #expect(await fake.weights.isEmpty)

        let relaunched = HealthSyncCoordinator(container: container, gateway: FakeHealthGateway(authorized: true), isAvailable: true)
        #expect(!relaunched.isConnected)
        #expect(try !HealthSyncState.current(in: ModelContext(container)).isConnected)
    }

    @Test func onlySavesOfSyncedModelsTriggerSync() throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let context = ModelContext(container)
        let weight = WeightEntry(kilograms: 70)
        let goal = CalorieGoal(effectiveFrom: LoggedDay(date: .now, timeZone: .current), kilocalories: 2000)
        context.insert(weight)
        context.insert(goal)
        try context.save()

        let key = ModelContext.NotificationKey.updatedIdentifiers.rawValue
        #expect(HealthSyncCoordinator.touchesSyncedModels([key: [weight.persistentModelID]]))
        #expect(!HealthSyncCoordinator.touchesSyncedModels([key: [goal.persistentModelID]]))
        #expect(!HealthSyncCoordinator.touchesSyncedModels(nil))
    }
}
#endif

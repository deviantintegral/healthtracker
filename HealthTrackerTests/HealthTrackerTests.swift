import HealthStore
import Testing
@testable import HealthTracker

struct AppStoreTests {
    @Test func uiTestsGetAnInMemoryStore() {
        #expect(AppStore.configuration(arguments: ["HealthTracker", "-ui-testing"]) == .inMemory)
    }

    @Test func defaultBuildUsesALocalStoreWithoutCloudKit() {
        // CI and unsigned builds compile without HEALTHTRACKER_CLOUDKIT, so
        // the app must never ask for a CloudKit-backed store.
        #if HEALTHTRACKER_CLOUDKIT
        let expected = StoreConfiguration.cloudKit(containerIdentifier: HealthStoreContainer.cloudKitContainerIdentifier)
        #else
        let expected = StoreConfiguration.local()
        #endif
        #expect(AppStore.configuration(arguments: ["HealthTracker"]) == expected)
    }
}

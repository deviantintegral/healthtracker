import HealthStore
import Testing
@testable import HealthTracker

struct AppStoreTests {
    @Test func uiTestsGetAnInMemoryStore() {
        #expect(AppStore.configuration(arguments: ["HealthTracker", "-ui-testing"]) == .inMemory)
    }

    @Test func storeFollowsTheICloudBuildFlag() {
        // Unsigned and CI builds have the flag off and must never ask for a
        // CloudKit-backed store; builds with it on must.
        let expected: StoreConfiguration = AppStore.isCloudKitBuild
            ? .cloudKit(containerIdentifier: HealthStoreContainer.cloudKitContainerIdentifier)
            : .local()
        #expect(AppStore.configuration(arguments: ["HealthTracker"]) == expected)
    }
}

import Foundation
import HealthStore
import SwiftData

/// Chooses and builds the app's single model container.
enum AppStore {
    /// Launch argument UI tests pass to get a fresh in-memory store.
    static let uiTestingArgument = "-ui-testing"

    /// Whether this build was compiled with iCloud sync on
    /// (`HEALTHTRACKER_CLOUDKIT = YES`). Tests read this rather than their
    /// own compilation conditions, which come from a different target.
    static let isCloudKitBuild: Bool = {
        #if HEALTHTRACKER_CLOUDKIT
        true
        #else
        false
        #endif
    }()

    static func configuration(arguments: [String] = ProcessInfo.processInfo.arguments) -> StoreConfiguration {
        if arguments.contains(uiTestingArgument) {
            return .inMemory
        }
        return isCloudKitBuild
            ? .cloudKit(containerIdentifier: HealthStoreContainer.cloudKitContainerIdentifier)
            : .local()
    }

    static func makeContainer(_ configuration: StoreConfiguration = configuration()) -> ModelContainer {
        do {
            return try HealthStoreContainer.make(configuration)
        } catch {
            fatalError("Could not create the model container: \(error)")
        }
    }
}

import Foundation
import HealthStore
import SwiftData

/// Chooses and builds the app's single model container.
enum AppStore {
    /// Launch argument UI tests pass to get a fresh in-memory store.
    static let uiTestingArgument = "-ui-testing"

    static func configuration(arguments: [String] = ProcessInfo.processInfo.arguments) -> StoreConfiguration {
        if arguments.contains(uiTestingArgument) {
            return .inMemory
        }
        #if HEALTHTRACKER_CLOUDKIT
        return .cloudKit(containerIdentifier: HealthStoreContainer.cloudKitContainerIdentifier)
        #else
        return .local()
        #endif
    }

    static func makeContainer(_ configuration: StoreConfiguration = configuration()) -> ModelContainer {
        do {
            return try HealthStoreContainer.make(configuration)
        } catch {
            fatalError("Could not create the model container: \(error)")
        }
    }
}

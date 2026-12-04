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

    /// Launch argument UI tests add to start with `SampleData`.
    static let seedSampleDataArgument = "-seed-sample-data"

    /// Under `-ui-testing`: clears the UI-test backup folder and, with
    /// `-seed-sample-data`, fills the in-memory store with sample data.
    @MainActor
    static func prepareForUITesting(_ container: ModelContainer, arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(uiTestingArgument) else { return }
        BackupFiles.resetUITestFolder()
        if arguments.contains(seedSampleDataArgument) {
            SampleData.insert(into: container.mainContext)
        }
    }

    static func makeContainer(_ configuration: StoreConfiguration = configuration()) -> ModelContainer {
        do {
            return try HealthStoreContainer.make(configuration)
        } catch {
            fatalError("Could not create the model container: \(error)")
        }
    }
}

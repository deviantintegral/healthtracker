import Foundation
import HealthStore
import os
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

    #if DEBUG && HEALTHTRACKER_CLOUDKIT
    /// Launch argument that creates every record type and field in the
    /// CloudKit Development schema, to check in CloudKit Console before
    /// deploying to Production (`docs/testflight.md`). Ignored with
    /// `-ui-testing`.
    static let initializeCloudKitSchemaArgument = "-initialize-cloudkit-schema"

    /// Creates the Development schema if this launch asked for it. Call it
    /// before `makeContainer`. It blocks until CloudKit answers; a failure
    /// is logged and the app launches as usual.
    static func initializeCloudKitSchemaIfRequested(arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains(initializeCloudKitSchemaArgument), !arguments.contains(uiTestingArgument) else { return }
        let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "CloudKitSchema")
        logger.notice("Creating the CloudKit Development schema…")
        do {
            try HealthStoreContainer.initializeCloudKitSchema(containerIdentifier: HealthStoreContainer.cloudKitContainerIdentifier)
            logger.notice("Created the CloudKit Development schema")
        } catch {
            logger.error("Could not create the CloudKit Development schema: \(error, privacy: .public)")
        }
    }
    #endif

    static func makeContainer(_ configuration: StoreConfiguration = configuration()) -> ModelContainer {
        do {
            return try HealthStoreContainer.make(configuration)
        } catch {
            fatalError("Could not create the model container: \(error)")
        }
    }
}

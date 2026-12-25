import CloudKit
import HealthCore
import SwiftData
import Testing
@testable import HealthStore
@testable import HealthTracker

/// The app's side of Settings > iCloud Sync: copying CloudKit's errors and
/// noticing local saves. The rules are tested in HealthCore. Nothing touches
/// iCloud; real sync is checked by hand (docs/icloud-sync.md).
@MainActor
struct ICloudSyncMonitorTests {
    @Test func aPartialFailureKeepsItsCauseWithoutTheRecord() throws {
        let refused = NSError(domain: CKErrorDomain, code: CKError.permissionFailure.rawValue, userInfo: [
            NSLocalizedDescriptionKey: "Invalid bundle ID for container",
            "RequestUUID": "0F1E2D3C-0000-4000-8000-123456789ABC",
            "ContainerID": "iCloud.ca.furrypaws.healthtracker",
            NSUnderlyingErrorKey: NSError(domain: "CKInternalErrorDomain", code: 2007),
        ])
        let record = CKRecord.ID(recordName: "Porridge")
        let partial = NSError(domain: CKErrorDomain, code: CKError.partialFailure.rawValue, userInfo: [
            CKPartialErrorsByItemIDKey: [record: refused],
        ])

        let failure = ICloudSyncFailure(ICloudErrorFacts(partial), at: .now, appVersion: "1")

        #expect(failure.cause == .notAccepted)
        let error = try #require(failure.errors.first { $0.code == 10 })
        #expect(error.message == "Invalid bundle ID for container")
        #expect(error.requestID == "0F1E2D3C-0000-4000-8000-123456789ABC")
        #expect(error.container == "iCloud.ca.furrypaws.healthtracker")
        #expect(failure.errors.contains { $0.domain == "CKInternalErrorDomain" && $0.code == 2007 })
        let stored = String(decoding: try JSONEncoder().encode(failure), as: UTF8.self)
        #expect(!stored.contains("Porridge"))
    }

    /// Food is uploaded; the Health sync state never is.
    @Test func onlySavesOfSyncedDataWaitForAnUpload() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let context = ModelContext(container)
        func saveIsSynced() throws -> Bool {
            nonisolated(unsafe) var result = false
            let observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: context, queue: nil) {
                result = ICloudSyncMonitor.savedSyncedData($0.userInfo)
            }
            defer { NotificationCenter.default.removeObserver(observer) }
            try context.save()
            return result
        }

        context.insert(HealthSyncState())
        #expect(try !saveIsSynced())
        let food = Food(name: "Oats")
        context.insert(food)
        #expect(try saveIsSynced())
        food.name = "Porridge"
        #expect(try saveIsSynced())
        context.delete(food)
        #expect(try saveIsSynced())
    }

    @Test func theRecordStaysOnThisDevice() {
        #expect(PreferenceMirror.syncedPreferences[PreferenceKey.iCloudSync] == nil)
    }

    @Test func syncIsOffWithoutICloudAndScriptedInUITests() {
        if !AppStore.isCloudKitBuild {
            #expect(ICloudSyncMonitor.make(arguments: ["HealthTracker"]).status == .off)
        }
        let uiTest = [AppStore.uiTestingArgument, "YES"]
        #expect(ICloudSyncMonitor.make(arguments: uiTest).status == .off)
        let full = ICloudSyncMonitor.make(arguments: uiTest + [ICloudSyncMonitor.scriptArgument, "storage-full"])
        #expect(full.status == .problem(.iCloudFull))
        #expect(full.lastUpload != nil)
        #expect(full.details.contains("CKErrorDomain 25: Quota exceeded"))
    }
}

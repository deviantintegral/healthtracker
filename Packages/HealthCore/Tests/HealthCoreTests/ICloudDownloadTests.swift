import Foundation
import Testing
@testable import HealthCore

struct ICloudDownloadTests {
    private var download = ICloudDownload(settleTime: 10, fallbackSettleTime: 120)
    private let here = ["CD_WeightEntry": 0, "CD_UserProfile": 0]

    @Test mutating func oneEarlyRecordDoesNotEndTheCheck() {
        download.deviceHolds(here, at: 0)
        download.iCloudHolds(["CD_WeightEntry": 40, "CD_UserProfile": 1], at: 1)
        // One old weight, then a gap of minutes with an import that ended.
        let first = UUID()
        download.importStarted(first, at: 2)
        download.deviceHolds(["CD_WeightEntry": 1, "CD_UserProfile": 0], at: 3)
        download.importEnded(first, succeeded: true, at: 3)
        download.iCloudHolds(["CD_WeightEntry": 40, "CD_UserProfile": 1], at: 300)
        #expect(!download.isFinished(at: 300))

        download.deviceHolds(["CD_WeightEntry": 40, "CD_UserProfile": 1], at: 301)
        #expect(!download.isFinished(at: 301))
        // Time alone isn't enough: iCloud must still say the same.
        #expect(!download.isFinished(at: 900))
        download.iCloudHolds(["CD_WeightEntry": 40, "CD_UserProfile": 1], at: 311)
        #expect(download.isFinished(at: 311))
    }

    @Test mutating func anotherDeviceStillUploadingKeepsItWaiting() {
        download.deviceHolds(["CD_WeightEntry": 1, "CD_UserProfile": 0], at: 0)
        download.iCloudHolds(["CD_WeightEntry": 1], at: 1)
        download.iCloudHolds(["CD_WeightEntry": 1, "CD_UserProfile": 1], at: 9)
        #expect(!download.isFinished(at: 30))
        download.deviceHolds(["CD_WeightEntry": 1, "CD_UserProfile": 1], at: 31)
        download.iCloudHolds(["CD_WeightEntry": 1, "CD_UserProfile": 1], at: 41)
        #expect(download.isFinished(at: 41))
    }

    @Test mutating func whatTheWelcomeWroteIsNotTakenForWhatIsMissing() {
        let cloud = ["CD_WeightEntry": 1, "CD_UserProfile": 1]
        download.iCloudHolds(cloud, at: 0)
        download.setupBegan()
        download.deviceHolds(cloud, own: ["CD_UserProfile": 1], at: 1)
        download.iCloudHolds(cloud, at: 20)
        #expect(!download.isFinished(at: 20))
        // The welcome's profile reached iCloud, then the other one arrived.
        let both = ["CD_WeightEntry": 1, "CD_UserProfile": 2]
        download.iCloudHolds(both, at: 25)
        download.deviceHolds(both, own: ["CD_UserProfile": 1], at: 30)
        download.iCloudHolds(both, at: 40)
        #expect(download.isFinished(at: 40))
    }

    @Test mutating func anEmptyICloudIsKnownAtOnce() {
        download.deviceHolds(here, at: 0)
        #expect(!download.isFinished(at: 10_000), "No answer isn't an empty iCloud")
        download.iCloudHolds([:], at: 1)
        #expect(download.isFinished(at: 1))
    }

    @Test mutating func typesFromANewerVersionAreNotWaitedFor() {
        download.deviceHolds(["CD_WeightEntry": 2], at: 0)
        download.iCloudHolds(["CD_WeightEntry": 2, "CD_Sleep": 9, "CDMR": 3], at: 0)
        download.iCloudHolds(["CD_WeightEntry": 2, "CD_Sleep": 9, "CDMR": 3], at: 10)
        #expect(download.isFinished(at: 10))
    }

    @Test mutating func withoutAListTheImportsDecideAfterALongQuiet() {
        download.deviceHolds(["CD_WeightEntry": 1], at: 0)
        download.iCloudRefused(at: 0)
        #expect(!download.isFinished(at: 1_000), "No import has succeeded")
        let (failed, slow, swapped) = (UUID(), UUID(), UUID())
        download.importEnded(failed, succeeded: false, at: 1)
        #expect(!download.isFinished(at: 1_000))
        download.importStarted(slow, at: 2)
        // Handled out of order.
        download.importEnded(swapped, succeeded: true, at: 3)
        download.importStarted(swapped, at: 3)
        #expect(!download.isFinished(at: 1_000), "One is still running")
        download.importEnded(slow, succeeded: true, at: 1_000)
        #expect(!download.isFinished(at: 1_119))
        #expect(download.isFinished(at: 1_120))
        // Coming back to the foreground starts the quiet again.
        download.resumed(at: 1_120)
        #expect(!download.isFinished(at: 1_121))
    }

    @Test func theInventoryFollowsChangesAndDeletions() {
        var inventory = ICloudInventory()
        inventory.apply(changed: [("a", "CD_Food"), ("b", "CD_Food"), ("c", "CD_Meal")], deleted: [])
        inventory.apply(changed: [("a", "CD_Food"), ("d", "CD_Meal")], deleted: ["b", "unknown"])
        #expect(inventory.counts == ["CD_Food": 1, "CD_Meal": 2])
    }

    @Test func theNoteSaysOfflineFirstAndSlowAfterAMinute() {
        #expect(ICloudCheckNote.note(isOffline: false, waited: 59) == nil)
        #expect(ICloudCheckNote.note(isOffline: false, waited: 60) == .slow)
        #expect(ICloudCheckNote.note(isOffline: true, waited: 0) == .offline)
        #expect(ICloudDownload.askInterval(at: 59) < ICloudDownload.askInterval(at: 60))
    }
}

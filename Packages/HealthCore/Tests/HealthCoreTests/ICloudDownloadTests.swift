import Foundation
import Testing
@testable import HealthCore

struct ICloudDownloadTests {
    private var download = ICloudDownload(settleTime: 10, stallTime: 600)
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
        #expect(!download.isFinished)

        download.deviceHolds(["CD_WeightEntry": 40, "CD_UserProfile": 1], at: 301)
        // Time alone isn't enough: iCloud must still say the same.
        #expect(!download.isFinished)
        download.iCloudHolds(["CD_WeightEntry": 40, "CD_UserProfile": 1], at: 311)
        #expect(download.isFinished)
    }

    @Test mutating func anotherDeviceStillUploadingKeepsItWaiting() {
        download.deviceHolds(["CD_WeightEntry": 1, "CD_UserProfile": 0], at: 0)
        download.iCloudHolds(["CD_WeightEntry": 1], at: 1)
        download.iCloudHolds(["CD_WeightEntry": 1, "CD_UserProfile": 1], at: 9)
        #expect(!download.isFinished)
        download.deviceHolds(["CD_WeightEntry": 1, "CD_UserProfile": 1], at: 31)
        download.iCloudHolds(["CD_WeightEntry": 1, "CD_UserProfile": 1], at: 41)
        #expect(download.isFinished)
    }

    @Test mutating func whatTheWelcomeWroteIsNotTakenForWhatIsMissing() {
        let cloud = ["CD_WeightEntry": 1, "CD_UserProfile": 1]
        download.iCloudHolds(cloud, at: 0)
        download.setupBegan()
        download.deviceHolds(cloud, own: ["CD_UserProfile": 1], at: 1)
        download.iCloudHolds(cloud, at: 20)
        #expect(!download.isFinished)
        // The welcome's profile reached iCloud, then the other one arrived.
        let both = ["CD_WeightEntry": 1, "CD_UserProfile": 2]
        download.iCloudHolds(both, at: 25)
        download.deviceHolds(both, own: ["CD_UserProfile": 1], at: 30)
        download.iCloudHolds(both, at: 40)
        #expect(download.isFinished)
    }

    @Test mutating func anEmptyICloudIsKnownAtOnce() {
        download.deviceHolds(here, at: 0)
        #expect(!download.isFinished, "No answer isn't an empty iCloud")
        download.iCloudHolds([:], at: 1)
        #expect(download.isFinished)
    }

    @Test mutating func typesFromANewerVersionAreNotWaitedFor() {
        download.deviceHolds(["CD_WeightEntry": 2], at: 0)
        download.iCloudHolds(["CD_WeightEntry": 2, "CD_Sleep": 9, "CDMR": 3], at: 0)
        download.iCloudHolds(["CD_WeightEntry": 2, "CD_Sleep": 9, "CDMR": 3], at: 10)
        #expect(download.isFinished)
    }

    @Test mutating func aRecordThatNeverImportsDoesNotHoldItForEver() {
        let cloud = ["CD_WeightEntry": 40, "CD_UserProfile": 1]
        download.iCloudHolds(cloud, at: 0)
        download.importEnded(UUID(), succeeded: true, at: 20)
        download.deviceHolds(["CD_WeightEntry": 39, "CD_UserProfile": 1], at: 20)
        // The gap of minutes the owner saw isn't the end.
        download.iCloudHolds(cloud, at: 619)
        #expect(!download.hasStalled)
        download.iCloudHolds(cloud, at: 620)
        #expect(download.hasStalled)
        #expect(!download.isFinished)
        // Anything arriving starts the wait again.
        download.deviceHolds(cloud, at: 621)
        #expect(!download.hasStalled)
    }

    @Test mutating func aStallNeedsAWorkingImportAndNoneRunning() {
        let cloud = ["CD_WeightEntry": 40]
        download.deviceHolds(["CD_WeightEntry": 1], at: 0)
        download.iCloudHolds(cloud, at: 5_000)
        #expect(!download.hasStalled, "No import has succeeded")
        download.importEnded(UUID(), succeeded: false, at: 5_000)
        download.iCloudHolds(cloud, at: 10_000)
        #expect(!download.hasStalled)
        let (slow, swapped) = (UUID(), UUID())
        download.importStarted(slow, at: 10_000)
        // Handled out of order.
        download.importEnded(swapped, succeeded: true, at: 10_000)
        download.importStarted(swapped, at: 10_000)
        download.iCloudHolds(cloud, at: 20_000)
        #expect(!download.hasStalled, "One is still running")
        // Its end was lost while the app was suspended.
        download.resumed(at: 20_000)
        download.iCloudHolds(cloud, at: 20_599)
        #expect(!download.hasStalled)
        download.iCloudHolds(cloud, at: 20_600)
        #expect(download.hasStalled)
    }

    @Test mutating func timeOfflineIsNotAStall() {
        download.deviceHolds(["CD_WeightEntry": 1], at: 0)
        download.iCloudHolds(["CD_WeightEntry": 40], at: 1)
        download.importEnded(UUID(), succeeded: true, at: 2)
        // No answers for an hour, then one that finds more to come.
        download.iCloudHolds(["CD_WeightEntry": 41], at: 3_600)
        #expect(!download.hasStalled)
    }

    @Test mutating func withoutAListOnlyAStallEndsIt() {
        download.deviceHolds(["CD_WeightEntry": 1], at: 0)
        download.importEnded(UUID(), succeeded: true, at: 0)
        download.iCloudRefused(at: 0)
        download.iCloudRefused(at: 599)
        #expect(!download.hasStalled)
        download.iCloudRefused(at: 600)
        #expect(download.hasStalled)
        #expect(!download.isFinished)
    }

    @Test func theInventoryFollowsChangesAndDeletions() {
        var inventory = ICloudInventory()
        inventory.apply(changed: [("a", "CD_Food"), ("b", "CD_Food"), ("c", "CD_Meal")], deleted: [])
        inventory.apply(changed: [("a", "CD_Food"), ("d", "CD_Meal")], deleted: ["b", "unknown"])
        #expect(inventory.counts == ["CD_Food": 1, "CD_Meal": 2])
    }

    @Test func theNoteSaysAMinuteThenSlowAndOfflineWins() {
        #expect(ICloudCheckNote.note(isOffline: false, waited: 0) == .firstMinute)
        #expect(ICloudCheckNote.note(isOffline: false, waited: 59) == .firstMinute)
        #expect(ICloudCheckNote.note(isOffline: false, waited: 60) == .slow)
        #expect(ICloudCheckNote.note(isOffline: true, waited: 0) == .offline)
        #expect(ICloudCheckNote.note(isOffline: true, waited: 60) == .offline)
        #expect(ICloudDownload.askInterval(at: 59) < ICloudDownload.askInterval(at: 60))
    }
}

import Foundation
@testable import HealthCore
import Testing

private let start = Date(timeIntervalSince1970: 1_797_000_000)
private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }
private func cloudKit(_ code: Int, message: String? = nil, partial: [ICloudErrorFacts] = [], underlying: [ICloudErrorFacts] = []) -> ICloudErrorFacts {
    ICloudErrorFacts(domain: "CKErrorDomain", code: code, message: message, partialErrors: partial, underlying: underlying)
}

private func cause(_ error: ICloudErrorFacts?) -> ICloudSyncFailure.Cause {
    ICloudSyncFailure(error, at: start, appVersion: "1").cause
}

struct ICloudSyncTrackerTests {
    private var tracker = ICloudSyncTracker(appVersion: "0.3.0 (1)", now: start)

    init() { tracker.accountDidChange(to: .available) }

    private mutating func finish(
        _ kind: ICloudSyncEvent.Kind, from: TimeInterval, to: TimeInterval, error: ICloudErrorFacts? = nil
    ) {
        tracker.handle(ICloudSyncEvent(id: UUID(), kind: kind, start: at(from), end: at(to), succeeded: error == nil, error: error))
    }

    private mutating func syncOnce() {
        finish(.setup, from: 0, to: 1)
        finish(.download, from: 1, to: 2)
        finish(.upload, from: 2, to: 3)
    }

    @Test mutating func aFirstSyncIsCompletedOnlyOnceBothWaysFinished() {
        #expect(tracker.status == .waitingForFirstSync(downloaded: false, uploaded: false))
        finish(.setup, from: 0, to: 1)
        #expect(tracker.status == .waitingForFirstSync(downloaded: false, uploaded: false))
        finish(.download, from: 1, to: 2)
        #expect(tracker.status == .waitingForFirstSync(downloaded: true, uploaded: false))
        finish(.upload, from: 2, to: 3)
        #expect(tracker.status == .completed)
        #expect(tracker.record.download.lastSuccess == at(2))
        #expect(tracker.record.upload.lastSuccess == at(3))
    }

    @Test mutating func syncingLastsUntilEveryOverlappingEventEnds() {
        syncOnce()
        let (first, second) = (UUID(), UUID())
        tracker.handle(ICloudSyncEvent(id: first, kind: .download, start: at(10)))
        tracker.handle(ICloudSyncEvent(id: second, kind: .upload, start: at(11)))
        #expect(tracker.status == .syncing(isFirst: false))
        tracker.handle(ICloudSyncEvent(id: first, kind: .download, start: at(10), end: at(12), succeeded: true))
        #expect(tracker.status == .syncing(isFirst: false))
        tracker.handle(ICloudSyncEvent(id: second, kind: .upload, start: at(11), end: at(13), succeeded: true))
        #expect(tracker.status == .completed)
    }

    @Test mutating func aStartHandledAfterItsEndDoesNotCountAsRunning() {
        syncOnce()
        let id = UUID()
        tracker.handle(ICloudSyncEvent(id: id, kind: .upload, start: at(10), end: at(11), succeeded: true))
        tracker.handle(ICloudSyncEvent(id: id, kind: .upload, start: at(10)))
        #expect(tracker.status == .completed)
    }

    @Test mutating func aProblemClearsOnlyWhenTheSameKindSucceedsLater() {
        syncOnce()
        finish(.upload, from: 10, to: 20, error: cloudKit(25))
        #expect(tracker.status == .problem(.iCloudFull))
        finish(.download, from: 21, to: 22)
        #expect(tracker.status == .problem(.iCloudFull))
        // Ended before the failure, but was handled after it.
        finish(.upload, from: 12, to: 15)
        #expect(tracker.status == .problem(.iCloudFull))
        // A retry doesn't hide it.
        let retry = UUID()
        tracker.handle(ICloudSyncEvent(id: retry, kind: .upload, start: at(30)))
        #expect(tracker.status == .problem(.iCloudFull))
        tracker.handle(ICloudSyncEvent(id: retry, kind: .upload, start: at(30), end: at(31), succeeded: true))
        #expect(tracker.status == .completed)
        // An older failure handled late says nothing new.
        finish(.upload, from: 24, to: 25, error: cloudKit(25))
        #expect(tracker.status == .completed)
    }

    @Test mutating func aSetupProblemShowsWhateverFollowsIt() {
        finish(.setup, from: 0, to: 1, error: cloudKit(2, partial: [cloudKit(10)]))
        finish(.upload, from: 1, to: 2, error: ICloudErrorFacts(domain: "NSCocoaErrorDomain", code: 134406))
        #expect(tracker.status == .problem(.notAccepted))
        finish(.setup, from: 5, to: 6)
        #expect(tracker.status == .waiting)
    }

    @Test mutating func whatICloudRetriesIsNotAProblem() {
        syncOnce()
        finish(.upload, from: 10, to: 11, error: cloudKit(3))
        #expect(tracker.status == .offline)
        finish(.upload, from: 12, to: 13, error: cloudKit(6))
        #expect(tracker.status == .waiting)
        finish(.upload, from: 14, to: 15)
        #expect(tracker.status == .completed)
    }

    @Test mutating func aChangeWaitsForAnUploadThatBeganAfterIt() {
        syncOnce()
        let running = UUID()
        tracker.handle(ICloudSyncEvent(id: running, kind: .upload, start: at(10)))
        tracker.dataDidChange(at: at(15))
        tracker.handle(ICloudSyncEvent(id: running, kind: .upload, start: at(10), end: at(20), succeeded: true))
        #expect(tracker.status == .waiting)
        // Still so after a relaunch.
        tracker = ICloudSyncTracker(record: tracker.record, appVersion: "0.3.0 (1)", now: at(30))
        finish(.download, from: 31, to: 32)
        #expect(tracker.status == .waiting)
        finish(.upload, from: 32, to: 33)
        #expect(tracker.status == .completed)
    }

    @Test mutating func aRelaunchKeepsTimesAndProblemsButNotCompleted() throws {
        syncOnce()
        finish(.upload, from: 10, to: 11, error: cloudKit(25))
        let stored = try JSONDecoder().decode(ICloudSyncRecord.self, from: JSONEncoder().encode(tracker.record))
        #expect(stored == tracker.record)
        tracker = ICloudSyncTracker(record: stored, appVersion: "0.3.0 (1)", now: at(100))
        #expect(tracker.status == .problem(.iCloudFull))
        #expect(tracker.record.upload.lastSuccess == at(3))
        finish(.upload, from: 101, to: 102)
        #expect(tracker.status == .waiting)
        finish(.download, from: 102, to: 103)
        #expect(tracker.status == .completed)
    }

    @Test mutating func aFailureDatedInTheFutureCanStillClear() {
        finish(.upload, from: 9000, to: 9001, error: cloudKit(25))
        tracker = ICloudSyncTracker(record: tracker.record, appVersion: "0.3.0 (1)", now: at(100))
        finish(.upload, from: 101, to: 102)
        #expect(tracker.record.upload.failure == nil)
    }

    @Test mutating func theAccountDecidesFirst() {
        syncOnce()
        finish(.setup, from: 10, to: 11, error: ICloudErrorFacts(domain: "NSCocoaErrorDomain", code: 134400))
        #expect(tracker.status == .waiting)
        tracker.accountDidChange(to: .unknown)
        #expect(tracker.status == .notSignedIn)
        tracker.accountDidChange(to: .restricted)
        #expect(tracker.status == .restricted)
        tracker.accountDidChange(to: .needsAttention)
        #expect(tracker.status == .accountNeedsAttention)
        tracker.accountDidChange(to: .notSignedIn)
        #expect(tracker.status == .notSignedIn)
        // Signed in again: nothing has come from that account yet.
        tracker.accountDidChange(to: .available)
        finish(.setup, from: 20, to: 21)
        #expect(tracker.status == .waiting)
        finish(.download, from: 21, to: 22)
        #expect(tracker.status == .completed)
    }
}

struct ICloudSyncFailureTests {
    @Test func partialFailuresShowTheirCause() {
        #expect(cause(cloudKit(2, partial: [cloudKit(22), cloudKit(25), cloudKit(22)])) == .iCloudFull)
        #expect(cause(cloudKit(2, partial: [cloudKit(22), cloudKit(23)])) == .retrying)
        #expect(cause(cloudKit(2, partial: [cloudKit(22), cloudKit(12)])) == .other)
        #expect(cause(cloudKit(2, underlying: [ICloudErrorFacts(domain: "CKInternalErrorDomain", code: 1011)])) == .other)
        #expect(cause(cloudKit(2)) == .other)
        #expect(cause(nil) == .other)
    }

    @Test(arguments: [
        (3, ICloudSyncFailure.Cause.offline), (4, .retrying), (6, .retrying), (7, .retrying), (20, .retrying),
        (9, .account), (36, .account), (5, .notAccepted), (8, .notAccepted), (10, .notAccepted), (18, .updateNeeded),
        (25, .iCloudFull), (32, .accountRestricted), (1, .other), (12, .other), (15, .other),
    ])
    func cloudKitCodes(code: Int, expected: ICloudSyncFailure.Cause) {
        #expect(cause(cloudKit(code)) == expected)
    }

    @Test(arguments: [
        ("NSCocoaErrorDomain", 134400, ICloudSyncFailure.Cause.account), ("NSCocoaErrorDomain", 134419, .retrying),
        ("NSCocoaErrorDomain", 134417, .retrying), ("NSCocoaErrorDomain", 134406, .retrying),
        ("NSCocoaErrorDomain", 134421, .other), ("NSCocoaErrorDomain", 640, .deviceFull),
        ("NSURLErrorDomain", -1009, .offline), ("NSURLErrorDomain", -1001, .retrying),
        ("NSPOSIXErrorDomain", 28, .deviceFull), ("Something", 1, .other),
    ])
    func otherDomains(domain: String, code: Int, expected: ICloudSyncFailure.Cause) {
        #expect(cause(ICloudErrorFacts(domain: domain, code: code)) == expected)
    }

    /// Core Data sometimes gives the CloudKit error only as text.
    @Test func theCauseIsReadFromThePrintoutWhenNothingElseHasIt() {
        let printout = """
        <CKError 0x600: "Partial Failure" (2/1011); "Couldn't send some records"; partial errors: { \
        com.apple.coredata.cloudkit.zone:__defaultOwner__ = <CKError 0x601: "Permission Failure" (10/2007); \
        server message = "Invalid bundle ID for container"; op = 1A2B; uuid = 0F1E2D3C-0000-4000-8000-123456789ABC; \
        container ID = "iCloud.ca.furrypaws.healthtracker"> }>
        """
        let failure = ICloudSyncFailure(
            ICloudErrorFacts(domain: "CKErrorDomain", code: 2, printout: printout), at: start, appVersion: "1"
        )
        #expect(failure.cause == .notAccepted)
        let refused = failure.errors.first { $0.code == 10 }
        #expect(refused?.message == "Invalid bundle ID for container")
        #expect(refused?.requestID == "0F1E2D3C-0000-4000-8000-123456789ABC")
        #expect(refused?.container == "iCloud.ca.furrypaws.healthtracker")
        #expect(failure.errors.contains { $0.domain == "CKInternalErrorDomain" && $0.code == 2007 })

        let aborted = ICloudErrorFacts(
            domain: "NSCocoaErrorDomain", code: 134406,
            printout: #"was aborted … due to error: <CKError 0x2: "Network Unavailable" (3/NSURLErrorDomain:-1009); "No internet">"#
        )
        #expect(cause(aborted) == .offline)
    }

    @Test func sameErrorsAreCountedAndTheCauseIsNeverDropped() {
        let many = (100..<140).map { ICloudErrorFacts(domain: "CKErrorDomain", code: $0) }
        let failure = ICloudSyncFailure(
            cloudKit(2, partial: many + Array(repeating: cloudKit(22), count: 5) + [cloudKit(25), cloudKit(25)]), at: start, appVersion: "1"
        )
        #expect(failure.errors.count == 12)
        #expect(failure.errors[1].code == 25)
        #expect(failure.errors[1].count == 2)
    }

    @Test(arguments: [
        ("Cannot create new type CD_Food in production schema", "Cannot create new type CD_Food in production schema"),
        ("Field 'CD_name' has a value of \"Oats\", not 'Steel-cut oats'", "Field 'CD_name' has a value of …, not …"),
        ("Couldn't save “Peanut butter” for sam@example.com", "Couldn't save … for …"),
        ("Error saving record <CKRecordID: 0x1; recordName=ABC, zone=<CKRecordZoneID: 0x2>> to server: 71.8 kg", "Error saving record … to server: … kg"),
        ("No file at /Users/sam/Library/default.store for _0123456789abcdef0123456789abcdef", "No file at … for …"),
        ("recordName=Breakfast failed, 260 left", "… failed, … left"),
        ("Unclosed <CKRecord name = Oats", "Unclosed …"),
        ("Unclosed \"Oats and milk", "Unclosed …"),
        ("12", nil),
    ] as [(String, String?)])
    func messagesKeepNothingPrivate(message: String, expected: String?) {
        #expect(ICloudErrorPrivacy.message(message, domain: "CKErrorDomain", code: 1) == expected)
    }

    @Test func otherErrorsKeepOnlyTheirCode() {
        #expect(ICloudErrorPrivacy.message("Oats is too long", domain: "NSCocoaErrorDomain", code: 1660) == nil)
        #expect(ICloudErrorPrivacy.domain("Oats and milk") == "Unknown domain")
        #expect(ICloudErrorPrivacy.requestID("Oats") == nil)
        #expect(ICloudErrorPrivacy.container("Oats") == nil)
    }
}

struct ICloudSyncTextTests {
    @Test func theDetailsSayWhatIsNeededToDiagnose() {
        var tracker = ICloudSyncTracker(appVersion: "0.2.0 (1)", now: start)
        tracker.accountDidChange(to: .available)
        let refused = ICloudErrorFacts(
            domain: "CKErrorDomain", code: 10, message: "Invalid bundle ID for container",
            requestID: "0F1E2D3C-0000-4000-8000-123456789ABC", container: "iCloud.ca.furrypaws.healthtracker",
            underlying: [ICloudErrorFacts(domain: "CKInternalErrorDomain", code: 2007)]
        )
        tracker.handle(ICloudSyncEvent(id: UUID(), kind: .download, start: at(0), end: at(1), succeeded: true))
        tracker.handle(ICloudSyncEvent(
            id: UUID(), kind: .setup, start: at(2), end: at(3), error: cloudKit(2, message: "Partial Failure", partial: [refused, refused])
        ))
        let text = ICloudSyncText.details(tracker, in: .init(
            appVersion: "0.3.0 (2)", bundleID: "ca.furrypaws.healthtracker.app", system: "iOS 27.1", container: "iCloud.ca.furrypaws.healthtracker"
        ))
        #expect(text == """
        HealthTracker iCloud sync details
        App: 0.3.0 (2)
        Bundle ID: ca.furrypaws.healthtracker.app
        System: iOS 27.1
        Container: iCloud.ca.furrypaws.healthtracker
        iCloud account: available
        Last upload: never
        Last download: \(at(1).formatted(.iso8601))

        Setup failed: \(at(3).formatted(.iso8601))
        App at the time: 0.2.0 (1)
        - CKErrorDomain 2: Partial Failure
        - CKErrorDomain 10: Invalid bundle ID for container (2 times)
          Request ID: 0F1E2D3C-0000-4000-8000-123456789ABC
          Container: iCloud.ca.furrypaws.healthtracker
        - CKInternalErrorDomain 2007 (2 times)
        """)
    }

    /// Apple reports nothing about other devices, so no state may suggest it.
    @Test func noStateMentionsOtherDevices() {
        let states: [ICloudSyncStatus] = [
            .off, .completed, .syncing(isFirst: true), .syncing(isFirst: false), .waiting, .offline, .notSignedIn, .restricted, .accountNeedsAttention,
            .waitingForFirstSync(downloaded: false, uploaded: false), .waitingForFirstSync(downloaded: true, uploaded: false),
            .waitingForFirstSync(downloaded: false, uploaded: true),
        ] + ICloudSyncFailure.Cause.allCases.map { .problem($0) }
        for state in states {
            let text = ICloudSyncText.title(state) + " " + ICloudSyncText.detail(state, on: .macOS)
            #expect(!text.localizedCaseInsensitiveContains("other device"))
            #expect(!text.localizedCaseInsensitiveContains("all your devices"))
            // Nor, as a first sync comes in parts, that everything is here.
            #expect(!text.localizedCaseInsensitiveContains("up to date"))
            #expect(!text.contains("'"))
        }
    }

    @Test func eachPlatformNamesItsOwnSettings() {
        #expect(ICloudSyncText.detail(.notSignedIn, on: .iOS).contains("in the Settings app"))
        #expect(ICloudSyncText.detail(.problem(.iCloudFull), on: .macOS).contains("in System Settings"))
    }
}

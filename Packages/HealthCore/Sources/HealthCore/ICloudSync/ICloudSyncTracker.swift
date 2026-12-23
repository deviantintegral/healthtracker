import Foundation

/// One setup, download or upload of this device's store, as Core Data reports
/// it: once when it starts and once when it ends.
public struct ICloudSyncEvent: Sendable {
    public enum Kind: String, Sendable, CaseIterable {
        /// Connecting the store to iCloud, at launch and after the account
        /// changes. Nothing syncs until it succeeds.
        case setup
        case upload
        case download
    }

    public var id: UUID
    public var kind: Kind
    public var start: Date
    /// `nil` until it ends.
    public var end: Date?
    public var succeeded: Bool
    public var error: ICloudErrorFacts?

    public init(id: UUID, kind: Kind, start: Date, end: Date? = nil, succeeded: Bool = false, error: ICloudErrorFacts? = nil) {
        self.id = id
        self.kind = kind
        self.start = start
        self.end = end
        self.succeeded = succeeded
        self.error = error
    }
}

/// The device's iCloud account, from CloudKit's account status.
public enum ICloudSyncAccount: String, Sendable {
    /// Not known yet, or iCloud couldn't say.
    case unknown
    case available
    /// Signed out, or iCloud is off for the app.
    case notSignedIn = "not signed in"
    /// Screen Time or a device profile doesn't allow it.
    case restricted
    /// Signed in, but the system wants the user to confirm the account.
    case needsAttention = "needs attention"
}

/// What Settings > Backup & Restore says about iCloud sync on this device.
/// It never describes other devices: Apple reports nothing about them.
public enum ICloudSyncStatus: Equatable, Sendable {
    /// This build has no iCloud.
    case off
    /// What this device started, it finished: it downloaded since the app
    /// started, it has uploaded, nothing failed since, and nothing changed
    /// here after the last upload began. It doesn't mean all data is here: a
    /// first sync can arrive in several downloads, minutes apart.
    case completed
    case syncing(isFirst: Bool)
    /// No upload, no download, or neither has ever finished here.
    case waitingForFirstSync(downloaded: Bool, uploaded: Bool)
    /// iCloud will go on by itself: it is busy, or has yet to send changes.
    case waiting
    case offline
    case notSignedIn
    case restricted
    case accountNeedsAttention
    case problem(ICloudSyncFailure.Cause)
}

/// What the device remembers between launches. The app keeps it in
/// `UserDefaults`: never synced, in a backup, or in the store.
public struct ICloudSyncRecord: Codable, Equatable, Sendable {
    /// What one kind of event last did.
    public struct Outcome: Codable, Equatable, Sendable {
        public var lastSuccess: Date?
        /// Set while no later event of this kind has succeeded.
        public var failure: ICloudSyncFailure?

        public init(lastSuccess: Date? = nil, failure: ICloudSyncFailure? = nil) {
            self.lastSuccess = lastSuccess
            self.failure = failure
        }
    }

    public var setup = Outcome()
    public var upload = Outcome()
    public var download = Outcome()
    /// When this device's data last changed, until an upload that began
    /// after that succeeds.
    public var unsentChange: Date?

    public init() {}

    subscript(kind: ICloudSyncEvent.Kind) -> Outcome {
        get {
            switch kind {
            case .setup: setup
            case .upload: upload
            case .download: download
            }
        }
        set {
            switch kind {
            case .setup: setup = newValue
            case .upload: upload = newValue
            case .download: download = newValue
            }
        }
    }

    /// Dates from the future (the clock was wrong and has been set back)
    /// count as now, or no later event could replace them.
    func clamped(to now: Date) -> ICloudSyncRecord {
        var record = self
        for kind in ICloudSyncEvent.Kind.allCases {
            record[kind].lastSuccess = record[kind].lastSuccess.map { min($0, now) }
            if let date = record[kind].failure?.date { record[kind].failure?.date = min(date, now) }
        }
        record.unsentChange = unsentChange.map { min($0, now) }
        return record
    }
}

/// Works out the sync status from events that may arrive in any order and
/// overlap.
public struct ICloudSyncTracker: Sendable {
    public private(set) var record: ICloudSyncRecord
    public private(set) var account: ICloudSyncAccount = .unknown

    private let appVersion: String
    private var running: Set<UUID> = []
    /// An event's end can be handled before its start, which must then not
    /// count as running.
    private var ended: Set<UUID> = []
    /// Whether a download succeeded since the app started, or since the
    /// account was last missing.
    private var hasDownloaded = false

    /// An upload that began this close before a change may still include it:
    /// the change is noticed just after it is saved. If it doesn't, another
    /// upload follows.
    private static let changeTolerance: TimeInterval = 1

    public init(record: ICloudSyncRecord = ICloudSyncRecord(), appVersion: String, now: Date = .now) {
        self.record = record.clamped(to: now)
        self.appVersion = appVersion
    }

    public mutating func handle(_ event: ICloudSyncEvent) {
        guard let end = event.end else {
            if !ended.contains(event.id) { running.insert(event.id) }
            return
        }
        running.remove(event.id)
        guard ended.insert(event.id).inserted else { return }

        var outcome = record[event.kind]
        if event.succeeded {
            outcome.lastSuccess = max(outcome.lastSuccess ?? end, end)
            if let failure = outcome.failure, failure.date <= end { outcome.failure = nil }
            if event.kind == .download { hasDownloaded = true }
            if event.kind == .upload, let change = record.unsentChange,
               change <= event.start.addingTimeInterval(Self.changeTolerance) {
                record.unsentChange = nil
            }
        } else if end > outcome.lastSuccess ?? .distantPast, end >= outcome.failure?.date ?? .distantPast {
            outcome.failure = ICloudSyncFailure(event.error, at: end, appVersion: appVersion)
        }
        record[event.kind] = outcome
    }

    public mutating func accountDidChange(to account: ICloudSyncAccount) {
        self.account = account
        // The next account's data hasn't been downloaded.
        if account == .notSignedIn || account == .restricted { hasDownloaded = false }
    }

    /// The user's data was saved on this device.
    public mutating func dataDidChange(at date: Date) {
        record.unsentChange = max(record.unsentChange ?? date, date)
    }

    /// Set up first: nothing else works until it does.
    private var failures: [ICloudSyncFailure] {
        [record.setup, record.upload, record.download].compactMap(\.failure)
    }

    public var status: ICloudSyncStatus {
        switch account {
        case .notSignedIn: return .notSignedIn
        case .restricted: return .restricted
        case .needsAttention: return .accountNeedsAttention
        case .unknown where failures.contains { $0.cause == .account }: return .notSignedIn
        case .unknown, .available: break
        }
        // Before syncing: a retry of what failed shouldn't hide the problem.
        if let problem = failures.map(\.cause).filter(\.isProblem).min(by: { $0.rank < $1.rank }) {
            return .problem(problem)
        }
        let (downloaded, uploaded) = (record.download.lastSuccess != nil, record.upload.lastSuccess != nil)
        if !running.isEmpty { return .syncing(isFirst: !downloaded || !uploaded) }
        if failures.contains(where: { $0.cause == .offline }) { return .offline }
        guard failures.isEmpty else { return .waiting }
        guard downloaded, uploaded else {
            return .waitingForFirstSync(downloaded: downloaded, uploaded: uploaded)
        }
        return hasDownloaded && record.unsentChange == nil ? .completed : .waiting
    }
}

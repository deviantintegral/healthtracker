import Foundation

// When a first launch may stop waiting for iCloud. Apple gives no "everything
// has arrived" signal, so this compares what iCloud holds with what this
// device has. The app only reports facts (`ICloudArrival`).

/// The names and types of the records iCloud holds, kept up to date from the
/// server's lists of changes. Never their values.
public struct ICloudInventory: Equatable, Sendable {
    private var types: [String: String] = [:]

    public init() {}

    /// Applies one page of changes: records added or edited, then deleted.
    public mutating func apply(changed: [(name: String, type: String)], deleted: [String]) {
        for record in changed { types[record.name] = record.type }
        for name in deleted { types[name] = nil }
    }

    /// How many records there are of each type.
    public var counts: [String: Int] {
        types.values.reduce(into: [:]) { $0[$1, default: 0] += 1 }
    }
}

/// Follows a first download from iCloud and says when it has finished.
///
/// Times are seconds the app has spent in the foreground: nothing downloads
/// while it is suspended.
public struct ICloudDownload: Equatable, Sendable {
    /// What iCloud said it holds.
    private enum Contents: Equatable {
        /// Nothing yet: offline, or still asking.
        case unanswered
        /// It won't say, so only `hasStalled` can end the wait.
        case refused
        case known([String: Int])
    }

    /// How long nothing may change, up to iCloud's latest answer, before what
    /// is here counts as everything. Another device may still be uploading.
    private let settleTime: TimeInterval
    /// How long nothing may change before what is missing counts as never
    /// coming. Far longer than the gaps of minutes seen between batches.
    private let stallTime: TimeInterval

    private var contents = Contents.unanswered
    private var stored: [String: Int] = [:]
    /// How many of `stored` the welcome wrote on this device.
    private var own: [String: Int] = [:]
    /// What iCloud held when the welcome opened, before this device could add
    /// to it.
    private var beforeSetup: [String: Int] = [:]
    private var lastAnswer: TimeInterval = 0
    private var lastChange: TimeInterval = 0
    private var runningImports: Set<UUID> = []
    /// Events can be handled out of order, so an import's end may come before
    /// its start, which must then not count as running.
    private var endedImports: Set<UUID> = []
    private var anImportSucceeded = false

    public init(settleTime: TimeInterval = 10, stallTime: TimeInterval = 600) {
        self.settleTime = settleTime
        self.stallTime = stallTime
    }

    /// iCloud listed its records: how many of each type.
    public mutating func iCloudHolds(_ counts: [String: Int], at time: TimeInterval) {
        lastAnswer = time
        guard contents != .known(counts) else { return }
        contents = .known(counts)
        lastChange = time
    }

    /// iCloud refused to list its records, for a reason that isn't the network.
    public mutating func iCloudRefused(at time: TimeInterval) {
        lastAnswer = time
        guard contents != .refused else { return }
        contents = .refused
        lastChange = time
    }

    /// How many records of each type this device has. A type it doesn't list
    /// comes from a newer version of the app, and is never waited for. `own`
    /// is how many of them the welcome wrote here, which mustn't pass for
    /// records still to come.
    public mutating func deviceHolds(_ counts: [String: Int], own: [String: Int] = [:], at time: TimeInterval) {
        self.own = own
        guard stored != counts else { return }
        stored = counts
        lastChange = time
    }

    /// The whole welcome opened, and may write records of its own.
    public mutating func setupBegan() {
        if case .known(let counts) = contents { beforeSetup = counts }
    }

    public mutating func importStarted(_ id: UUID, at time: TimeInterval) {
        guard !endedImports.contains(id) else { return }
        runningImports.insert(id)
        lastChange = time
    }

    public mutating func importEnded(_ id: UUID, succeeded: Bool, at time: TimeInterval) {
        runningImports.remove(id)
        endedImports.insert(id)
        if succeeded { anImportSucceeded = true }
        lastChange = time
    }

    /// The app came back to the foreground, which starts new imports. One cut
    /// off by the suspension may never report its end.
    public mutating func resumed(at time: TimeInterval) {
        runningImports = []
        lastChange = time
    }

    /// Whether everything in iCloud is here, or iCloud has nothing. Never
    /// true unless iCloud listed its records.
    public var isFinished: Bool {
        switch contents {
        case .unanswered, .refused:
            return false
        case .known(let counts):
            // Nothing here has been counted yet.
            guard !stored.isEmpty else { return counts.isEmpty }
            let expected = counts.filter { stored[$0.key] != nil && $0.value > 0 }
            if expected.isEmpty { return true }
            return expected.allSatisfy { type, count in
                let here = stored[type, default: 0]
                // The welcome's own records reach iCloud too, sooner or later,
                // so only what was there before it is told apart for certain.
                return here >= count && here - own[type, default: 0] >= min(count, beforeSetup[type, default: 0])
            }
                && lastAnswer - lastChange >= settleTime
        }
    }

    /// Whether the download seems over although not everything iCloud lists
    /// is here, or iCloud won't list it. A record that can't be decrypted or
    /// imported would otherwise hold the check open for ever. Imports work,
    /// none is running, and nothing has changed for a long time during which
    /// iCloud kept answering, so time offline doesn't count.
    public var hasStalled: Bool {
        anImportSucceeded && runningImports.isEmpty && lastAnswer - lastChange >= stallTime
    }

    /// How long to wait before asking iCloud again: often at first, then less
    /// so while a long history downloads.
    public static func askInterval(at time: TimeInterval) -> TimeInterval {
        time < 60 ? 5 : 15
    }
}

/// The line under "Syncing with iCloud…". The app owns the words.
public enum ICloudCheckNote: Equatable, Sendable {
    /// The check has just started: it can take a minute.
    case firstMinute
    /// This device has no network connection.
    case offline
    /// A first sync can take a while.
    case slow

    /// How long the check runs before it says it's slow.
    static let slowAfter: TimeInterval = 60

    public static func note(isOffline: Bool, waited: TimeInterval) -> ICloudCheckNote {
        if isOffline { return .offline }
        return waited >= slowAfter ? .slow : .firstMinute
    }
}

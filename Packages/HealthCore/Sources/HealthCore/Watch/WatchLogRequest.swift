import Foundation

/// A log the watch asks the iPhone to make: a food from the snapshot's
/// list, quick calories, a weight, or a new value for the snapshot's latest
/// weight. The iPhone writes it to its own store, so Health sync, undo
/// history and backups see it like any other entry.
public struct WatchLogRequest: Codable, Hashable, Sendable {
    /// Version 2 added the `quickCalories` payload. Nothing else changed,
    /// so a version 1 request reads as it is.
    public static let currentFormatVersion = 2
    /// The versions `decode` reads. The watch app updates after the iPhone
    /// app, and a request can wait in WatchConnectivity's queue across an
    /// update, so the iPhone still applies the versions before its own.
    public static let supportedFormatVersions = 1...currentFormatVersion

    public enum Payload: Codable, Hashable, Sendable {
        /// A food by the snapshot's identifier, and the amount to log.
        case food(id: String, amount: EntryAmount)
        /// A weight, always in kilograms.
        case weight(kilograms: Double)
        /// A new value for a weight entered in HealthTracker, by the
        /// snapshot's identifier (`WatchSnapshot.LatestWeight.id`), always
        /// in kilograms. Only the value changes; its time and note stay.
        case updateWeight(id: String, kilograms: Double)
        /// Takes back a food or quick calories log, by the ID of the
        /// request that made it.
        case undoFood(requestID: UUID)
        /// Quick calories: energy with no food, as the iPhone's Quick
        /// Calories form logs it. Since format version 2.
        case quickCalories(QuickCalories)

        /// Whether this takes back an earlier log.
        public var isUndo: Bool {
            if case .undoFood = self { true } else { false }
        }
    }

    public var formatVersion: Int
    /// Lets the iPhone ignore a request it already applied.
    public var id: UUID
    /// When the user tapped. The entry is logged at this time, so a request
    /// that arrives late still lands in the right meal and day.
    public var tappedAt: Date
    public var payload: Payload

    public init(id: UUID = UUID(), tappedAt: Date, payload: Payload) {
        formatVersion = Self.currentFormatVersion
        self.id = id
        self.tappedAt = tappedAt
        self.payload = payload
    }

    public func encoded() throws -> Data {
        try WatchCoding.encoder.encode(self)
    }

    /// Decodes a request of any supported format version, rejecting
    /// others (a newer one comes from a newer watch app).
    public static func decode(_ data: Data) throws -> WatchLogRequest {
        try WatchCoding.checkVersion(of: data, supported: supportedFormatVersions)
        return try WatchCoding.decoder.decode(WatchLogRequest.self, from: data)
    }

    /// Why the request can't be applied as it stands, or `nil` if it can
    /// (whether the food still exists is the store's call).
    public var validationFailure: WatchLogFailure? {
        switch payload {
        case .food, .undoFood: nil
        case .weight(let kilograms), .updateWeight(_, let kilograms): WatchWeightPicker.acceptsKilograms(kilograms) ? nil : .weightOutOfRange
        case .quickCalories(let value): value.isValid ? nil : .quickCaloriesOutOfRange
        }
    }
}

/// Why the iPhone didn't log a request.
public enum WatchLogFailure: String, Codable, Hashable, Sendable {
    /// The food was deleted on the iPhone.
    case foodNotFound
    /// The amount no longer fits the food's label.
    case amountDoesNotFit
    case weightOutOfRange
    /// The weight to change was deleted on the iPhone.
    case weightNotFound
    /// The weight to change is from Apple Health, so it's read-only.
    case weightNotEditable
    /// The watch and iPhone apps are different versions.
    case unsupportedVersion
    /// The iPhone couldn't read or save the request.
    case notSaved
    /// The log to undo is older than the iPhone remembers.
    case undoNotFound
    /// The quick calories fail `QuickCalories.isValid`.
    case quickCaloriesOutOfRange

    /// What the watch shows.
    public var message: String {
        switch self {
        case .foodNotFound: "This food was deleted on your iPhone."
        case .amountDoesNotFit: "This amount no longer fits the food. Log it on your iPhone."
        case .weightOutOfRange: "That weight is out of range."
        case .weightNotFound: "This weight was deleted on your iPhone."
        case .weightNotEditable: "Weights from Apple Health can’t be changed here."
        case .unsupportedVersion: "Update HealthTracker on your iPhone and watch."
        case .notSaved: "Couldn’t log this. Try again on your iPhone."
        case .undoNotFound: "Couldn’t undo this. Delete it on your iPhone."
        case .quickCaloriesOutOfRange: "That energy is out of range."
        }
    }

    /// What the watch shows for a failure of a request that was (or wasn't)
    /// an undo. An undo never says "Couldn't log this": any failure of one
    /// gives the undo message.
    public func message(forUndo isUndo: Bool) -> String {
        isUndo ? Self.undoNotFound.message : message
    }
}

/// The iPhone's answer to a request.
public struct WatchLogReply: Codable, Hashable, Sendable {
    public var requestID: UUID?
    /// `nil` when the request was logged (now or before).
    public var failure: WatchLogFailure?

    public init(requestID: UUID?, failure: WatchLogFailure?) {
        self.requestID = requestID
        self.failure = failure
    }

    public func encoded() throws -> Data {
        try WatchCoding.encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> WatchLogReply {
        try WatchCoding.decoder.decode(WatchLogReply.self, from: data)
    }
}

/// What the iPhone did with recent requests: the IDs it applied, so a
/// request sent again (a retried message, or a queued copy of one that got
/// through) logs once, and the latest outcomes, which go out in the
/// snapshot so the watch learns what happened to a queued request.
public struct WatchRequestLedger: Codable, Hashable, Sendable {
    public static let capacity = 100
    /// How many outcomes the snapshot carries.
    public static let outcomeCapacity = 20

    /// The entries a logged food or quick calories request created, by
    /// their `syncID`, so the request's undo can find them.
    public struct LoggedEntries: Codable, Hashable, Sendable {
        public var requestID: UUID
        public var syncIDs: [UUID]

        public init(requestID: UUID, syncIDs: [UUID]) {
            self.requestID = requestID
            self.syncIDs = syncIDs
        }
    }

    /// What an undo of a request finds.
    public enum UndoLookup: Hashable, Sendable {
        /// The request logged these entries (some may be gone since).
        case entries([UUID])
        /// There's nothing to delete: the request failed, or it logged and
        /// no entries were recorded for it. The undo still succeeds.
        case nothingToDelete
        /// The iPhone has no record of the request (older than its ledger).
        case unknown
    }

    public private(set) var ids: [UUID]
    public private(set) var outcomes: [WatchLogOutcome]
    /// Oldest first, capped at `capacity`.
    public private(set) var loggedEntries: [LoggedEntries]

    private enum CodingKeys: String, CodingKey {
        case ids, outcomes, loggedEntries
    }

    public init(ids: [UUID] = [], outcomes: [WatchLogOutcome] = [], loggedEntries: [LoggedEntries] = []) {
        self.ids = Array(ids.suffix(Self.capacity))
        self.outcomes = Array(outcomes.suffix(Self.outcomeCapacity))
        self.loggedEntries = Array(loggedEntries.suffix(Self.capacity))
    }

    /// Reads a ledger saved before `loggedEntries` existed too.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            ids: try container.decode([UUID].self, forKey: .ids),
            outcomes: try container.decode([WatchLogOutcome].self, forKey: .outcomes),
            loggedEntries: try container.decodeIfPresent([LoggedEntries].self, forKey: .loggedEntries) ?? []
        )
    }

    public func contains(_ id: UUID) -> Bool {
        ids.contains(id)
    }

    /// Records a request's outcome. Only a logged request's ID is kept as
    /// applied, so a failed one can be sent again. A logged food or quick
    /// calories request also keeps the `syncID`s of the entries it created
    /// (replacing any kept before), for its undo. The oldest beyond each capacity are
    /// forgotten.
    public mutating func record(_ id: UUID, failure: WatchLogFailure? = nil, entries syncIDs: [UUID] = []) {
        outcomes.removeAll { $0.requestID == id }
        outcomes.append(WatchLogOutcome(requestID: id, failure: failure))
        if outcomes.count > Self.outcomeCapacity {
            outcomes.removeFirst(outcomes.count - Self.outcomeCapacity)
        }
        if failure == nil, !syncIDs.isEmpty {
            loggedEntries.removeAll { $0.requestID == id }
            loggedEntries.append(LoggedEntries(requestID: id, syncIDs: syncIDs))
            if loggedEntries.count > Self.capacity {
                loggedEntries.removeFirst(loggedEntries.count - Self.capacity)
            }
        }
        guard failure == nil, !contains(id) else { return }
        ids.append(id)
        if ids.count > Self.capacity {
            ids.removeFirst(ids.count - Self.capacity)
        }
    }

    /// What undoing a request has to delete. Recorded entries are returned
    /// as they are; the caller decides what is already gone. A request that
    /// was logged with no entries recorded (a weight, or one from before
    /// entries were kept), or that failed, has nothing to delete. A request
    /// the ledger never saw (or forgot) is unknown.
    public func undoLookup(for requestID: UUID) -> UndoLookup {
        if let found = loggedEntries.first(where: { $0.requestID == requestID }), !found.syncIDs.isEmpty {
            return .entries(found.syncIDs)
        }
        if contains(requestID) || outcomes.contains(where: { $0.requestID == requestID && $0.failure != nil }) {
            return .nothingToDelete
        }
        return .unknown
    }
}

/// What happened to one request: logged (`failure` is `nil`) or not.
public struct WatchLogOutcome: Codable, Hashable, Sendable {
    public var requestID: UUID
    public var failure: WatchLogFailure?

    public init(requestID: UUID, failure: WatchLogFailure?) {
        self.requestID = requestID
        self.failure = failure
    }
}

/// The dictionary keys of WatchConnectivity messages. Each value is one of
/// the encoded types above, as `Data`.
public enum WatchMessageKey {
    public static let snapshot = "snapshot"
    public static let request = "request"
    public static let reply = "reply"
    /// The watch asks for a fresh snapshot (value `true`). The iPhone
    /// replies with it under `snapshot` and updates the application context.
    public static let snapshotRequest = "wantsSnapshot"
    /// A `WatchSearchRequest`, answered with a `WatchSearchReply`.
    public static let searchRequest = "searchRequest"
    public static let searchReply = "searchReply"
}

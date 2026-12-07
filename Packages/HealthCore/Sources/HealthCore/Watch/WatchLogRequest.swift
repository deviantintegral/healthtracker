import Foundation

/// A log the watch asks the iPhone to make: a food from the snapshot's
/// list, a weight, or a new value for the snapshot's latest weight. The iPhone writes it to its own store, so Health
/// sync, undo history and backups see it like any other entry.
public struct WatchLogRequest: Codable, Hashable, Sendable {
    public static let currentFormatVersion = 1

    public enum Payload: Codable, Hashable, Sendable {
        /// A food by the snapshot's identifier, and the amount to log.
        case food(id: String, amount: EntryAmount)
        /// A weight, always in kilograms.
        case weight(kilograms: Double)
        /// A new value for a weight entered in HealthTracker, by the
        /// snapshot's identifier (`WatchSnapshot.LatestWeight.id`), always
        /// in kilograms. Only the value changes; its time and note stay.
        case updateWeight(id: String, kilograms: Double)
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

    /// Decodes a request, rejecting other format versions.
    public static func decode(_ data: Data) throws -> WatchLogRequest {
        try WatchCoding.checkVersion(of: data, current: currentFormatVersion)
        return try WatchCoding.decoder.decode(WatchLogRequest.self, from: data)
    }

    /// Why the request can't be applied as it stands, or `nil` if it can
    /// (whether the food still exists is the store's call).
    public var validationFailure: WatchLogFailure? {
        switch payload {
        case .food: nil
        case .weight(let kilograms), .updateWeight(_, let kilograms): WatchWeightPicker.acceptsKilograms(kilograms) ? nil : .weightOutOfRange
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

    /// What the watch shows.
    public var message: String {
        switch self {
        case .foodNotFound: "This food was deleted on your iPhone."
        case .amountDoesNotFit: "This amount no longer fits the food. Log it on your iPhone."
        case .weightOutOfRange: "That weight is out of range."
        case .weightNotFound: "This weight was deleted on your iPhone."
        case .weightNotEditable: "Weights from Apple Health can't be changed here."
        case .unsupportedVersion: "Update HealthTracker on your iPhone and watch."
        case .notSaved: "Couldn't log this. Try again on your iPhone."
        }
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

    public private(set) var ids: [UUID]
    public private(set) var outcomes: [WatchLogOutcome]

    public init(ids: [UUID] = [], outcomes: [WatchLogOutcome] = []) {
        self.ids = Array(ids.suffix(Self.capacity))
        self.outcomes = Array(outcomes.suffix(Self.outcomeCapacity))
    }

    public func contains(_ id: UUID) -> Bool {
        ids.contains(id)
    }

    /// Records a request's outcome. Only a logged request's ID is kept as
    /// applied, so a failed one can be sent again. The oldest beyond each
    /// capacity are forgotten.
    public mutating func record(_ id: UUID, failure: WatchLogFailure? = nil) {
        outcomes.removeAll { $0.requestID == id }
        outcomes.append(WatchLogOutcome(requestID: id, failure: failure))
        if outcomes.count > Self.outcomeCapacity {
            outcomes.removeFirst(outcomes.count - Self.outcomeCapacity)
        }
        guard failure == nil, !contains(id) else { return }
        ids.append(id)
        if ids.count > Self.capacity {
            ids.removeFirst(ids.count - Self.capacity)
        }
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

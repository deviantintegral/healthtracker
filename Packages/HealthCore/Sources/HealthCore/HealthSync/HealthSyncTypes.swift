import Foundation

/// The kinds of record the app writes to Health.
public enum HealthSyncKind: String, CaseIterable, Codable, Sendable {
    case weight
    case food
}

/// The sync identifiers the app stamps on every sample it writes to Health.
/// Health de-duplicates samples by identifier and version, so retries and
/// writes from several devices collapse to one sample.
public enum HealthSyncIdentifier {
    public static let namespace = "ca.furrypaws.healthtracker."

    /// `"ca.furrypaws.healthtracker.<kind>.<UUID>"`.
    public static func make(kind: HealthSyncKind, id: UUID) -> String {
        namespace + kind.rawValue + "." + id.uuidString
    }

    /// The kind and record id of an identifier in the app's namespace, or
    /// `nil` for anything else. A sample is the app's own when this succeeds.
    public static func parse(_ identifier: String) -> (kind: HealthSyncKind, id: UUID)? {
        guard identifier.hasPrefix(namespace) else { return nil }
        let rest = identifier.dropFirst(namespace.count)
        guard let dot = rest.firstIndex(of: "."),
              let kind = HealthSyncKind(rawValue: String(rest[..<dot])),
              let id = UUID(uuidString: String(rest[rest.index(after: dot)...]))
        else { return nil }
        return (kind, id)
    }
}

/// The sync metadata written with a sample: Health keeps the sample with the
/// highest version for each identifier.
public struct HealthSyncMetadata: Equatable, Hashable, Sendable {
    public let identifier: String
    public let version: Int

    public init(identifier: String, version: Int) {
        self.identifier = identifier
        self.version = version
    }
}

/// A Health sample as the reconciliation rules see it.
public struct HealthSampleSnapshot: Equatable, Hashable, Sendable {
    public let sampleUUID: UUID
    /// The sample's sync identifier, if the writing app set one.
    public let syncIdentifier: String?
    public let syncVersion: Int?
    public let date: Date
    /// The sample's value in the kind's canonical unit (kilograms for weight).
    public let value: Double
    public let sourceName: String

    public init(sampleUUID: UUID, syncIdentifier: String?, syncVersion: Int?, date: Date, value: Double, sourceName: String) {
        self.sampleUUID = sampleUUID
        self.syncIdentifier = syncIdentifier
        self.syncVersion = syncVersion
        self.date = date
        self.value = value
        self.sourceName = sourceName
    }

    /// Whether this app wrote the sample (its sync identifier is in the
    /// app's namespace). Own samples are never imported as new entries.
    public var isOwnSample: Bool {
        syncIdentifier.flatMap(HealthSyncIdentifier.parse) != nil
    }
}

/// A pending Health deletion: an app record was deleted on some device and
/// its samples must be removed from Health by whichever device syncs next.
public struct HealthTombstone: Equatable, Hashable, Sendable {
    public let syncIdentifier: String
    public let kind: HealthSyncKind

    public init(syncIdentifier: String, kind: HealthSyncKind) {
        self.syncIdentifier = syncIdentifier
        self.kind = kind
    }
}

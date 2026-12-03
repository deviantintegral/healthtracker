import Foundation
import SwiftData

/// The first schema version.
///
/// It holds only `ProbeRecord`, a temporary model that proves the container,
/// versioning, undo and sync plumbing work before the real data model exists.
/// The data-model plan replaces this schema; no data compatibility is kept.
///
/// Every model follows the CloudKit mirroring rules: no unique attributes,
/// every property optional or defaulted, every relationship optional, and no
/// `.deny` delete rules.
public enum SchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    public static var models: [any PersistentModel.Type] { [ProbeRecord.self] }

    /// Temporary model for verifying persistence and sync. Remove it, with
    /// the Developer settings tools, when the real schema lands.
    @Model
    public final class ProbeRecord {
        public var createdAt: Date = Date.now
        public var label: String = ""

        public init(createdAt: Date = .now, label: String = "") {
            self.createdAt = createdAt
            self.label = label
        }
    }
}

public typealias ProbeRecord = SchemaV1.ProbeRecord

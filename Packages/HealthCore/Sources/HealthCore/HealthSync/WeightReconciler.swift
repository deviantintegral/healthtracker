import Foundation

/// Where a weight entry came from.
public enum WeightOrigin: Equatable, Hashable, Sendable {
    /// Logged in the app; the app owns it and writes it to Health.
    case app
    /// Imported from a Health sample written by another source. Read-only:
    /// HealthKit only lets an app delete its own samples.
    case health(sampleUUID: UUID, sourceName: String)
}

/// A weight entry as the reconciliation rules see it.
public struct AppWeightSnapshot: Equatable, Hashable, Sendable {
    public let id: UUID
    public let origin: WeightOrigin
    /// Bumped on every edit.
    public let version: Int
    /// The version last written to Health on this device, or `nil` if never.
    public let lastWrittenVersion: Int?
    public let date: Date
    public let kilograms: Double

    public init(id: UUID, origin: WeightOrigin, version: Int, lastWrittenVersion: Int?, date: Date, kilograms: Double) {
        self.id = id
        self.origin = origin
        self.version = version
        self.lastWrittenVersion = lastWrittenVersion
        self.date = date
        self.kilograms = kilograms
    }

    /// The sync metadata to write with this entry's sample, or `nil` for
    /// Health-origin entries, which the app never writes.
    public var syncMetadata: HealthSyncMetadata? {
        guard origin == .app else { return nil }
        return HealthSyncMetadata(identifier: HealthSyncIdentifier.make(kind: .weight, id: id), version: version)
    }
}

public enum WeightAction: Equatable, Hashable, Sendable {
    /// Insert or update the Health-origin entry keyed by the sample's UUID.
    case upsertFromHealth(HealthSampleSnapshot)
    /// Delete every Health-origin entry imported from this sample.
    case deleteImported(sampleUUID: UUID)
    /// Keep one entry and delete the others: duplicates of one Health sample
    /// imported concurrently by two devices.
    case mergeDuplicates(keep: UUID, remove: [UUID])
    /// Write (or rewrite at a higher version) the entry's sample in Health.
    case writeToHealth(AppWeightSnapshot)
    /// Delete the app's samples with this sync identifier from Health.
    case deleteFromHealth(syncIdentifier: String)
}

/// The weight sync rules in both directions. Pure: callers apply the actions.
public enum WeightReconciler {
    /// Health → app. Actions come in a stable order: merges (by sample UUID),
    /// then upserts (in `added` order), then deletions (in `deletedSampleUUIDs` order).
    ///
    /// - Samples written by this app are never imported.
    /// - A deletion only matters for an imported sample; deletions of own or
    ///   unknown samples are ignored (the app already deleted its record, or
    ///   will rewrite it). A sample both added and deleted is only deleted.
    /// - Entries sharing a sample UUID merge into the one with the lowest
    ///   `id.uuidString`, so every device picks the same winner.
    public static func reconcileIncoming(
        added: [HealthSampleSnapshot],
        deletedSampleUUIDs: [UUID],
        appEntries: [AppWeightSnapshot]
    ) -> [WeightAction] {
        var importedBySample: [UUID: [UUID]] = [:]
        for entry in appEntries {
            if case .health(let sampleUUID, _) = entry.origin {
                importedBySample[sampleUUID, default: []].append(entry.id)
            }
        }
        let deleted = Set(deletedSampleUUIDs)

        let merges: [WeightAction] = importedBySample
            .filter { $0.value.count > 1 && !deleted.contains($0.key) }
            .sorted { $0.key.uuidString < $1.key.uuidString }
            .map { _, ids in
                let sorted = ids.sorted { $0.uuidString < $1.uuidString }
                return .mergeDuplicates(keep: sorted[0], remove: Array(sorted.dropFirst()))
            }

        let upserts: [WeightAction] = added
            .filter { !$0.isOwnSample && !deleted.contains($0.sampleUUID) }
            .map { .upsertFromHealth($0) }

        var seen = Set<UUID>()
        let deletions: [WeightAction] = deletedSampleUUIDs
            .filter { importedBySample[$0] != nil && seen.insert($0).inserted }
            .map { .deleteImported(sampleUUID: $0) }

        return merges + upserts + deletions
    }

    /// App → Health. Writes come first (in `appEntries` order), then deletions
    /// (in `tombstones` order).
    ///
    /// - App-origin entries are written when never written or edited since.
    /// - Weight tombstones delete by sync identifier; other kinds are ignored.
    /// - Health-origin entries never produce an action.
    public static func reconcileOutgoing(
        appEntries: [AppWeightSnapshot],
        tombstones: [HealthTombstone]
    ) -> [WeightAction] {
        let writes: [WeightAction] = appEntries
            .filter { $0.origin == .app && $0.version > ($0.lastWrittenVersion ?? Int.min) }
            .map { .writeToHealth($0) }
        let deletions: [WeightAction] = tombstones
            .filter { $0.kind == .weight }
            .map { .deleteFromHealth(syncIdentifier: $0.syncIdentifier) }
        return writes + deletions
    }
}

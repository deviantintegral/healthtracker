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
    /// Delete the app-origin entry with this id: the user deleted its sample
    /// in Health. No tombstone is needed, since the sample is already gone.
    case deleteAppEntry(id: UUID)
    /// Keep one entry and delete the others: duplicates of one Health sample
    /// imported concurrently by two devices.
    case mergeDuplicates(keep: UUID, remove: [UUID])
    /// Write (or rewrite at a higher version) the entry's sample in Health.
    /// The snapshot's `version` is the one to write; when it differs from
    /// the stored entry's, store it on the entry first.
    case writeToHealth(AppWeightSnapshot)
    /// Delete the app's samples with this sync identifier from Health.
    case deleteFromHealth(syncIdentifier: String)
}

/// The weight sync rules in both directions. Pure: callers apply the actions.
public enum WeightReconciler {
    /// Health → app, for callers that only know deleted samples' UUIDs.
    /// Deletions of the app's own samples are then ignored.
    public static func reconcileIncoming(
        added: [HealthSampleSnapshot],
        deletedSampleUUIDs: [UUID],
        appEntries: [AppWeightSnapshot]
    ) -> [WeightAction] {
        reconcileIncoming(
            added: added,
            deleted: deletedSampleUUIDs.map { HealthDeletedSample(sampleUUID: $0) },
            appEntries: appEntries
        )
    }

    /// Health → app. Actions come in a stable order: merges (by sample UUID),
    /// then upserts (in `added` order), then deletions (in `deleted` order).
    ///
    /// - Samples written by this app are never imported.
    /// - Deleting an imported sample deletes its entries. A sample both added
    ///   and deleted is only deleted.
    /// - Deleting the app's own sample deletes its app-origin entry when the
    ///   deleted version is at least the entry's last written version: the
    ///   user deleted it in Health. A lower version is HealthKit replacing an
    ///   older version after an edit. An entry never written on this device
    ///   (`lastWrittenVersion == nil`) is written by the next pass, and a
    ///   deleted sample without a version can't be compared, so both are
    ///   ignored, as are unknown samples.
    /// - Entries sharing a sample UUID merge into the one with the lowest
    ///   `id.uuidString`, so every device picks the same winner.
    public static func reconcileIncoming(
        added: [HealthSampleSnapshot],
        deleted: [HealthDeletedSample],
        appEntries: [AppWeightSnapshot]
    ) -> [WeightAction] {
        var importedBySample: [UUID: [UUID]] = [:]
        var appEntriesByID: [UUID: AppWeightSnapshot] = [:]
        for entry in appEntries {
            switch entry.origin {
            case .health(let sampleUUID, _):
                importedBySample[sampleUUID, default: []].append(entry.id)
            case .app:
                appEntriesByID[entry.id] = entry
            }
        }
        let deletedUUIDs = Set(deleted.map(\.sampleUUID))

        let merges: [WeightAction] = importedBySample
            .filter { $0.value.count > 1 && !deletedUUIDs.contains($0.key) }
            .sorted { $0.key.uuidString < $1.key.uuidString }
            .map { _, ids in
                let sorted = ids.sorted { $0.uuidString < $1.uuidString }
                return .mergeDuplicates(keep: sorted[0], remove: Array(sorted.dropFirst()))
            }

        let upserts: [WeightAction] = added
            .filter { !$0.isOwnSample && !deletedUUIDs.contains($0.sampleUUID) }
            .map { .upsertFromHealth($0) }

        var seenSamples = Set<UUID>()
        var seenEntries = Set<UUID>()
        var deletions: [WeightAction] = []
        for sample in deleted {
            if importedBySample[sample.sampleUUID] != nil {
                if seenSamples.insert(sample.sampleUUID).inserted {
                    deletions.append(.deleteImported(sampleUUID: sample.sampleUUID))
                }
            } else if let entry = ownEntry(deletedBy: sample, in: appEntriesByID),
                      seenEntries.insert(entry.id).inserted {
                deletions.append(.deleteAppEntry(id: entry.id))
            }
        }

        return merges + upserts + deletions
    }

    /// Health → app, from the complete set of current Health samples rather
    /// than the changes since an anchor: after HealthKit rejected the stored
    /// anchor, samples deleted in the meantime never arrive as deletions.
    ///
    /// Acts as `reconcileIncoming` with `current` as the added samples, and
    /// also deletes (`.deleteImported`, last, in sample UUID order) every
    /// Health-origin entry whose sample isn't in `current` and is in
    /// `importedHere`.
    ///
    /// - Only samples this device imported itself (`importedHere`, kept with
    ///   `importedSamples(_:after:)`) are pruned. With iCloud on, entries
    ///   imported on another device sync here too, and this device's Health
    ///   store may never have had their samples (Health's own iCloud sync can
    ///   be off). Pruning one would delete it on every device. Entries this
    ///   device has no record of, including those imported before the record
    ///   was kept, are never pruned: a missed deletion leaves a stale weight
    ///   the user can still see, while a wrong one loses data everywhere.
    ///   One gap remains: if Health's own iCloud sync is turned off and
    ///   Health then drops samples it had from other devices without
    ///   reporting deletions, they are still recorded here and can be pruned.
    /// - Nothing is pruned when `current` holds no samples from other sources
    ///   (only the app's own, or none): HealthKit hides read permission, so a
    ///   user who turned off weight reading looks exactly like one whose other
    ///   weights were all deleted, and pruning would remove every imported
    ///   weight.
    /// - App-origin entries are never pruned.
    ///
    /// Use it only after an anchor was rejected, never on a first pass: a
    /// new device's Health store may lack samples another device imported.
    public static func reconcileFullImport(
        current: [HealthSampleSnapshot],
        appEntries: [AppWeightSnapshot],
        importedHere: Set<UUID>
    ) -> [WeightAction] {
        var missing: [UUID] = []
        if current.contains(where: { !$0.isOwnSample }) {
            let present = Set(current.map(\.sampleUUID))
            var imported = Set<UUID>()
            for entry in appEntries {
                if case .health(let sampleUUID, _) = entry.origin,
                   importedHere.contains(sampleUUID), !present.contains(sampleUUID) {
                    imported.insert(sampleUUID)
                }
            }
            missing = imported.sorted { $0.uuidString < $1.uuidString }
        }
        return reconcileIncoming(
            added: current,
            deleted: missing.map { HealthDeletedSample(sampleUUID: $0) },
            appEntries: appEntries
        )
    }

    /// The Health samples this device has imported, after an incremental
    /// import (`reconcileIncoming`) applied `actions` for samples `deleted`
    /// in Health: each upserted sample is added (it was in this device's
    /// Health store), and every deleted sample is removed, including ones
    /// whose entry iCloud already deleted. Keep the result device-local; it
    /// is `reconcileFullImport`'s `importedHere`.
    public static func importedSamples(_ importedHere: Set<UUID>, after actions: [WeightAction], deleted: [UUID]) -> Set<UUID> {
        var result = importedHere
        for action in actions {
            switch action {
            case .upsertFromHealth(let sample):
                result.insert(sample.sampleUUID)
            case .deleteImported(let sampleUUID):
                result.remove(sampleUUID)
            case .deleteAppEntry, .mergeDuplicates, .writeToHealth, .deleteFromHealth:
                break
            }
        }
        result.subtract(deleted)
        return result
    }

    /// The Health samples this device has imported, after a full import
    /// (`reconcileFullImport`) of `current`: exactly the other sources'
    /// samples now in this device's Health store, which that import
    /// upserted. When `current` holds none (weight reading may be off, so
    /// nothing was pruned), `importedHere` is kept unchanged.
    public static func importedSamples(_ importedHere: Set<UUID>, afterFullImport current: [HealthSampleSnapshot]) -> Set<UUID> {
        let others = Set(current.filter { !$0.isOwnSample }.map(\.sampleUUID))
        return others.isEmpty ? importedHere : others
    }

    /// The app-origin entry a deleted own sample removes, if any.
    private static func ownEntry(deletedBy sample: HealthDeletedSample, in appEntries: [UUID: AppWeightSnapshot]) -> AppWeightSnapshot? {
        guard let identifier = sample.syncIdentifier,
              let own = HealthSyncIdentifier.parse(identifier), own.kind == .weight,
              let entry = appEntries[own.id],
              let deletedVersion = sample.syncVersion,
              let lastWritten = entry.lastWrittenVersion,
              deletedVersion >= lastWritten
        else { return nil }
        return entry
    }

    /// App → Health. Writes come first (in `appEntries` order), then deletions
    /// (in `tombstones` order).
    ///
    /// - App-origin entries are written when never written, or when their
    ///   version differs from the last written one, at the version
    ///   `HealthSyncVersion.toWrite` picks. An undo can restore an older
    ///   version than Health holds; that entry is rewritten above it.
    /// - Weight tombstones delete by sync identifier; other kinds are ignored.
    /// - Health-origin entries never produce an action.
    public static func reconcileOutgoing(
        appEntries: [AppWeightSnapshot],
        tombstones: [HealthTombstone]
    ) -> [WeightAction] {
        let writes: [WeightAction] = appEntries.compactMap { entry in
            guard entry.origin == .app,
                  let version = HealthSyncVersion.toWrite(version: entry.version, lastWritten: entry.lastWrittenVersion)
            else { return nil }
            return .writeToHealth(AppWeightSnapshot(
                id: entry.id, origin: entry.origin, version: version,
                lastWrittenVersion: entry.lastWrittenVersion, date: entry.date, kilograms: entry.kilograms
            ))
        }
        let deletions: [WeightAction] = tombstones
            .filter { $0.kind == .weight }
            .map { .deleteFromHealth(syncIdentifier: $0.syncIdentifier) }
        return writes + deletions
    }
}

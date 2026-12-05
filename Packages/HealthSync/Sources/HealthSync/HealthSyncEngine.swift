import Foundation
import HealthCore
import HealthStore
import SwiftData

/// Runs sync passes between the SwiftData store and Apple Health.
///
/// A pass runs four sections, in order:
///
/// 1. **Deletions**: pending Health deletions (tombstones) delete the app's
///    samples by sync identifier, then the tombstones and the records'
///    written versions are removed. A deletion that fails keeps its
///    tombstone for the next pass and is reported in
///    `SyncResult.failedHealthDeletions`; the pass goes on. Food samples
///    left in Health while their dietary type was turned off
///    (`FoodLeftovers`) are deleted here once the type is back, and their
///    entries move one version up so the writes rewrite them.
/// 2. **Writes**: new and edited app weights and food entries (and ones an
///    undo moved off the written version, or restored after their samples
///    were deleted) are written with their sync identifier and version, and
///    the version is recorded as written.
/// 3. **Weights**: weights added or deleted in Health since the stored
///    anchor (all of them on the first pass) are imported or removed. The
///    app's own samples, just written in section 2, come back here and are
///    recognised and skipped; an app weight whose own sample the user
///    deleted in Health is deleted.
/// 4. **Active Energy**: daily totals for the last 30 days (all history on
///    the first pass) are stored per day.
///
/// Each section saves the store once when it finishes; a section that fails
/// is rolled back and ends the pass. Every Health write is idempotent by
/// sync identifier and version, so a pass interrupted after writing to
/// Health but before saving is safe to run again. The sync decisions come
/// from HealthCore's reconcilers; store writes go through HealthStore's
/// helpers.
///
/// The version last written to Health for each record is kept in the
/// device-local `HealthSyncState`, not on the synced records. The app edits
/// and deletes records inside the user's undo groups, and an undo reverts
/// every stored property it touched; bookkeeping on the record would be
/// reverted too, making Health look current while it holds the undone value.
///
/// Write access is per type and can be turned off at any time. HealthKit
/// only lets the app delete or replace samples of types it may write, so a
/// food entry deleted or rewritten while a dietary type this device used to
/// write is off leaves that type's old sample in Health. The engine
/// remembers the types it has been allowed to write and records those
/// leftovers in `HealthSyncState`, then cleans them up when access returns.
///
/// Passes are serialised: a `run()` that starts while another is in
/// progress waits for it to finish first.
public actor HealthSyncEngine: ModelActor {
    public nonisolated let modelContainer: ModelContainer
    public nonisolated let modelExecutor: any ModelExecutor

    /// The first day a first pass imports Active Energy from (2014-01-01 UTC,
    /// the year HealthKit shipped). Earlier days can't hold Health data.
    static let historyStart = Date(timeIntervalSince1970: 1_388_534_400)

    /// How many days of Active Energy every pass reads again, for data that
    /// reaches Health late.
    static let activeEnergyLookbackDays = 30

    private let gateway: any HealthGateway
    private let timeZone: @Sendable () -> TimeZone
    private let now: @Sendable () -> Date
    /// The latest pass, which the next one waits for.
    private var latestPass: Task<SyncResult, Never>?

    /// - Parameters:
    ///   - modelContainer: the app's container (`HealthStoreContainer.make`).
    ///     The engine works in its own context on its own executor. Create
    ///     the engine off the main actor: SwiftData ties a context created
    ///     on the main thread to the main queue, so the engine's work would
    ///     run there.
    ///   - gateway: `HealthKitGateway` on a device, `FakeHealthGateway` in tests.
    ///   - timeZone: the device's time zone at import time, which keys each
    ///     Active Energy day.
    ///   - now: the clock, for the pass's start time.
    public init(
        modelContainer: ModelContainer,
        gateway: any HealthGateway,
        timeZone: @escaping @Sendable () -> TimeZone = { TimeZone.current },
        now: @escaping @Sendable () -> Date = { Date.now }
    ) {
        let context = ModelContext(modelContainer)
        // Saves happen once per section, so a failed section can roll back.
        context.autosaveEnabled = false
        self.modelExecutor = DefaultSerialModelExecutor(modelContext: context)
        self.modelContainer = modelContainer
        self.gateway = gateway
        self.timeZone = timeZone
        self.now = now
    }

    /// Runs one sync pass after any pass already in progress. Never throws:
    /// a failure is reported in the result's `error`.
    ///
    /// - Parameter progress: called as each section starts and as items are
    ///   written or imported, on the engine's executor. Keep it quick.
    @discardableResult
    public func run(progress: (@Sendable (SyncProgress) -> Void)? = nil) async -> SyncResult {
        let previous = latestPass
        let pass = Task {
            _ = await previous?.value
            return await self.performPass(progress: progress)
        }
        latestPass = pass
        return await pass.value
    }

    // MARK: The pass

    private func performPass(progress: (@Sendable (SyncProgress) -> Void)?) async -> SyncResult {
        var result = SyncResult(startedAt: now())
        guard await gateway.isAvailable() else {
            result.error = HealthGatewayError.unavailable
            return result
        }
        var access = await writeAccess()
        result.skippedTypes = access.skipped
        do {
            // Saved with the deletions section.
            let state = try HealthSyncState.current(in: modelContext)
            access.revokedDietary = FoodReconciler.revokedTypes(remembered: state.allowedDietaryTypes, allowed: access.dietary)
            state.allowedDietaryTypes = FoodReconciler.rememberedTypes(remembered: state.allowedDietaryTypes, allowed: access.dietary)
            try await applyDeletions(access, to: &result, progress: progress)
            try await writeWeights(access, to: &result, progress: progress)
            try await writeFoods(access, to: &result, progress: progress)
            try await importWeights(to: &result, progress: progress)
            try await importActiveEnergy(to: &result, progress: progress)
            state.lastSyncDate = result.startedAt
            try modelContext.save()
        } catch {
            modelContext.rollback()
            result.error = error
        }
        return result
    }

    /// The types the user lets the app write, checked once per pass.
    private struct WriteAccess {
        var bodyMass: Bool
        /// Authorized dietary HealthKit type identifiers.
        var dietary: Set<String>
        /// Dietary types this device was allowed to write before and isn't
        /// now: deleting or writing a food leaves their samples behind.
        var revokedDietary: Set<String> = []
        var skipped: Set<HealthDataType>
    }

    private func writeAccess() async -> WriteAccess {
        var skipped: Set<HealthDataType> = []
        let bodyMass = await gateway.authorizationStatus(for: .bodyMass) == .authorized
        if !bodyMass { skipped.insert(.bodyMass) }
        var dietary: Set<String> = []
        for type in HealthDataType.dietaryTypes {
            if await gateway.authorizationStatus(for: type) == .authorized {
                dietary.insert(type.identifier)
            } else {
                skipped.insert(type)
            }
        }
        return WriteAccess(bodyMass: bodyMass, dietary: dietary, skipped: skipped)
    }

    /// Section 1: delete the Health samples of records deleted in the app.
    /// Tombstones of a kind the app can't write stay for a later pass.
    /// Then delete leftover food samples whose type can be written again.
    private func applyDeletions(
        _ access: WriteAccess,
        to result: inout SyncResult,
        progress: (@Sendable (SyncProgress) -> Void)?
    ) async throws {
        let tombstones = try PendingHealthDeletion.tombstones(in: modelContext).filter { tombstone in
            switch tombstone.kind {
            case .weight: access.bodyMass
            case .food: !access.dietary.isEmpty
            }
        }
        var deletions: [HealthTombstone] = []
        for case .deleteFromHealth(syncIdentifier: let identifier) in WeightReconciler.reconcileOutgoing(appEntries: [], tombstones: tombstones) {
            deletions.append(HealthTombstone(syncIdentifier: identifier, kind: .weight))
        }
        for case .deleteFromHealth(syncIdentifier: let identifier) in FoodReconciler.reconcileOutgoing(entries: [], tombstones: tombstones) {
            deletions.append(HealthTombstone(syncIdentifier: identifier, kind: .food))
        }

        let state = try HealthSyncState.current(in: modelContext)
        var leftovers = state.foodLeftovers
        let leftoverDeletions = leftovers.due(allowed: access.dietary)
        let total = deletions.count + leftoverDeletions.count
        progress?(SyncProgress(phase: .deletions, completed: 0, total: total))
        for (index, tombstone) in deletions.enumerated() {
            do {
                try await gateway.deleteObjects(syncIdentifier: tombstone.syncIdentifier, kind: tombstone.kind)
                try PendingHealthDeletion.remove(tombstone, in: modelContext)
                // The samples are gone. If an undo restores the record, it
                // reads as never written and the next pass writes it again.
                state.removeWrittenVersion(for: tombstone.syncIdentifier)
                // Except those of dietary types the user turned off.
                if tombstone.kind == .food {
                    leftovers.record(syncIdentifier: tombstone.syncIdentifier, revoked: access.revokedDietary)
                }
                result.healthDeletions += 1
            } catch {
                // Keep the tombstone for the next pass and carry on, so one
                // deletion HealthKit refuses can't block every pass.
                result.failedHealthDeletions.append(error)
            }
            progress?(SyncProgress(phase: .deletions, completed: index + 1, total: total))
        }

        var cleaned: Set<String> = []
        for (index, deletion) in leftoverDeletions.enumerated() {
            do {
                try await gateway.deleteFoodSample(deletion)
                leftovers.remove(deletion)
                cleaned.insert(deletion.syncIdentifier)
                result.healthDeletions += 1
            } catch {
                // Keep the leftover for the next pass.
                result.failedHealthDeletions.append(error)
            }
            progress?(SyncProgress(phase: .deletions, completed: deletions.count + index + 1, total: total))
        }
        try forceRewrites(of: cleaned, in: state)
        state.foodLeftovers = leftovers
        try modelContext.save()
    }

    /// Moves each existing food entry whose stale sample was just deleted
    /// one version above what Health holds, so the writes section rewrites
    /// it and the type that is back gets the entry's current value. It is
    /// saved with the leftover's removal, so a pass that stops before the
    /// writes still rewrites it next time. Deleted entries need nothing.
    private func forceRewrites(of syncIdentifiers: Set<String>, in state: HealthSyncState) throws {
        for syncIdentifier in syncIdentifiers {
            guard let parsed = HealthSyncIdentifier.parse(syncIdentifier), parsed.kind == .food else { continue }
            let id = parsed.id
            let descriptor = FetchDescriptor<FoodEntry>(predicate: #Predicate { $0.syncID == id })
            for entry in try modelContext.fetch(descriptor) {
                let version = HealthSyncVersion.forcingRewrite(
                    version: entry.healthSyncVersion,
                    lastWritten: state.writtenVersion(for: syncIdentifier)
                )
                if version != entry.healthSyncVersion {
                    entry.healthSyncVersion = version
                }
            }
        }
    }

    /// Section 2a: write new and edited app weights.
    private func writeWeights(
        _ access: WriteAccess,
        to result: inout SyncResult,
        progress: (@Sendable (SyncProgress) -> Void)?
    ) async throws {
        guard access.bodyMass else { return }
        let state = try HealthSyncState.current(in: modelContext)
        let entries = try modelContext.fetch(FetchDescriptor<WeightEntry>())
        let byID = Dictionary(entries.map { ($0.syncID, $0) }, uniquingKeysWith: { first, _ in first })
        var writes: [AppWeightSnapshot] = []
        for case .writeToHealth(let snapshot) in WeightReconciler.reconcileOutgoing(appEntries: snapshots(of: entries, in: state), tombstones: []) {
            writes.append(snapshot)
        }

        progress?(SyncProgress(phase: .writes, completed: 0, total: writes.count))
        for (index, snapshot) in writes.enumerated() {
            guard let sync = snapshot.syncMetadata else { continue }
            // After an undo restored an older version, the reconciler writes
            // above the version Health holds; the entry takes that version.
            if let entry = byID[snapshot.id], entry.healthSyncVersion != snapshot.version {
                entry.healthSyncVersion = snapshot.version
            }
            try await gateway.saveWeight(kilograms: snapshot.kilograms, date: snapshot.date, sync: sync)
            state.setWrittenVersion(sync.version, for: sync.identifier)
            result.weightsWritten += 1
            progress?(SyncProgress(phase: .writes, completed: index + 1, total: writes.count))
        }
        try modelContext.save()
    }

    /// Section 2b: write new and edited food entries, each as a food
    /// correlation of its nutrients' dietary samples.
    ///
    /// Nutrients whose type the user hasn't allowed are left out of the
    /// correlation. An entry with nutrients but none allowed is not written,
    /// and is tried again on a later pass. An entry written while a type
    /// this device used to write is off is recorded as a leftover of that
    /// type: its older sample of the type can't be replaced yet.
    private func writeFoods(
        _ access: WriteAccess,
        to result: inout SyncResult,
        progress: (@Sendable (SyncProgress) -> Void)?
    ) async throws {
        // Snapshots decode and scale each entry's nutrients, so skip entries
        // that are already written before taking them. The reconciler still
        // makes the decision.
        let state = try HealthSyncState.current(in: modelContext)
        let written = state.writtenVersions
        let entries = try modelContext.fetch(FetchDescriptor<FoodEntry>())
            .filter { HealthSyncVersion.toWrite(version: $0.healthSyncVersion, lastWritten: written[$0.healthSyncIdentifier]) != nil }
        let byIdentifier = Dictionary(entries.map { ($0.healthSyncIdentifier, $0) }, uniquingKeysWith: { first, _ in first })
        let foodSnapshots = entries.map { $0.syncSnapshot(writtenVersion: written[$0.healthSyncIdentifier]) }
        var writes: [FoodCorrelationDescription] = []
        for case .write(let description) in FoodReconciler.reconcileOutgoing(entries: foodSnapshots, tombstones: []) {
            writes.append(description)
        }

        var leftovers = state.foodLeftovers
        progress?(SyncProgress(phase: .writes, completed: 0, total: writes.count))
        for (index, description) in writes.enumerated() {
            let allowed = description.samples.filter { access.dietary.contains($0.healthKitIdentifier) }
            if allowed.isEmpty && !description.samples.isEmpty { continue }
            let entry = byIdentifier[description.syncIdentifier]
            // As for weights: an undone edit is written above Health's version.
            if let entry, entry.healthSyncVersion != description.version {
                entry.healthSyncVersion = description.version
            }
            try await gateway.saveFood(FoodCorrelationDescription(
                syncIdentifier: description.syncIdentifier,
                version: description.version,
                date: description.date,
                foodName: description.foodName,
                samples: allowed
            ))
            state.setWrittenVersion(description.version, for: description.syncIdentifier)
            leftovers.record(syncIdentifier: description.syncIdentifier, revoked: access.revokedDietary)
            result.foodsWritten += 1
            progress?(SyncProgress(phase: .writes, completed: index + 1, total: writes.count))
        }
        state.foodLeftovers = leftovers
        try modelContext.save()
    }

    /// Section 3: import weights added in Health by other sources and remove
    /// those deleted there, then store the new anchor with them.
    private func importWeights(
        to result: inout SyncResult,
        progress: (@Sendable (SyncProgress) -> Void)?
    ) async throws {
        let state = try HealthSyncState.current(in: modelContext)
        let key = HealthAnchoredType.bodyMass.rawValue
        let anchor = state.anchor(for: key)
        let entries = try modelContext.fetch(FetchDescriptor<WeightEntry>())
        let changes: HealthChanges
        let actions: [WeightAction]
        // The samples this device imported, saved with the anchor.
        let imported: Set<UUID>
        do {
            changes = try await gateway.changes(for: .bodyMass, since: anchor)
            // An own sample deleted in Health deletes its entry only if it
            // was at or above the version this device last wrote.
            actions = WeightReconciler.reconcileIncoming(
                added: changes.added,
                deleted: changes.deleted,
                appEntries: snapshots(of: entries, in: state)
            )
            imported = WeightReconciler.importedSamples(
                state.importedWeightSamples, after: actions, deleted: changes.deleted.map(\.sampleUUID)
            )
        } catch HealthGatewayError.invalidAnchor {
            // Start over from all current samples. Upserts are keyed by
            // sample UUID, so nothing is duplicated. Deletions made since
            // the old anchor never arrive, so weights this device imported
            // whose sample is gone are pruned; weights other devices
            // imported are left alone, since this device's Health may never
            // have had them. Never on a first pass (no anchor), for the same
            // reason.
            changes = try await gateway.changes(for: .bodyMass, since: nil)
            actions = WeightReconciler.reconcileFullImport(
                current: changes.added,
                appEntries: snapshots(of: entries, in: state),
                importedHere: state.importedWeightSamples
            )
            imported = WeightReconciler.importedSamples(state.importedWeightSamples, afterFullImport: changes.added)
        }

        progress?(SyncProgress(phase: .weights, completed: 0, total: actions.count))
        for (index, action) in actions.enumerated() {
            switch action {
            case .upsertFromHealth(let sample):
                try WeightEntry.upsertFromHealth(
                    sampleUUID: sample.sampleUUID,
                    date: sample.date,
                    kilograms: sample.value,
                    sourceName: sample.sourceName,
                    in: modelContext
                )
                result.weightsImported += 1
            case .deleteImported(let sampleUUID):
                try WeightEntry.deleteImported(sampleUUID: sampleUUID, in: modelContext)
                result.weightsRemoved += 1
            case .deleteAppEntry(let id):
                try WeightEntry.deleteAfterHealthDeletion(syncID: id, in: modelContext)
                state.removeWrittenVersion(for: HealthSyncIdentifier.make(kind: .weight, id: id))
                result.weightsRemoved += 1
            case .mergeDuplicates(let keep, _):
                // The upsert helper merges every entry for the sample into
                // the same winner the reconciler picked; re-upsert the
                // winner's own values.
                if let winner = entries.first(where: { $0.syncID == keep }), let sampleUUID = winner.healthSampleUUID {
                    try WeightEntry.upsertFromHealth(
                        sampleUUID: sampleUUID,
                        date: winner.timestamp,
                        kilograms: winner.kilograms,
                        sourceName: winner.healthSourceName ?? "",
                        in: modelContext
                    )
                }
            case .writeToHealth, .deleteFromHealth:
                break  // Outgoing actions; reconcileIncoming never returns them.
            }
            progress?(SyncProgress(phase: .weights, completed: index + 1, total: actions.count))
        }
        state.importedWeightSamples = imported
        state.setAnchor(changes.anchor, for: key)
        try modelContext.save()
    }

    /// Weight entries as the reconciler sees them, each with the version
    /// this device last wrote to Health.
    private func snapshots(of entries: [WeightEntry], in state: HealthSyncState) -> [AppWeightSnapshot] {
        let written = state.writtenVersions
        return entries.map { $0.syncSnapshot(writtenVersion: written[$0.healthSyncIdentifier]) }
    }

    /// Section 4: store daily Active Energy for the last
    /// `activeEnergyLookbackDays` days, or from the day before the last sync
    /// if that is earlier, or all history on the first pass. Samples can
    /// reach Health days late (an Apple Watch that syncs late, a workout app
    /// that uploads later), so recent days are read again on every pass;
    /// days whose total hasn't changed aren't rewritten.
    private func importActiveEnergy(
        to result: inout SyncResult,
        progress: (@Sendable (SyncProgress) -> Void)?
    ) async throws {
        let zone = timeZone()
        let since: Date
        if let lastSync = try HealthSyncState.current(in: modelContext).lastSyncDate {
            let lookback = LoggedDay(date: result.startedAt, timeZone: zone).adding(days: -Self.activeEnergyLookbackDays).start(in: zone)
            let sinceLastSync = LoggedDay(date: lastSync, timeZone: zone).adding(days: -1).start(in: zone)
            since = min(lookback, sinceLastSync)
        } else {
            since = Self.historyStart
        }
        let days = try await gateway.dailyActiveEnergy(since: since, timeZone: zone)
        let upserts = ActivityReconciler.upserts(
            statistics: days.map { (date: $0.date, kilocalories: $0.kilocalories) },
            timeZone: zone
        )

        progress?(SyncProgress(phase: .activeEnergy, completed: 0, total: upserts.count))
        for (index, upsert) in upserts.enumerated() {
            // Leave unchanged days alone, so re-importing yesterday doesn't
            // touch its record (and sync it through iCloud) every pass.
            if try DailyActivityStore.activity(for: upsert.day, in: modelContext)?.activeKilocalories != upsert.kilocalories {
                try DailyActivityStore.upsert(
                    day: upsert.day,
                    timeZone: TimeZone(identifier: upsert.timeZoneIdentifier) ?? zone,
                    activeKilocalories: upsert.kilocalories,
                    in: modelContext
                )
                result.activityDaysUpdated += 1
            }
            progress?(SyncProgress(phase: .activeEnergy, completed: index + 1, total: upserts.count))
        }
        try modelContext.save()
    }
}

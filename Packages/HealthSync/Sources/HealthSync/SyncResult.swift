import Foundation

/// What one sync pass did, for the Settings UI.
public struct SyncResult: Sendable {
    /// When the pass started. A successful pass records it as the last sync date.
    public var startedAt: Date
    /// Pending deletions applied to Health (app records deleted on any
    /// device), and leftover food samples deleted once their type could be
    /// written again.
    public var healthDeletions = 0
    /// App weights written or rewritten to Health.
    public var weightsWritten = 0
    /// Food entries written or rewritten to Health.
    public var foodsWritten = 0
    /// Pending deletions, and leftover food sample deletions, that failed.
    /// Each keeps its tombstone or leftover and is tried again on the next
    /// pass; the rest of the pass still runs, so the pass can succeed with
    /// failures here.
    public var failedHealthDeletions: [any Error] = []
    /// Weights imported or updated from other Health sources.
    public var weightsImported = 0
    /// Weights removed because they were deleted in Health: imported ones
    /// (including those found missing after Health rejected the stored
    /// anchor), and app weights whose own sample the user deleted there.
    public var weightsRemoved = 0
    /// Days whose Active Energy total was added or changed.
    public var activityDaysUpdated = 0
    /// Types the user hasn't allowed the app to write. Their writes (and
    /// pending deletions) are skipped and retried on a later pass.
    public var skippedTypes: Set<HealthDataType> = []
    /// Why the pass stopped early, or `nil` if it finished. Store changes of
    /// the section that failed are discarded; earlier sections are kept.
    public var error: (any Error)?

    public init(startedAt: Date) {
        self.startedAt = startedAt
    }

    public var succeeded: Bool { error == nil }
}

/// Progress through a sync pass, mainly for the first backfill.
public struct SyncProgress: Sendable, Equatable {
    /// The pass's sections, in the order they run.
    public enum Phase: Sendable, Equatable, CaseIterable {
        /// Deleting Health samples of records deleted in the app.
        case deletions
        /// Writing new and edited weights and food entries to Health.
        case writes
        /// Importing weights from Health.
        case weights
        /// Importing daily Active Energy.
        case activeEnergy
    }

    public var phase: Phase
    /// Items done in this phase.
    public var completed: Int
    /// Items in this phase, once known.
    public var total: Int

    public init(phase: Phase, completed: Int, total: Int) {
        self.phase = phase
        self.completed = completed
        self.total = total
    }
}

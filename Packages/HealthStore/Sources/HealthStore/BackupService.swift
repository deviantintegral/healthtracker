import Foundation
import HealthCore
import SwiftData

/// Why a backup operation was refused.
public enum BackupServiceError: Error, Equatable, Sendable {
    /// The safety backup of the current data couldn't be written, so the
    /// restore or Fresh Start didn't start.
    case safetyBackupFailed
    /// Restore Previous Data found no safety backup.
    case noSafetyBackup
}

/// Where the safety backups taken before each restore and Fresh Start are
/// kept: dated files in the app's own storage. The newest `limit` are kept,
/// so restoring one backup and then another still leaves the data from
/// before the first.
public struct SafetyBackupStore: Sendable {
    public let directory: URL
    /// How many safety backups to keep; older ones are deleted.
    public let limit: Int

    public init(directory: URL, limit: Int = 5) {
        self.directory = directory
        self.limit = max(1, limit)
    }

    /// Application Support, inside the sandbox on macOS.
    public static var standard: SafetyBackupStore {
        SafetyBackupStore(directory: URL.applicationSupportDirectory.appending(path: "Safety Backup", directoryHint: .isDirectory))
    }

    private static let prefix = "Safety Backup "
    private static let stampFormat = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    /// New copies are archives; earlier versions wrote `json`, and those
    /// stay listed, restorable and pruned with the rest.
    private static let archiveExtension = "htbackup"
    private static let legacyExtension = "json"

    /// The time part of a safety backup's file name, without extension.
    private static func stamp(of url: URL) -> String {
        String(url.deletingPathExtension().lastPathComponent.dropFirst(prefix.count))
    }

    /// Adds a safety backup, then deletes the oldest beyond `limit`.
    func write(_ data: Data, at date: Date = .now) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Stamps sort by time (UTC, fixed width, no colons). A new stamp
        // always sorts after the newest, even within one millisecond or if
        // the clock went back. Stamps are compared, not whole names, so
        // `.json` and `.htbackup` copies order against each other.
        let newest = try files().first.map(Self.stamp(of:)) ?? ""
        var time = date
        var stamp: String
        repeat {
            stamp = time.formatted(Self.stampFormat).replacingOccurrences(of: ":", with: "-")
            time += 0.001
        } while stamp <= newest
        let name = Self.prefix + stamp + "." + Self.archiveExtension
        try data.write(to: directory.appending(path: name), options: .atomic)
        for old in try files().dropFirst(limit) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    /// Safety backup files of both kinds, newest first. Equal stamps (not
    /// written by the app, but possible) put the archive first.
    private func files() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter {
                $0.lastPathComponent.hasPrefix(Self.prefix)
                    && [Self.archiveExtension, Self.legacyExtension].contains($0.pathExtension)
            }
            .sorted {
                let (lhs, rhs) = (Self.stamp(of: $0), Self.stamp(of: $1))
                if lhs != rhs { return lhs > rhs }
                return $0.pathExtension == Self.archiveExtension && $1.pathExtension != Self.archiveExtension
            }
    }

    /// Every readable safety backup, newest first.
    public func copies() -> [DecodedHealthBackup] {
        guard let files = try? files() else { return [] }
        return files.compactMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? HealthBackupCodec.decode(data)
        }
    }

    /// The newest readable safety backup.
    public func latest() -> DecodedHealthBackup? {
        copies().first
    }
}

/// Exports and restores off the main actor, in its own context.
///
/// Every restore, and Fresh Start, first exports the current data to a new
/// safety backup and refuses to run if that fails. Restoring a safety backup takes a new one
/// first too, so it can be reversed in turn.
public actor BackupService: ModelActor {
    public nonisolated let modelContainer: ModelContainer
    public nonisolated let modelExecutor: any ModelExecutor
    private let safetyBackups: SafetyBackupStore
    private let appVersion: String?

    /// Create it off the main actor, as `HealthSyncEngine` is, so its work
    /// doesn't run on the main queue.
    public init(modelContainer: ModelContainer, safetyBackups: SafetyBackupStore, appVersion: String?) {
        let context = ModelContext(modelContainer)
        context.autosaveEnabled = false
        self.modelExecutor = DefaultSerialModelExecutor(modelContext: context)
        self.modelContainer = modelContainer
        self.safetyBackups = safetyBackups
        self.appVersion = appVersion
    }

    /// Everything in the store, as a backup document.
    public func export() throws -> HealthBackup {
        try BackupExporter.backup(from: modelContext, appVersion: appVersion)
    }

    /// Writes a safety backup of the current data, then replaces the app's
    /// records with `backup`'s (see `BackupRestorer`).
    @discardableResult
    public func restore(_ backup: HealthBackup) throws -> HealthBackup.Summary {
        try writeSafetyBackup()
        return try BackupRestorer.replaceAll(with: backup, in: modelContext)
    }

    /// Fresh Start: writes a safety backup of the current data, then
    /// empties the store (see `BackupRestorer.eraseAll`).
    ///
    /// Removes every food, recipe, restaurant menu, meal, food entry, app
    /// weight, calorie goal, nutrient goal, the weight goal, the profile and
    /// every day of Active Energy in one save; in CloudKit builds the deletions reach every device.
    /// Weights imported from Apple Health, queued tombstones and the Health
    /// sync bookkeeping stay, apart from the last sync date.
    ///
    /// - Parameter removingHealthSamples: true to remove the weights and
    ///   food HealthTracker wrote to Apple Health too (they get tombstones,
    ///   applied at the next sync). False leaves Health untouched; use it
    ///   whenever the user didn't explicitly ask, and when Health sync is
    ///   off, so no deletion waits for a later reconnect.
    ///
    /// `restorePrevious()` brings everything back, Active Energy included,
    /// and in either mode leaves Health with each sample once.
    ///
    /// Throws `BackupServiceError.safetyBackupFailed`, with the store
    /// unchanged, if the safety backup can't be written.
    public func freshStart(removingHealthSamples: Bool) throws {
        try writeSafetyBackup()
        try BackupRestorer.eraseAll(removingHealthSamples: removingHealthSamples, in: modelContext)
    }

    /// Exports the current data to a new safety backup.
    private func writeSafetyBackup() throws {
        do {
            let current = try BackupExporter.backup(from: modelContext, appVersion: appVersion)
            try safetyBackups.write(try HealthBackupCodec.encode(current))
        } catch {
            throw BackupServiceError.safetyBackupFailed
        }
    }

    /// Restores the newest safety backup (Restore Previous Data).
    @discardableResult
    public func restorePrevious() throws -> HealthBackup.Summary {
        guard let latest = safetyBackups.latest() else { throw BackupServiceError.noSafetyBackup }
        return try restore(latest.backup)
    }
}

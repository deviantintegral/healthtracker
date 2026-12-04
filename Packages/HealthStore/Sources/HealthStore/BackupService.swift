import Foundation
import HealthCore
import SwiftData

/// Why a backup operation was refused.
public enum BackupServiceError: Error, Equatable, Sendable {
    /// The safety backup of the current data couldn't be written, so the
    /// restore didn't start.
    case safetyBackupFailed
    /// Restore Previous Data found no safety backup.
    case noSafetyBackup
}

/// Where the safety backups taken before each restore are kept: dated files
/// in the app's own storage. The newest `limit` are kept, so restoring one
/// backup and then another still leaves the data from before the first.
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
    private static let stamp = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// Adds a safety backup, then deletes the oldest beyond `limit`.
    func write(_ data: Data, at date: Date = .now) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // File names sort by time (UTC, fixed width, no colons). A new name
        // always sorts after the newest, even within one millisecond or if
        // the clock went back.
        let newest = try files().first?.lastPathComponent
        var time = date
        var name: String
        repeat {
            name = Self.prefix + time.formatted(Self.stamp).replacingOccurrences(of: ":", with: "-") + ".json"
            time += 0.001
        } while name <= (newest ?? "")
        try data.write(to: directory.appending(path: name), options: .atomic)
        for old in try files().dropFirst(limit) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    /// Safety backup files, newest first.
    private func files() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix(Self.prefix) && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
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
/// Every restore first exports the current data to a new safety backup and
/// refuses to run if that fails. Restoring a safety backup takes a new one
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
        do {
            let current = try BackupExporter.backup(from: modelContext, appVersion: appVersion)
            try safetyBackups.write(try HealthBackupCodec.encode(current))
        } catch {
            throw BackupServiceError.safetyBackupFailed
        }
        return try BackupRestorer.replaceAll(with: backup, in: modelContext)
    }

    /// Restores the newest safety backup (Restore Previous Data).
    @discardableResult
    public func restorePrevious() throws -> HealthBackup.Summary {
        guard let latest = safetyBackups.latest() else { throw BackupServiceError.noSafetyBackup }
        return try restore(latest.backup)
    }
}

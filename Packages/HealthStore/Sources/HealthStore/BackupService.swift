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

/// Where the safety backup taken before every restore is kept: one file in
/// the app's own storage, replaced by each restore.
public struct SafetyBackupStore: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// Application Support, inside the sandbox on macOS.
    public static var standard: SafetyBackupStore {
        SafetyBackupStore(directory: URL.applicationSupportDirectory.appending(path: "Safety Backup", directoryHint: .isDirectory))
    }

    public var fileURL: URL { directory.appending(path: "Safety Backup.json") }

    func write(_ data: Data) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }

    func read() throws -> Data? {
        guard FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) else { return nil }
        return try Data(contentsOf: fileURL)
    }

    /// The latest safety backup, if one exists and can be read.
    public func latest() -> DecodedHealthBackup? {
        guard let data = try? read() else { return nil }
        return try? HealthBackupCodec.decode(data)
    }
}

/// Exports and restores off the main actor, in its own context.
///
/// Every restore first exports the current data to the safety backup and
/// refuses to run if that fails. Restoring the safety backup itself takes a
/// new safety backup first, so it can be reversed in turn.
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

    /// Writes a safety backup of the current data, then replaces it with
    /// `backup`'s.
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

    /// Restores the latest safety backup (Restore Previous Data).
    @discardableResult
    public func restorePrevious() throws -> HealthBackup.Summary {
        guard let data = try? safetyBackups.read() else { throw BackupServiceError.noSafetyBackup }
        return try restore(try HealthBackupCodec.decode(data).backup)
    }
}

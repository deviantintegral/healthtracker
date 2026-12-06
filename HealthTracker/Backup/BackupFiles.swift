import Foundation
import HealthCore
import HealthStore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// A HealthTracker backup: a zip archive with the `.htbackup` extension,
    /// declared in Info.plist.
    static let healthTrackerBackup = UTType(exportedAs: "ca.furrypaws.healthtracker.backup", conformingTo: .zip)
}

/// A backup file for `fileExporter`.
struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.healthTrackerBackup] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// File names, locations and writes for backups and CSV exports.
enum BackupFiles {
    /// Under `-ui-testing`, makes export and restore use a temporary folder
    /// instead of the system save and open panels, which UI tests can't
    /// drive reliably.
    static let uiTestFolderArgument = "-ui-test-backups"

    /// The temporary folder UI tests use, or `nil` normally.
    static let uiTestFolder: URL? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains(AppStore.uiTestingArgument), arguments.contains(uiTestFolderArgument) else { return nil }
        return FileManager.default.temporaryDirectory.appending(path: "UITestBackups", directoryHint: .isDirectory)
    }()

    /// Clears the UI-test folder so each launch starts without backups.
    static func resetUITestFolder() {
        guard let uiTestFolder else { return }
        try? FileManager.default.removeItem(at: uiTestFolder)
        try? FileManager.default.createDirectory(at: uiTestFolder, withIntermediateDirectories: true)
    }

    /// Where the safety backup taken before each restore lives.
    static var safetyBackups: SafetyBackupStore {
        uiTestFolder.map { SafetyBackupStore(directory: $0.appending(path: "Safety", directoryHint: .isDirectory)) } ?? .standard
    }

    /// A service for one operation, created off the main actor so its
    /// context works off the main queue.
    static func service(container: ModelContainer) async -> BackupService {
        let store = Self.safetyBackups
        let appVersion = Bundle.main.marketingVersion
        return await Task.detached {
            BackupService(modelContainer: container, safetyBackups: store, appVersion: appVersion)
        }.value
    }

    /// Today's date as `yyyy-MM-dd`, for file names.
    static func dayStamp(_ date: Date = .now) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }

    static func backupFileName(_ date: Date = .now) -> String {
        "HealthTracker Backup \(dayStamp(date))"
    }

    /// Writes both CSV files into `folder`, adding a number rather than
    /// replacing a file that's already there. Returns the file names.
    static func writeCSVs(_ backup: HealthBackup, to folder: URL) throws -> [String] {
        let accessing = folder.startAccessingSecurityScopedResource()
        defer { if accessing { folder.stopAccessingSecurityScopedResource() } }
        let day = dayStamp()
        let files = [
            ("HealthTracker Food Log \(day)", BackupCSV.foodLog(backup)),
            ("HealthTracker Weights \(day)", BackupCSV.weights(backup, timeZone: .current)),
        ]
        return try files.map { name, text in
            let url = availableURL(in: folder, name: name, pathExtension: "csv")
            try Data(text.utf8).write(to: url, options: .withoutOverwriting)
            return url.lastPathComponent
        }
    }

    /// Writes a backup straight into `folder` (UI tests only).
    static func writeBackup(_ data: Data, to folder: URL) throws -> String {
        let url = availableURL(in: folder, name: backupFileName(), pathExtension: "htbackup")
        try data.write(to: url, options: .withoutOverwriting)
        return url.lastPathComponent
    }

    /// The newest backup in `folder` (UI tests only).
    static func newestBackup(in folder: URL) -> URL? {
        newestFile(in: folder, pathExtension: "htbackup")
    }

    /// The newest file with `pathExtension` in `folder` (UI tests only).
    static func newestFile(in folder: URL, pathExtension: String) -> URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files
            .filter { $0.pathExtension == pathExtension }
            .max { modified($0) < modified($1) }
    }

    /// Reads a file the user picked.
    static func read(_ url: URL) throws -> Data {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        return try Data(contentsOf: url)
    }

    /// `name.pathExtension` in `folder`, numbered if a file is already there.
    static func availableURL(in folder: URL, name: String, pathExtension: String) -> URL {
        var url = folder.appending(path: "\(name).\(pathExtension)")
        var number = 2
        while FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            url = folder.appending(path: "\(name) \(number).\(pathExtension)")
            number += 1
        }
        return url
    }

    private static func modified(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }
}

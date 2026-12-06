import Foundation
import HealthCore
import SwiftData
import UniformTypeIdentifiers

/// A file opened from outside the app: double-clicked in Finder, or tapped
/// or shared in Files. `RootView.onOpenURL` routes each kind to the window
/// that handles it; other URLs are ignored.
enum OpenedFile: Equatable {
    /// A `.htbackup` file, shown in the window's restore confirmation.
    case backup(URL)

    init?(url: URL) {
        guard url.isFileURL, let type = UTType(filenameExtension: url.pathExtension) else { return nil }
        if type.conforms(to: .healthTrackerBackup) {
            self = .backup(url)
        } else {
            return nil
        }
    }
}

/// The iOS `Documents/Inbox` copies of opened files, and the UI-test hook
/// that opens a file at launch.
@MainActor
enum OpenedFiles {
    /// Opened files waiting for, or shown in, a confirmation in some window.
    /// The background sweep leaves these alone.
    private static var inUse: Set<URL> = []

    /// Records that a window holds `url` until `release(_:)`.
    static func retain(_ url: URL) {
        inUse.insert(url.standardizedFileURL)
    }

    /// Called when `url`'s confirmation or message has closed, or another
    /// file replaced it. Deletes the iOS Inbox copy; files anywhere else
    /// (on the Mac, or picked in the open panel) are never deleted.
    static func release(_ url: URL) {
        inUse.remove(url.standardizedFileURL)
        #if os(iOS)
        if isInInbox(url) {
            try? FileManager.default.removeItem(at: url)
        }
        #endif
    }

    #if os(iOS)
    /// Where iOS copies a file opened from Files or the share sheet, since
    /// the app doesn't open documents in place.
    private static var inbox: URL {
        URL.documentsDirectory.appending(path: "Inbox", directoryHint: .isDirectory)
    }

    static func isInInbox(_ url: URL) -> Bool {
        let folder = inbox.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
        let file = url.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
        let prefix = folder.hasSuffix("/") ? folder : folder + "/"
        return file.hasPrefix(prefix)
    }

    /// Deletes Inbox copies no window is holding: ones left by an app that
    /// quit or crashed mid-review. Runs when the app goes to the background
    /// rather than at launch, because at a cold launch the file being opened
    /// is already in the Inbox before `onOpenURL` delivers it.
    static func sweepInbox() {
        let held = Set(inUse.map { $0.resolvingSymlinksInPath().path(percentEncoded: false) })
        let files = (try? FileManager.default.contentsOfDirectory(at: inbox, includingPropertiesForKeys: nil)) ?? []
        for file in files where !held.contains(file.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)) {
            try? FileManager.default.removeItem(at: file)
        }
    }
    #endif

    // MARK: UI tests

    /// Launch argument that, under `-ui-testing -ui-test-backups YES`, opens
    /// a file at launch through the same handler as `onOpenURL`:
    /// `sample` (a backup of the seeded sample data) or `not-a-backup` (a
    /// text file named `.htbackup`). XCUITest can't double-click in Finder
    /// or tap in Files.
    static let uiTestArgument = "-open-backup"

    private static var uiTestFileClaimed = false

    /// The file a UI-test launch asks to open, written into the UI-test
    /// folder. Only the first window to ask gets it.
    static func claimUITestFile(container: ModelContainer) async -> URL? {
        guard !uiTestFileClaimed, let folder = BackupFiles.uiTestFolder,
              let kind = UserDefaults.standard.string(forKey: String(uiTestArgument.dropFirst()))
        else { return nil }
        uiTestFileClaimed = true
        do {
            switch kind {
            case "sample":
                // The sample data was seeded synchronously at launch.
                let backup = try await BackupFiles.service(container: container).export()
                let name = try BackupFiles.writeBackup(HealthBackupCodec.encode(backup), to: folder)
                return folder.appending(path: name)
            case "not-a-backup":
                let url = folder.appending(path: "Shopping List.htbackup")
                try Data("Eggs, milk, bread.\n".utf8).write(to: url)
                return url
            default:
                return nil
            }
        } catch {
            return nil
        }
    }
}

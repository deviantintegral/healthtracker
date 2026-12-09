import Foundation
import HealthCore

/// The latest `WatchSnapshot`, kept as a file in the watch app's App Group so
/// the complications (a separate process) can read what the app last
/// received. Compiled into both the watch app and its widget extension. The
/// watch still keeps no store: this is one file, replaced on every snapshot.
enum WatchSnapshotFile {
    /// What a complication opens: the watch app, on its Today page.
    static let todayURL = URL(string: "healthtracker-watch://today")!

    static let fileName = "WatchSnapshot.json"

    /// The App Group from the Info.plist's `HealthTrackerAppGroup`, which the
    /// `HEALTHTRACKER_WATCH_APP_GROUP` build setting fills in.
    static var groupIdentifier: String? {
        Bundle.main.object(forInfoDictionaryKey: "HealthTrackerAppGroup") as? String
    }

    /// The file's URL, or `nil` when the App Group isn't available.
    static var url: URL? {
        guard let group = groupIdentifier,
              let container = FileManager.default.containerURL(
                  forSecurityApplicationGroupIdentifier: group)
        else { return nil }
        return container.appending(path: fileName)
    }

    /// Writes the encoded snapshot atomically. Does nothing without the group.
    static func save(_ data: Data) throws {
        guard let url else { return }
        try data.write(to: url, options: .atomic)
    }

    /// The saved snapshot, or `nil` when there is none, it can't be read, or
    /// it has another format version.
    static func load() -> WatchSnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? WatchSnapshot.decode(data)
    }
}

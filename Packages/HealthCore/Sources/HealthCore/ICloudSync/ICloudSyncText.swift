import Foundation

/// The words of Settings > Backup & Restore > iCloud Sync, and the technical
/// details that Copy Details copies.
public enum ICloudSyncText {
    /// Where the system keeps its iCloud settings. Named in full: this shows
    /// in the app's own Settings.
    public enum Platform: Sendable {
        case iOS
        case macOS

        var settings: String {
            switch self {
            case .iOS: "the Settings app"
            case .macOS: "System Settings"
            }
        }
    }

    /// The Status row's value.
    public static func title(_ status: ICloudSyncStatus) -> String {
        switch status {
        case .off: "Off"
        case .completed: "Last sync completed"
        case .syncing: "Syncing…"
        case .waitingForFirstSync: "Waiting for first sync"
        case .waiting: "Waiting for iCloud"
        case .offline: "Offline"
        case .notSignedIn: "Not signed in to iCloud"
        case .restricted: "iCloud not available"
        case .accountNeedsAttention: "iCloud needs attention"
        case .problem: "Sync problem"
        }
    }

    /// One or two sentences under it: what it means and what to do, if
    /// anything.
    public static func detail(_ status: ICloudSyncStatus, on platform: Platform) -> String {
        switch status {
        case .off:
            "This version of HealthTracker doesn’t sync through iCloud."
        case .completed:
            "This device finished its last sync with iCloud. More data may still arrive."
        case .syncing(isFirst: false):
            "This device is syncing with iCloud."
        case .syncing(isFirst: true):
            "The first sync can take several minutes. Keep HealthTracker open."
        case .waitingForFirstSync(downloaded: true, uploaded: _):
            "This device has downloaded from iCloud, but hasn’t uploaded yet."
        case .waitingForFirstSync(downloaded: false, uploaded: true):
            "This device has uploaded to iCloud, but hasn’t downloaded yet."
        case .waitingForFirstSync(downloaded: false, uploaded: false):
            "This device hasn’t synced with iCloud yet. Keep HealthTracker open."
        case .waiting:
            "Sync continues by itself. You don’t need to do anything."
        case .offline:
            "Sync continues when this device is back online."
        case .notSignedIn:
            "To sync, sign in to iCloud in \(platform.settings) and check that iCloud is on for HealthTracker."
        case .restricted:
            "iCloud is restricted on this device, for example by Screen Time or by your work or school."
        case .accountNeedsAttention:
            "Open \(platform.settings) and confirm your Apple Account. Sync then continues."
        case .problem(let cause):
            problem(cause, on: platform)
        }
    }

    private static func problem(_ cause: ICloudSyncFailure.Cause, on platform: Platform) -> String {
        switch cause {
        case .iCloudFull:
            "Your iCloud storage is full. Free up space or get more storage in \(platform.settings), and sync continues."
        case .deviceFull:
            "This device is out of storage. Free up space, and sync continues."
        case .notAccepted:
            "iCloud didn’t accept this version of HealthTracker. Install the latest version. If that doesn’t help, copy the details to report the problem."
        case .updateNeeded:
            "This version of HealthTracker is too old to sync. Install the latest version."
        case .accountRestricted:
            "Your work or school doesn’t allow HealthTracker to use iCloud with this Apple Account."
        case .other, .offline, .retrying, .account:
            "Something went wrong with iCloud sync. Your data is still on this device. Copy the details to report the problem."
        }
    }

    // MARK: Copy Details

    /// The app and system the details are copied from.
    public struct Environment: Sendable {
        public var appVersion: String
        public var bundleID: String
        public var system: String
        public var container: String

        /// `system` is the name and version, such as "iOS 27.1".
        public init(appVersion: String, bundleID: String, system: String, container: String) {
            self.appVersion = appVersion
            self.bundleID = bundleID
            self.system = system
            self.container = container
        }
    }

    /// The technical details, as plain text for a bug report. In English and
    /// UTC whatever the device's settings, as they are for whoever fixes it.
    /// `ICloudSyncFailure` has already left out anything private.
    public static func details(_ tracker: ICloudSyncTracker, in environment: Environment) -> String {
        func time(_ date: Date?) -> String { date?.formatted(.iso8601) ?? "never" }
        let record = tracker.record
        var lines = [
            "HealthTracker iCloud sync details",
            "App: \(environment.appVersion)",
            "Bundle ID: \(environment.bundleID)",
            "System: \(environment.system)",
            "Container: \(environment.container)",
            "iCloud account: \(tracker.account.rawValue)",
            "Last upload: \(time(record.upload.lastSuccess))",
            "Last download: \(time(record.download.lastSuccess))",
        ]
        for kind in ICloudSyncEvent.Kind.allCases {
            guard let failure = record[kind].failure else { continue }
            lines += ["", "\(kind.rawValue.capitalized) failed: \(time(failure.date))"]
            if failure.appVersion != environment.appVersion {
                lines.append("App at the time: \(failure.appVersion)")
            }
            if failure.errors.isEmpty { lines.append("No error was given") }
            for error in failure.errors {
                let message = error.message.map { ": \($0)" } ?? ""
                let count = error.count > 1 ? " (\(error.count) times)" : ""
                lines.append("- \(error.domain) \(error.code)\(message)\(count)")
                if let id = error.requestID { lines.append("  Request ID: \(id)") }
                if let container = error.container { lines.append("  Container: \(container)") }
            }
        }
        return lines.joined(separator: "\n")
    }
}

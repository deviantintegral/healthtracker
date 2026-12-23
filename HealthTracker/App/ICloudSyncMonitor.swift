import CloudKit
import CoreFoundation
import Foundation
import HealthCore
import HealthStore
import Observation
import SwiftData

/// iCloud sync on this device, for Settings > Backup & Restore > iCloud Sync.
/// It only gathers facts (sync events, the account and local saves) and keeps
/// the record in `UserDefaults`; HealthCore's `ICloudSyncTracker` decides the
/// status and `ICloudSyncText` words it.
///
/// The app creates its one instance before the model container, so a setup
/// that fails at once is seen.
@Observable
@MainActor
final class ICloudSyncMonitor {
    /// Launch argument that, with `AppStore.uiTestingArgument`, starts in a
    /// scripted state: `-icloud-sync storage-full` (see `Script`). A running
    /// test switches with the Darwin notification `notificationName(_:)`.
    nonisolated static let scriptArgument = "-icloud-sync"

    /// What a scripted iCloud has done. Each goes through the real rules.
    enum Script: String, CaseIterable {
        case off
        case upToDate = "up-to-date"
        case syncing
        case firstSync = "first-sync"
        case waiting
        case offline
        case notSignedIn = "not-signed-in"
        case storageFull = "storage-full"
        case notAccepted = "not-accepted"
    }

    /// `nil` in a build without iCloud.
    private var tracker: ICloudSyncTracker?

    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    /// Counts account checks, so a slow answer can't replace a newer one.
    @ObservationIgnored private var accountCheck = 0

    var status: ICloudSyncStatus { tracker?.status ?? .off }
    var lastUpload: Date? { tracker?.record.upload.lastSuccess }
    var lastDownload: Date? { tracker?.record.download.lastSuccess }

    /// The technical details to copy: no health data and no account.
    var details: String {
        guard let tracker else { return "" }
        let version = ProcessInfo.processInfo.operatingSystemVersion
        #if os(macOS)
        let system = "macOS"
        #else
        let system = "iOS"
        #endif
        return ICloudSyncText.details(tracker, in: .init(
            appVersion: Bundle.main.displayVersion,
            bundleID: Bundle.main.bundleIdentifier ?? "",
            system: "\(system) \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
            container: HealthStoreContainer.cloudKitContainerIdentifier
        ))
    }

    /// The monitor for this launch, already watching in an iCloud build. UI
    /// tests never touch iCloud or the stored record.
    static func make(
        arguments: [String] = ProcessInfo.processInfo.arguments, defaults: UserDefaults = .standard
    ) -> ICloudSyncMonitor {
        if arguments.contains(AppStore.uiTestingArgument) {
            let monitor = ICloudSyncMonitor(tracker: nil, defaults: nil)
            let name = arguments.firstIndex(of: scriptArgument).flatMap { arguments.dropFirst($0 + 1).first }
            monitor.run(name.flatMap(Script.init) ?? .off)
            monitor.followScripts()
            return monitor
        }
        guard AppStore.isCloudKitBuild else { return ICloudSyncMonitor(tracker: nil, defaults: nil) }
        let monitor = ICloudSyncMonitor(
            tracker: ICloudSyncTracker(record: load(from: defaults), appVersion: Bundle.main.displayVersion),
            defaults: defaults
        )
        monitor.start()
        return monitor
    }

    init(tracker: ICloudSyncTracker?, defaults: UserDefaults?) {
        self.tracker = tracker
        self.defaults = defaults
    }

    /// Asks for the account status again. The section does so when it
    /// appears, in case a change wasn't announced.
    func checkAccount() async {
        guard defaults != nil else { return }
        accountCheck += 1
        let check = accountCheck
        let account: ICloudSyncAccount = switch await ICloudEvents.accountStatus() {
        case .available: .available
        case .noAccount: .notSignedIn
        case .restricted: .restricted
        case .temporarilyUnavailable: .needsAttention
        case .couldNotDetermine, nil: .unknown
        @unknown default: .unknown
        }
        guard check == accountCheck else { return }
        update { $0.accountDidChange(to: account) }
    }

    // MARK: Watching

    private func start() {
        // None of these waits for the main thread, which may be waiting for
        // the store (`ICloudEvents.observe`).
        observers = [
            ICloudEvents.observe { event in
                Task { @MainActor [weak self] in self?.update { $0.handle(event) } }
            },
            NotificationCenter.default.addObserver(forName: .CKAccountChanged, object: nil, queue: nil) { [weak self] _ in
                Task { @MainActor [weak self] in await self?.checkAccount() }
            },
            // Saves made by the app. What iCloud brings in isn't saved
            // through a `ModelContext`.
            NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: nil) { [weak self] notification in
                guard Self.savedSyncedData(notification.userInfo) else { return }
                let date = Date.now
                Task { @MainActor [weak self] in self?.update { $0.dataDidChange(at: date) } }
            },
        ]
        Task { await checkAccount() }
    }

    /// Whether a save touched anything iCloud mirrors: the Health sync state
    /// is saved often and never uploaded.
    nonisolated static func savedSyncedData(_ userInfo: [AnyHashable: Any]?) -> Bool {
        let keys: [ModelContext.NotificationKey] = [.insertedIdentifiers, .updatedIdentifiers, .deletedIdentifiers]
        return keys.contains { key in
            (userInfo?[key.rawValue] as? [PersistentIdentifier] ?? []).contains {
                HealthStoreContainer.syncedEntityNames.contains($0.entityName)
            }
        }
    }

    /// Changes the tracker, and stores its record if that changed.
    private func update(_ change: (inout ICloudSyncTracker) -> Void) {
        guard var new = tracker else { return }
        let old = new.record
        change(&new)
        tracker = new
        if let defaults, new.record != old, let data = try? JSONEncoder().encode(new.record) {
            defaults.set(data, forKey: PreferenceKey.iCloudSync)
        }
    }

    /// The stored record, or an empty one if it's missing or unreadable.
    private static func load(from defaults: UserDefaults) -> ICloudSyncRecord {
        defaults.data(forKey: PreferenceKey.iCloudSync)
            .flatMap { try? JSONDecoder().decode(ICloudSyncRecord.self, from: $0) } ?? ICloudSyncRecord()
    }

    // MARK: UI tests

    /// The Darwin notification that switches a running UI test to `script`.
    nonisolated static func notificationName(_ script: Script) -> String {
        "ca.furrypaws.healthtracker.uitest.icloud-sync.\(script.rawValue)"
    }

    /// The monitor that follows the test's switches: the C callback below
    /// can't capture it.
    private static weak var scripted: ICloudSyncMonitor?

    private func followScripts() {
        Self.scripted = self
        for script in Script.allCases {
            CFNotificationCenterAddObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                nil,
                { _, _, name, _, _ in
                    guard let name = name?.rawValue as String?,
                          let script = name.split(separator: ".").last.flatMap({ Script(rawValue: String($0)) })
                    else { return }
                    Task { @MainActor in ICloudSyncMonitor.scripted?.run(script) }
                },
                Self.notificationName(script) as CFString,
                nil,
                .deliverImmediately
            )
        }
    }

    func run(_ script: Script) {
        guard script != .off else {
            tracker = nil
            return
        }
        var new = ICloudSyncTracker(appVersion: Bundle.main.displayVersion)
        new.accountDidChange(to: script == .notSignedIn ? .notSignedIn : .available)
        /// An event `minutes` ago. Without `ended` it is still running.
        func event(_ kind: ICloudSyncEvent.Kind, _ minutes: Double, ended: Bool = true, error: ICloudErrorFacts? = nil) {
            let start = Date.now.addingTimeInterval(-minutes * 60)
            new.handle(ICloudSyncEvent(
                id: UUID(), kind: kind, start: start, end: ended ? start.addingTimeInterval(2) : nil,
                succeeded: ended && error == nil, error: error
            ))
        }
        func cloudKit(_ code: Int, _ message: String, partial: [ICloudErrorFacts] = []) -> ICloudErrorFacts {
            ICloudErrorFacts(
                domain: CKErrorDomain, code: code, message: message, requestID: UUID().uuidString,
                container: HealthStoreContainer.cloudKitContainerIdentifier, partialErrors: partial
            )
        }
        if script != .firstSync, script != .notAccepted {
            event(.setup, 13)
            event(.download, 12)
            event(.upload, 8)
        }
        switch script {
        case .off, .upToDate, .firstSync, .notSignedIn:
            break
        case .syncing:
            event(.upload, 0, ended: false)
        case .waiting:
            new.dataDidChange(at: .now)
        case .offline:
            event(.upload, 1, error: cloudKit(3, "Network Unavailable"))
        case .storageFull:
            event(.upload, 1, error: cloudKit(2, "Partial Failure", partial: [cloudKit(25, "Quota exceeded")]))
        case .notAccepted:
            event(.setup, 1, error: cloudKit(2, "Partial Failure", partial: [cloudKit(10, "Invalid bundle ID for container")]))
        }
        tracker = new
    }
}

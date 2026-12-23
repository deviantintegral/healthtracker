import Foundation
import HealthCore

/// This device's preferences: `UserDefaults` in the app.
protocol LocalPreferenceStore: AnyObject {
    func string(forKey key: String) -> String?
    func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: LocalPreferenceStore {}

/// Preferences shared through iCloud: `NSUbiquitousKeyValueStore` in the
/// app, an in-memory fake in tests.
protocol CloudPreferenceStore: AnyObject {
    func string(forKey key: String) -> String?
    func set(_ value: String?, forKey key: String)
    @discardableResult func synchronize() -> Bool
}

extension NSUbiquitousKeyValueStore: CloudPreferenceStore {}

/// Keeps the unit preferences in `UserDefaults` and iCloud key-value storage
/// the same, so a unit chosen on one device reaches the others. Views keep
/// reading `UserDefaults` through `@AppStorage`, which refreshes them when a
/// change from iCloud lands. `PreferenceSyncRule` decides which value wins.
///
/// It mirrors only the keys it's given: reminder settings stay on each
/// device. The app starts it only in iCloud builds, outside UI tests.
@MainActor
final class PreferenceMirror {
    /// The preferences that sync, with the raw values each accepts.
    static let syncedPreferences: [String: Set<String>] = [
        PreferenceKey.bodyWeightUnit: Set(BodyWeightUnit.allCases.map(\.rawValue)),
        PreferenceKey.energyUnit: Set(EnergyUnit.allCases.map(\.rawValue)),
    ]

    private let local: any LocalPreferenceStore
    private let cloud: any CloudPreferenceStore
    private let preferences: [String: Set<String>]
    /// The local values last seen, so a `UserDefaults` change to some other
    /// key isn't treated as a unit change.
    private var lastLocal: [String: String] = [:]
    /// Whether a choice made here waits (`hold`).
    private var isHeld = false
    /// Removed in `deinit`, which isn't on the main actor.
    nonisolated(unsafe) private var observers: [any NSObjectProtocol] = []

    init(local: any LocalPreferenceStore, cloud: any CloudPreferenceStore, preferences: [String: Set<String>] = PreferenceMirror.syncedPreferences) {
        self.local = local
        self.cloud = cloud
        self.preferences = preferences
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// The app's mirror, between `UserDefaults.standard` and the iCloud
    /// key-value store, started.
    static func startShared() -> PreferenceMirror {
        let mirror = PreferenceMirror(local: UserDefaults.standard, cloud: NSUbiquitousKeyValueStore.default)
        mirror.start()
        return mirror
    }

    /// Applies the startup rule to every key, then follows changes on both
    /// sides. Call once.
    func start() {
        for key in preferences.keys.sorted() {
            apply(.startup, key: key)
        }
        observers.append(NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: local, queue: nil) { [weak self] _ in
            let mirror = self
            PreferenceMirror.onMain { mirror?.localDidChange() }
        })
        observers.append(NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: nil) { [weak self] notification in
            let keys = notification.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String]
            let reason = notification.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int
            let mirror = self
            PreferenceMirror.onMain { mirror?.cloudDidChange(keys: keys, reason: reason) }
        })
        // Uploads startup writes and asks iCloud for changes made elsewhere.
        cloud.synchronize()
    }

    /// Keeps units chosen here from iCloud until `release`: a first launch's
    /// welcome is open, and the user may still take the other device's data.
    func hold() {
        isHeld = true
    }

    /// Ends the hold. With `keepingLocal`, a unit chosen meanwhile goes to
    /// iCloud as usual. Otherwise it's put back, and iCloud's value wins.
    func release(keepingLocal: Bool) {
        guard isHeld else { return }
        isHeld = false
        if !keepingLocal {
            for key in changedKeys {
                local.set(lastLocal[key], forKey: key)
                apply(.startup, key: key)
            }
        }
        localDidChange()
    }

    /// The keys whose local value isn't the one last seen.
    private var changedKeys: [String] {
        preferences.keys.sorted().filter { local.string(forKey: $0) != lastLocal[$0] }
    }

    /// Applies the local-change rule to every key whose value changed.
    func localDidChange() {
        guard !isHeld else { return }
        for key in changedKeys {
            apply(.localChange, key: key)
        }
    }

    /// Applies the iCloud-change rule to the changed keys (every key when
    /// iCloud doesn't say).
    ///
    /// After this device's first download or an iCloud account change, it
    /// applies the startup rule to every key instead: iCloud discards writes
    /// made before its first download, and a new account has none of this
    /// device's choices, so an explicit choice is uploaded again when iCloud
    /// has no value.
    ///
    /// During a hold, a unit chosen here stays until `release`.
    func cloudDidChange(keys: [String]?, reason: Int? = nil) {
        let held = isHeld ? Set(changedKeys) : []
        if reason == NSUbiquitousKeyValueStoreInitialSyncChange || reason == NSUbiquitousKeyValueStoreAccountChange {
            for key in preferences.keys.sorted() where !held.contains(key) {
                apply(.startup, key: key)
            }
            return
        }
        for key in (keys ?? Array(preferences.keys)).sorted() where preferences[key] != nil && !held.contains(key) {
            apply(.cloudChange, key: key)
        }
    }

    private func apply(_ event: PreferenceSyncRule.Event, key: String) {
        guard let validValues = preferences[key] else { return }
        let localValue = local.string(forKey: key)
        lastLocal[key] = localValue
        switch PreferenceSyncRule.action(for: event, local: localValue, cloud: cloud.string(forKey: key), validValues: validValues) {
        case .none:
            break
        case .setLocal(let value):
            // Recorded first, so the change notification this write posts
            // isn't uploaded again.
            lastLocal[key] = value
            local.set(value, forKey: key)
        case .setCloud(let value):
            cloud.set(value, forKey: key)
        }
    }

    /// `UserDefaults` posts on the writing thread and iCloud on its own
    /// queue; the mirror runs on the main actor.
    private nonisolated static func onMain(_ work: @escaping @MainActor @Sendable () -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated(work)
        } else {
            Task { @MainActor in work() }
        }
    }
}

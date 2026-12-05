import Foundation
import Testing
@testable import HealthTracker

/// iCloud key-value storage in memory. It counts writes, so tests can check
/// a download isn't uploaded again.
private final class FakeCloudStore: CloudPreferenceStore {
    private(set) var values: [String: String] = [:]
    private(set) var writes: [String] = []
    private(set) var synchronizeCount = 0

    func string(forKey key: String) -> String? { values[key] }

    func set(_ value: String?, forKey key: String) {
        values[key] = value
        writes.append(key)
    }

    func synchronize() -> Bool {
        synchronizeCount += 1
        return true
    }

    /// A change from another device, as iCloud delivers it.
    func receive(_ value: String?, forKey key: String) {
        values[key] = value
        NotificationCenter.default.post(
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: self,
            userInfo: [
                NSUbiquitousKeyValueStoreChangeReasonKey: NSUbiquitousKeyValueStoreServerChange,
                NSUbiquitousKeyValueStoreChangedKeysKey: [key],
            ]
        )
    }
}

/// `PreferenceMirror` between an isolated `UserDefaults` suite and a fake
/// iCloud store. Real iCloud sync between devices is checked by hand (README
/// "Two-device sync checklist").
@MainActor
struct PreferenceMirrorTests {
    private let defaults = UserDefaults(suiteName: UUID().uuidString)!
    private let cloud = FakeCloudStore()

    private func startMirror() -> PreferenceMirror {
        let mirror = PreferenceMirror(local: defaults, cloud: cloud)
        mirror.start()
        return mirror
    }

    @Test func startupTakesUnitsAlreadyInICloud() {
        cloud.receive("lb", forKey: PreferenceKey.bodyWeightUnit)
        defaults.set("kg", forKey: PreferenceKey.bodyWeightUnit)

        let mirror = startMirror()

        #expect(defaults.string(forKey: PreferenceKey.bodyWeightUnit) == "lb")
        #expect(cloud.writes.isEmpty)
        #expect(cloud.synchronizeCount == 1)
        withExtendedLifetime(mirror) {}
    }

    @Test func startupUploadsAnExplicitChoiceButNotTheLocaleDefault() {
        defaults.set("kJ", forKey: PreferenceKey.energyUnit)

        let mirror = startMirror()

        #expect(cloud.values == [PreferenceKey.energyUnit: "kJ"])
        // No body weight unit was chosen, so none is uploaded.
        #expect(cloud.string(forKey: PreferenceKey.bodyWeightUnit) == nil)
        withExtendedLifetime(mirror) {}
    }

    @Test func aLocalChangeIsUploaded() {
        let mirror = startMirror()

        defaults.set("kJ", forKey: PreferenceKey.energyUnit)

        #expect(cloud.values == [PreferenceKey.energyUnit: "kJ"])
        withExtendedLifetime(mirror) {}
    }

    @Test func aChangeFromICloudReachesUserDefaultsWithoutEchoing() {
        defaults.set("kg", forKey: PreferenceKey.bodyWeightUnit)
        cloud.receive("kg", forKey: PreferenceKey.bodyWeightUnit)
        let mirror = startMirror()

        cloud.receive("lb", forKey: PreferenceKey.bodyWeightUnit)

        #expect(defaults.string(forKey: PreferenceKey.bodyWeightUnit) == "lb")
        // Writing the download to UserDefaults didn't upload it again.
        #expect(cloud.writes.isEmpty)
        withExtendedLifetime(mirror) {}
    }

    @Test func anUnknownUnitFromICloudIsIgnored() {
        defaults.set("kcal", forKey: PreferenceKey.energyUnit)
        let mirror = startMirror()

        cloud.receive("Cal", forKey: PreferenceKey.energyUnit)

        #expect(defaults.string(forKey: PreferenceKey.energyUnit) == "kcal")
        withExtendedLifetime(mirror) {}
    }

    @Test func reminderSettingsStayOnThisDevice() {
        let mirror = startMirror()

        defaults.set("{}", forKey: PreferenceKey.reminderSettings)
        cloud.receive("{\"x\":1}", forKey: PreferenceKey.reminderSettings)

        #expect(cloud.writes.isEmpty)
        #expect(defaults.string(forKey: PreferenceKey.reminderSettings) == "{}")
        withExtendedLifetime(mirror) {}
    }
}

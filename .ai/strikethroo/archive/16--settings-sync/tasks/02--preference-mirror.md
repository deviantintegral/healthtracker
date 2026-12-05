---
id: 2
group: "app-mirror"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swiftui
  - swift-testing
complexity_score: 5
---
# PreferenceMirror, iCloud key-value adapter and entitlements

## Objective
Mirror the two unit preferences between `UserDefaults` and `NSUbiquitousKeyValueStore` in iCloud builds, using `PreferenceSyncRule`, with app unit tests on fakes and the key-value entitlement in the four CloudKit entitlements files.

## Skills Required
App code (Foundation notifications, `UserDefaults`, `NSUbiquitousKeyValueStore`) and Swift Testing.

## Acceptance Criteria
- [ ] `HealthTracker/Shared/PreferenceMirror.swift` holds `PreferenceMirror`, a local-store protocol, a cloud-store protocol and the `NSUbiquitousKeyValueStore` conformance. All compile in every build; only the start call in `HealthTrackerApp.init` is behind `AppStore.isCloudKitBuild` and not `-ui-testing`.
- [ ] The mirror syncs only `PreferenceKey.bodyWeightUnit` and `PreferenceKey.energyUnit`; `PreferenceKey.reminderSettings` is never mirrored.
- [ ] `HealthTrackerTests/PreferenceMirrorTests.swift` covers: startup with a cloud value updates defaults; startup with only a local value uploads; a defaults change reaches the fake; an external change reaches defaults; a download causes no upload; reminder settings aren't uploaded.
- [ ] The four `HealthTracker-CloudKit-*.entitlements` files declare `com.apple.developer.ubiquity-kvstore-identifier` = `$(TeamIdentifierPrefix)$(CFBundleIdentifier)`; the other entitlements files don't. Each parses with `python3 -c "import plistlib,sys; plistlib.load(open(sys.argv[1],'rb'))"`.
- [ ] Doc comments on `PreferenceKey` and `UnitsSettingsSection` say units sync through iCloud when iCloud sync is on.
- [ ] macOS app unit tests (`-only-testing:HealthTrackerTests/PreferenceMirrorTests`) pass on a UTM Mac VM or CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`UserDefaults.didChangeNotification`, `NSUbiquitousKeyValueStore.didChangeExternallyNotification` (`NSUbiquitousKeyValueStoreChangedKeysKey`). No warnings under Swift 6 concurrency.

## Input Dependencies
Task 1's `PreferenceSyncRule`.

## Output Artifacts
The running mirror in iCloud builds.

## Implementation Notes
<details>
- Make the mirror a `@MainActor final class`. Inject `NotificationCenter` and the notification sources so tests post fake notifications. Track last-seen local values to act only on keys that changed.
- Test philosophy: write a few tests, mostly integration. Test the mirror's integration between both stores, not framework behaviour.
</details>

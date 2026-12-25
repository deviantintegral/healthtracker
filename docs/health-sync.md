# Apple Health sync

On iPhone and iPad, HealthTracker reads *Active Energy* and weight from Apple Health, and writes weight and food to it. This page covers how the sync is built, what it needs to be signed, and the checklist for testing it on a real iPhone.

For what sync means to someone using the app, see [Connect Apple Health](guide/apple-health.md).

## Where the code is

| Where | What it holds |
| --- | --- |
| `Packages/HealthCore/Sources/HealthCore/HealthSync/` | The sync decisions. `WeightReconciler`, `FoodReconciler` and `ActivityReconciler` are pure functions, tested on Linux. |
| `Packages/HealthStore` | The sync fields on the models, and the helpers in `HealthSyncRecords.swift` that edit and delete synced records, bump versions and leave tombstones. |
| `Packages/HealthSync` | The `HealthGateway` protocol, `HealthKitGateway` (the only code that imports HealthKit), `FakeHealthGateway` for tests, and the `HealthSyncEngine` actor. |
| `HealthTracker/Health/` | `HealthSyncCoordinator`, which runs the engine. iOS only. |
| `HealthTracker/Settings/HealthSettingsSection.swift` | *Settings* > *Apple Health*. |

Decisions about what to write, import or delete belong in the reconcilers, not in the engine or the UI.

## How a record is tracked

Every sample the app writes carries a HealthKit sync identifier, from the record's `syncID`, and a version that goes up on each edit. Health uses them to replace an edited sample, and to collapse writes of the same record from several devices or retries. Never write without them.

The version last written to Health is kept in the device-local `HealthSyncState`, not on the record. The reason is undo. Undo reverts a record's stored properties, so bookkeeping on the record would be reverted too, and the undone value would never reach Health. Kept apart, an undone edit restores an older version than Health holds, and the engine rewrites it one above the written version.

Applying a deletion forgets the record's written version, so a deletion that is undone after it reached Health is written again as new.

### What each kind of data does

- **Active Energy** is read as daily totals into `DailyActivity`.
- **Weight** syncs both ways. Health-origin weights are imported with `WeightEntry.upsertFromHealth`, keyed by sample UUID, and are read-only in the app: HealthKit only lets an app delete samples it saved.
- **Food** is written one way. Each `FoodEntry` becomes a Health food correlation of dietary samples: energy plus every nutrient with a HealthKit type, with the food name and meal time. Food is never read back.

## When sync runs

`HealthSyncCoordinator` runs the `HealthSyncEngine`:

- when the app becomes active;
- about two seconds after a save that touches weights, food entries or pending deletions;
- through HealthKit background delivery: weight immediately, *Active Energy* hourly. iOS throttles background work, so these runs are best effort.

The first sync imports all weight and *Active Energy* history and writes all existing food entries.

## Devices

- **iPhone and iPad.** Each device that connects syncs with its own Health store. The connection and query anchors are per device, and never synced.
- **Mac.** macOS has no Health store, so the Mac app doesn't link HealthSync and declares no HealthKit entitlement. It sees imported weights and *Active Energy*, and its logged food and weights reach Health, only through iCloud.

Without iCloud, each iPhone or iPad has its own store. Sync identifiers still keep Health free of duplicates, but a deletion made on one device can't reach another device's store.

## Permissions

Nothing is asked at launch. The user connects from *Settings* > *Apple Health*, from *Today*'s "No activity data" state, or in the welcome, and iOS shows its permission sheet.

- **Read:** weight and *Active Energy*, and date of birth, biological sex and height. The last three only fill the *Profile*, and are never written back.
- **Write:** weight, and the dietary types in the nutrient catalogue.

The usage strings are `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription` in `HealthTracker/Info.plist`.

HealthKit doesn't tell an app whether reading is allowed. So *Active Energy* with no data shows "No data from Apple Health" rather than "denied".

### When write access changes

HealthKit only lets an app delete or replace samples of types it may write. If a nutrient's write access is turned off after the app has written it, food deleted or edited meanwhile leaves that nutrient's old sample in Health. The device remembers these. Once access is back, it deletes the stale samples and rewrites edited entries with their current values.

### When Health rejects the query anchor

If Health rejects the device's position in the weight history, the next sync reads every weight again, and removes weights from other sources that were deleted in Health meanwhile. It is careful about what it removes:

- It removes only weights that this device imported itself. With iCloud on, a weight another device imported may never have been in this device's Health store, and removing it would remove it everywhere.
- It removes none when no weights from other sources come back at all, which is what turning off weight reading looks like.
- A weight imported before the device started recording which weights it imported is never removed this way, unless a later sync reads it from that device's Health again.

## Entitlements

The iOS app uses `HealthTracker/HealthTracker-HealthKit-iOS.entitlements` by default, or `HealthTracker-CloudKit-iOS.entitlements` when iCloud is on. Both declare `com.apple.developer.healthkit`, an empty `com.apple.developer.healthkit.access` and `com.apple.developer.healthkit.background-delivery`. `Config/HealthTracker.xcconfig` picks the file.

There is no build flag for HealthKit. Apple's documentation lists HealthKit, with background delivery, as available to free Personal Teams. Building to a device with a Personal Team is **unverified**. If provisioning fails, background delivery is the part to put behind a flag.

## Testing

CI builds unsigned for the iOS Simulator, so the HealthKit entitlement isn't applied there and real HealthKit can't run. The engine is tested against `FakeHealthGateway`, and the rules in HealthCore.

```sh
swift test --package-path Packages/HealthSync
```

UI tests launch with `-ui-testing YES -fake-health YES` to use the fake. See [UI tests](ui-tests.md#launch-arguments).

## On-device checklist

Real HealthKit behaviour is **unverified** until someone runs this checklist. Use an iPhone with Health data and a build from [Run on your own iPhone](development.md#run-on-your-own-iphone).

1. **Connect**: open Settings > Apple Health and tap Connect Apple Health. The permission sheet appears (and not before). Allow everything.
2. **Backfill**: after the first sync, Today shows today's Active Energy in remaining calories, and the Weight screen lists your Health weight history, each with its source.
3. **Weight, app to Health**: add a weight in the app. It appears in the Health app's Weight data, with HealthTracker as the source.
4. **Weight, Health to app**: add a weight in the Health app. Bring HealthTracker to the foreground; it appears on the Weight screen, read-only, with its source.
5. **App weight edit**: edit the app weight from step 3. Health shows the new value, with no duplicate sample.
6. **Rapid edits**: edit the same app weight twice in quick succession, then bring HealthTracker to the foreground to sync again. Health shows exactly one sample for it, with the latest value, and the weight is still in the app. HealthKit is expected to keep one sample per sync identifier, replacing it only on a higher sync version; `FakeHealthGateway` assumes a save at an equal or lower version is silently ignored rather than an error. Both are **unverified** on a device.
7. **App weight delete, in the app**: delete that weight in the app. It disappears from Health.
8. **App weight delete, in Health**: add another weight in the app, sync, then delete it in the Health app. It disappears from the app.
9. **Health-sourced weight delete**: delete the weight from step 4 (or a smart-scale weight) in the Health app. It disappears from the app. Confirm the app offers no edit or delete for such weights.
10. **Food write**: log a food with energy and some other nutrients. Health > Nutrition shows the energy and nutrients at the meal time.
11. **Food edit**: change the entry's amount, and move its meal to another time. Health shows the new values and time, with no duplicates.
12. **Food delete**: delete the entry, then a whole meal. Their nutrition data disappears from Health.
13. **Background updates**: with HealthTracker in the background, step on a smart scale or add a weight in Health, then wait. Open HealthTracker: the weight is already there. Check that Active Energy for today updates within a few hours without opening the app.
14. **Partial permission**: in the Health app, turn off HealthTracker's write access for weight. Settings > Apple Health shows weight as "Writing turned off in Health", and logging a weight still works in the app.
15. **Nutrient turned off and back on**: log a food with energy and protein and sync. In the Health app, turn off HealthTracker's write access for protein, then delete the food in the app and sync. The energy disappears from Health and the protein stays. Turn protein back on and sync: the protein disappears too.
16. **Fresh Start, Health kept**: with some app weights and food in Health, run Settings > Backup & Restore > Fresh Start with Also remove from Apple Health off. After a sync, HealthTracker is empty and Health still shows those weights and that nutrition, once each. Restore Previous Data brings them back to the app, with no duplicates in Health.
17. **Fresh Start, Health removed**: run Fresh Start again with the option on. After a sync, HealthTracker's weights and nutrition are gone from Health, and weights from other sources stay. Restore Previous Data writes them back to Health after the next sync.
18. **Across devices** (needs `HEALTHTRACKER_CLOUDKIT`): with the app on an iPad or Mac on the same iCloud account, Health weights and Active Energy from the iPhone appear there, and food logged there reaches Health once the iPhone syncs.

## Related

- [Connect Apple Health](guide/apple-health.md), for people using the app
- [Architecture](architecture.md)
- [`AGENTS.md`](../AGENTS.md)

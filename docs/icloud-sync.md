# iCloud sync for developers

iCloud sync mirrors the SwiftData store to the user's private CloudKit database, `iCloud.ca.furrypaws.healthtracker`. This page covers turning it on in your own build, the rules a schema change must follow, and how the sync status works. To test sync on two devices, see [Test on real devices](device-testing.md#icloud-sync).

For what sync means to someone using the app, see [iCloud sync](guide/icloud.md).

## Turn on iCloud sync in your own build

iCloud sync needs a paid Apple Developer Program account, so it is off by default and in CI. It is a build setting, not an in-app switch. TestFlight builds turn it on themselves: see [TestFlight](testflight.md).

1. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig`. It is not committed.
2. Set `HEALTHTRACKER_CLOUDKIT = YES` and `DEVELOPMENT_TEAM` to your team ID.
3. Run `xcodegen generate` and build.
4. In Xcode, check that the team owns the `iCloud.ca.furrypaws.healthtracker` container.

The flag does two things, with no source edits:

- It switches `CODE_SIGN_ENTITLEMENTS` to `HealthTracker/HealthTracker-CloudKit-iOS.entitlements` or `-macOS.entitlements`. These declare iCloud, the container, iCloud key-value storage for settings, and push notifications. The iOS file also declares HealthKit.
- It adds the `HEALTHTRACKER_CLOUDKIT` compilation condition, which makes the app use the CloudKit store.

Never put iCloud or CloudKit entitlements in the default build.

### Entitlements in the default build

On iOS the default build uses `HealthTracker/HealthTracker-HealthKit-iOS.entitlements`: HealthKit and its background delivery. The macOS build has no entitlements file. Its App Sandbox, outgoing network access, camera access and read-write access to files the user chooses (for backups and CSV files) come from build settings in `Config/HealthTracker.xcconfig`.

## Create and deploy the CloudKit schema

`Packages/HealthStore/CloudKitSchema.ckdb` is the schema CloudKit must hold, generated from the newest `VersionedSchema`. Regenerate it with every schema change ([how](development.md#regenerate-the-cloudkit-schema-file)).

The *CloudKit schema* workflow (`cloudkit-schema.yml`) imports the file into Development after a change to it reaches `main`, and opens an issue when Production is behind. Importing may remove a feature branch's fields from Development; that branch's next Debug run puts them back.

To have Core Data create its own schema in Development, run a Debug build with the flag on and the launch argument `-initialize-cloudkit-schema`.

Production changes only when you choose *Deploy Schema Changes* in CloudKit Console: follow [step 9 of the TestFlight page](testflight.md#9-deploy-the-cloudkit-schema-to-production). Once the schema is in Production, changes must be additive: add, never rename or remove.

### When Production holds a field differently

The workflow reports a field whose type or encryption in Production differs from the file, and TestFlight uploads fail. CloudKit can't change either one in Production, so a deploy doesn't help. Never rename or remove the field.

- **If the file is wrong,** because Core Data created the field as Production has it, correct the generator (HealthCore's `CloudKitSchema`), regenerate the file and merge.
- **If the model changed the attribute,** put the attribute back as it was, and add a new one with a new name in a new schema version.

An old field that is unencrypted in Production would also fail the encryption check, which has no exception for it yet.

## Rules for the schema

SwiftData models must work with CloudKit mirroring:

- No `@Attribute(.unique)`.
- Every stored property is optional or has a default.
- Every relationship is optional.
- No `.deny` delete rules.

### Encryption

Every synced value is stored in a CloudKit encrypted field. The keys are in the user's iCloud Keychain, so only their own devices can read the values. Photos and other large values are CloudKit assets, which are always encrypted. The store on the device is unchanged.

- **Encrypt a new attribute when you add it,** with `@Attribute(.allowsCloudEncryption)`, together with any other option. CloudKit can't encrypt a field that already exists, and a field's encryption can't change once it is in Production. Relationships can't be encrypted.
- **`CloudEncryptionTests`** in HealthStore fails if a synced attribute isn't encrypted.
- **What stays readable to Apple:** the record types and names, which records are related, and CloudKit's own created and modified times.

If the user resets their iCloud Keychain, the copy in iCloud can no longer be read. The data on each device is not affected. SwiftData is expected to upload it again, but this is **unverified**.

### Open question: health data in iCloud

App Review Guideline 5.1.3(ii) says apps may not store personal health information in iCloud. Apple hasn't said whether encrypted fields satisfy it. Settle this with Apple before any external TestFlight or App Store submission.

## How the sync status works

*Settings* > *Backup & Restore* > *iCloud Sync* shows a status for this device. The rules are in HealthCore's `ICloudSync/`, on plain values, so they are tested on Linux.

| Piece | Where | What it does |
| --- | --- | --- |
| `ICloudSyncMonitor` | The app | Listens to `NSPersistentCloudKitContainer`'s events, the account status and the app's own saves. Create it before the model container. |
| `ICloudEvents` | The app | Reads the events and the account. New code reads Core Data's sync events through it. |
| `ICloudSyncTracker` | HealthCore | Works out the status, with events in any order. |
| `ICloudSyncFailure` | HealthCore | Finds the cause inside a partial failure, and decides what is safe to copy. |
| `ICloudSyncText` | HealthCore | The wording. |

Claim only what this device's own events support: "Last sync completed", never that all data has arrived or that another device has it. Apple's API reports neither how many changes are waiting nor whether another device has them, and it has no way to start a sync. So the app has no Sync Now for iCloud and no count of waiting changes.

The times and the last problem are kept in `UserDefaults` on the device (`PreferenceKey.iCloudSync`). They are never synced, in a backup or in the schema.

*Copy Details* copies error domains, codes, messages, request IDs, the container, the account's status, and the app and system versions. It leaves out quoted text, record names, numbers, paths and addresses in messages, and every message that doesn't come from CloudKit or Core Data's sync.

## How the first launch waits for iCloud

On a second device, the first launch waits for the user's data before it decides whether to show the welcome. Apple gives no signal that a download is finished, so HealthCore's `ICloudDownload` decides:

- `ICloudContents` lists the names and types of the records in the private database every few seconds. It is read-only (`desiredKeys: []`), and never reads values.
- The check ends once the device has as many records of each type as iCloud lists, and iCloud's list hasn't changed for 10 seconds.
- If a record never arrives, or iCloud refuses to list them, the check still ends once some data is here, an import has succeeded, none is running, and nothing has changed for 10 minutes while iCloud kept answering.

While that launch's welcome is open, HealthStore's `SetupHold` keeps what the welcome writes apart from records that sync in. A build without iCloud sync never checks.

## Two-device checklist

Automated tests can't reach iCloud, so the device test script is the only check of the CloudKit path. Run its [First launch](device-testing.md#first-launch), [iCloud sync](device-testing.md#icloud-sync), [Set up again](device-testing.md#set-up-again) and [Backup and Fresh Start](device-testing.md#backup-and-fresh-start) sessions.

## Related

- [iCloud sync](guide/icloud.md), for people using the app
- [TestFlight](testflight.md)
- [Architecture](architecture.md)
- [`AGENTS.md`](../AGENTS.md)

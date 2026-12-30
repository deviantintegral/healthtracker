# iCloud sync

With iCloud sync on, your foods, meals, weights and goals are the same on your iPhone, iPad and Mac. The data goes through your own private iCloud database. HealthTracker has no server and no account of its own.

This page covers what syncs, what the sync status means, what Apple can and can't read, and what happens the first time you open the app on another device.

## Before you start

iCloud sync is part of the build, not a switch in the app.

- **TestFlight builds** have it on.
- **A build you make yourself** has it off, because it needs a paid Apple Developer account. See [iCloud sync for developers](../icloud-sync.md#turn-on-icloud-sync-in-your-own-build) to turn it on.

Sync follows the iCloud account your device is signed in to. If you sign out, the app keeps working with the data on the device.

## What syncs

Foods and recipes with their photos, meals and logged foods, weights, calorie goals, protein and sodium goals, your weight goal and profile, days of *Active Energy*, saved restaurant menus, and scans waiting in *To Review*. Your two display units sync too. A device with an older version of the app doesn't show protein and sodium goals.

Reminders, whether you have seen the welcome and tips, and the Apple Health connection stay on each device.

## Read the sync status

*Settings* > *Backup & Restore* starts with *iCloud Sync*: a status, a line that explains it, and the times of this device's *Last Upload* and *Last Download*.

| Status | What it means |
| --- | --- |
| Last sync completed | This device has uploaded its changes and finished a download since the app started. More data may still arrive. |
| Syncing… | An upload or a download is running. |
| Waiting for first sync | This device has never finished an upload or a download. |
| Waiting for iCloud | Changes haven't been uploaded yet, or iCloud is busy or out of reach. It carries on by itself. |
| Offline | The last sync failed for lack of an internet connection. |
| Not signed in to iCloud, iCloud not available, iCloud needs attention | The state of your iCloud account. |
| Sync problem | A sync failed for a reason that won't pass by itself. It stays until a later sync of the same kind succeeds. |
| Off | This build has no iCloud sync. |

When there is a problem, *Copy Details* copies the technical errors for a bug report. The copied text holds error codes and versions. It never holds your health data, record names or your account.

### What the status can't tell you

The status describes this device only. Apple doesn't tell an app how many changes are waiting, or whether another device has received them, and gives it no way to start a sync. So HealthTracker has no "Sync Now" for iCloud, never says "up to date", and never claims that all your data has arrived. A first sync comes in parts, over several minutes.

## What Apple can read

Every synced value is stored in iCloud's encrypted fields: your foods, meals, weights, goals, profile, *Active Energy*, restaurant menus and scans. The keys are in your iCloud Keychain, so only your own devices can read the values. Photos are stored as encrypted files.

What stays readable to Apple: the types and names of your records, which records are related, and when each was created and changed.

If you reset your iCloud Keychain, the copy in iCloud can no longer be read. The data on each device is not affected. The app is expected to upload it again, but this hasn't been tested.

## Set up another device

The first time you open HealthTracker on another device signed in to your iCloud account, it shows "Syncing with iCloud…" while your data downloads. A line under it says "This can take a minute."

- **On a Mac,** the app opens when the download is finished, with no welcome.
- **On iPhone and iPad,** you are offered only the Apple Health page of the welcome, and nothing if Apple Health is already connected.
- **With no data of yours in iCloud,** the full welcome opens after a few seconds.

You don't have to wait. *Set Up Now* opens the full welcome at once. If your data then finishes downloading while the welcome is open, the app asks once, "Use Your Data from iCloud?":

- *Use iCloud Data* deletes what you entered in the welcome and keeps the other device's data. It can't be undone.
- *Continue Setup* keeps what you enter. Your profile and goals then replace the other device's.

We recommend waiting for the download when you already use the app on another device. It avoids the question.

### How the app knows the download is finished

Apple gives no signal for that. Every few seconds, HealthTracker lists the names and kinds of the records in your private iCloud database, never their values, and compares the counts with what is on the device. The check ends once nothing is missing and the list hasn't changed for 10 seconds.

Data that another device hasn't uploaded yet can't be seen, so it can still arrive later.

## Limits

- **Sync between real devices is checked by hand.** Automated tests can't reach iCloud. The [two-device checklist](../icloud-sync.md#two-device-checklist) covers it.
- **A restore or Fresh Start reaches every device.** See [Back up and restore](backup.md#with-icloud-sync-on).
- **Health data in iCloud.** Apple's App Review guidelines say apps may not store personal health information in iCloud. Apple hasn't said whether encrypted fields satisfy that. The question is open, and it must be settled before any public release.

## Related

- [Back up and restore](backup.md)
- [Welcome, tips and What's New](welcome.md)
- [iCloud sync for developers](../icloud-sync.md)

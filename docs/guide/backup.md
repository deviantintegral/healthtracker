# Back up and restore

HealthTracker keeps your data on your devices. A backup is a file you save wherever you like, and nothing goes to a server. This page covers saving a backup, exporting to a spreadsheet, restoring, and starting over.

We recommend exporting a backup now and then, even with iCloud sync on. Sync copies a mistake to every device. A backup file doesn't change.

## Export a backup

On the Mac, choose *File* > *Export Backup…* (⇧⌘E). On iPhone and iPad, open *Settings* > *Backup & Restore*.

The app saves one file, `HealthTracker Backup <date>.htbackup`, wherever you choose: Files, iCloud Drive or a folder on your Mac.

The backup holds your foods and recipes, meals and logged foods, weights, calorie goals, protein and sodium goals, weight goal, profile, days of *Active Energy*, saved restaurant menus, and scans waiting in *To Review*, with their photos.

It leaves out settings that belong to one device: display units, reminders, and the Apple Health connection.

The format is open. A `.htbackup` file is a zip archive: rename it to `.zip` and any unzip tool opens it. See [Backup format](../backup-format.md).

## Export as CSV

To use your data in a spreadsheet, choose *File* > *Export as CSV…* (⌥⇧⌘E) on the Mac, or *Settings* > *Backup & Restore* on iPhone and iPad.

The app asks for a folder and saves two files into it: your food log, with one row per logged food, and your weights. An existing file is never replaced. A number is added to the new file's name instead.

CSV is for reading only. You can't restore from it, and it doesn't hold goals, *Active Energy*, restaurant menus or photos.

## Restore from a backup

Restoring **replaces the app's data** with the backup's: foods, meals, goals, your profile, saved restaurant menus, scans waiting in *To Review*, and the weights you entered in HealthTracker.

1. Choose *File* > *Restore from Backup…* on the Mac, or *Settings* > *Backup & Restore* on iPhone and iPad. Opening a `.htbackup` file from the Finder or Files starts the same way.
2. Read the confirmation. It shows what the backup holds, and how many records it will skip because they are missing something required.
3. Confirm.

Nothing is restored until you confirm. *Restore from Backup…* has no keyboard shortcut on purpose, because it replaces everything.

The app reads backups from this and older versions, including earlier `.json` backups. It refuses a backup from a newer version, with a message to update the app. So a version without protein and sodium goals can't restore a backup from a version that has them, even if you set none. A backup made before these goals existed holds none, so restoring it removes yours. If a file can't be read, *Choose Another File…* opens the file panel again.

### Reverse a restore

Before every restore, the app saves your current data as a safety copy in its own storage. If that fails, nothing is restored. It keeps the newest five.

To go back, choose *File* > *Restore Previous Data…*, or the *Undo Last Restore* row in *Settings* > *Backup & Restore*. It lists the safety copies, newest first, and takes a safety copy of its own before it restores one. So you can reverse a restore even after restoring twice.

*Edit* > *Undo* can't reverse a restore.

## Start over with Fresh Start

*Fresh Start…* empties the app: every food, recipe, saved restaurant menu, meal, logged food, weight you entered, calorie goal, protein and sodium goal, and day of *Active Energy*, along with your weight goal, your profile and any scans waiting in *To Review*. You find it in the *File* menu on the Mac and at the end of *Settings* > *Backup & Restore*.

It takes a safety copy first, as a restore does, so *Restore Previous Data* brings everything back. If the copy can't be saved, nothing is erased.

Fresh Start keeps weights imported from Apple Health, your units and other settings, and the Apple Health connection.

## Apple Health and iCloud

### What a restore does to Apple Health

- Weights imported from Apple Health, and days of *Active Energy* already on the device, stay as they are. A backup never restores Health's own weights.
- Restored weights and foods keep their identity, so Health replaces their samples and gains no copies.
- Records the restore removed are deleted from Health at the next sync.

### What Fresh Start does to Apple Health

By default, nothing. The weights and food HealthTracker wrote stay in Health as ordinary samples, and you can delete them in the Health app.

On iPhone and iPad with Apple Health connected, the confirmation offers *Also remove from Apple Health*. It is off each time. Turn it on to remove them from Health at the next sync. *Restore Previous Data* writes them back.

### With iCloud sync on

A restore or a Fresh Start changes the data on every device signed in to your iCloud account. The confirmation says so.

## Limits

- The real save and open panels are checked by hand, not by automated tests.
- A Fresh Start that reaches an iPhone through iCloud, from another device, makes that iPhone re-read only recent days of *Active Energy*. This is unverified.

## Related

- [Backup format](../backup-format.md)
- [iCloud sync](icloud.md)
- [Connect Apple Health](apple-health.md)

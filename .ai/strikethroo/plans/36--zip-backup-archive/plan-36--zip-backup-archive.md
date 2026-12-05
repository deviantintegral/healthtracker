---
id: 36
summary: "Save backups as a zip archive (.htbackup) holding the JSON and the photos as plain JPEG files, while still restoring older .json backups"
created: 2026-12-05
---

# Plan: Zip Backup Archive

## Original Work Order

From issue #168, "Change our backup format to be a zip archive":

> Then, we don't have to base64 encode images, which could blow up significantly over time. Perhaps the extension is something like `.htbackup`?
>
> We could also consider splitting up each data type into it's own json file.

## Plan Clarifications

The user wasn't available while this plan was written. Rows marked **Open — needs user** need an answer before tasks are generated. The others were resolved from the code, CLAUDE.md, `docs/backup-format.md` and earlier plans.

| Question | Answer |
| --- | --- |
| Inside the archive, one JSON file or one file per record type? | **Open — needs user.** The issue raises splitting as a possibility. Options: **(a) one `backup.json`** with today's top-level keys and records, plus a `photos/` folder. The JSON matches version 1 except for the photo fields, so one decoder, one doc table and today's tests carry over. **(b) One file per record type**: `backup.json` holds only the header (`format`, `formatVersion`, `exportedAt`, `appVersion`), next to `foods.json`, `meals.json`, `weights.json`, `calorie-goals.json`, `daily-activity.json` and `pending-scans.json`. Each type is easier to open or process by itself, but there are more files to write, read, check and document, and a required file can go missing. **(c) One file per record**: the most granular, but thousands of tiny files and no clear gain. **Recommended default: (a).** The plan is written for (a). Choosing (b) changes only the archive layout section and the docs. Choose now, because changing the layout later needs another format version. |
| Should the app open a `.htbackup` that is double-clicked in Finder, or tapped or shared in Files? | **Open — needs user.** Options: **(a) No.** Declare the file type so the save and open panels show and filter it. Restoring stays in Restore from Backup… only. Double-clicking in Finder unpacks the file like any zip. **(b) Yes.** Also register a document type (`CFBundleDocumentTypes`) and handle opened files by showing the same restore confirmation. That is a new entry point, and it needs a new app-launch path, iOS "Open in" handling and UI tests. **Recommended default: (a).** The issue doesn't ask for (b), and (b) can be added later without a format change. |
| What is the file extension and type? | Assumption, following the issue's suggestion: `.htbackup`, saved as `HealthTracker Backup <date>.htbackup`. It is declared as an exported type `ca.furrypaws.healthtracker.backup` in `HealthTracker/Info.plist`, conforming to `public.zip-archive` and `public.data`. Any zip tool can open it (renamed to `.zip` if a tool insists), so the backup is still "readable and usable without the app" (`docs/backup-format.md`). `project.yml` already points the app at `HealthTracker/Info.plist`, and a list of type declarations can't be set through `INFOPLIST_KEY_` settings, so that plist is where it goes. |
| How does HealthCore read and write zip on Linux? Is a dependency acceptable? | Auto-resolved: no dependency. Foundation has no zip API on Linux. HealthCore already has `Deflate` (`Barcodes/Deflate.swift`), a deterministic raw DEFLATE compressor and decompressor in pure Swift, written so the barcode catalogue builds the same on Linux and Apple platforms without a dependency. A small zip writer and reader on top of it only needs the zip headers, the central directory and CRC-32. That keeps to CLAUDE.md (HealthCore is Foundation-only, any new dependency must be flagged and licence-checked) and the project's minimal-dependency, no-lock-in stance. A third-party zip package (for example ZIPFoundation) would mean a new dependency and a licence review, and it relies on zlib, which isn't a given on Linux. |
| Is backwards compatibility needed? | Auto-resolved from CLAUDE.md: **yes, for reading.** "Keep decoding every earlier version (the committed fixtures must keep passing)." Restore from Backup… and Restore Previous Data keep reading version-1 `.json` files, including the safety copies already on users' devices. Export writes only the new archive. An older app can't restore a new archive, which is already the rule for any newer format version. Since no version has shipped yet (the 0.1.0 release PR is still open and there is no TestFlight), this costs nothing in practice. Older apps' open panels only offer `.json`, so they never see the new file. |
| Does `formatVersion` go up? | Auto-resolved from CLAUDE.md: yes, to **2**. Photo fields change from base64 text to archive paths, so existing data is read differently. That is the rule's reason to bump. Version 1 stays a plain JSON file and version 2 is the archive. Within version 2, adding an optional field still doesn't bump the version. |
| How does the app tell an archive from an old JSON backup? | Assumption: by content, not extension. Zip files start with the local-header signature `PK\u{3}\u{4}`; anything else goes to the version-1 JSON path. A renamed file still restores, and the error messages stay as they are (not JSON, not a backup, damaged, newer version). |
| How are photos stored and referenced? | Assumption: each photo is a JPEG entry under `photos/`, stored without compression (JPEG is already compressed). It is named after its record so the archive is deterministic and easy to read: `photos/food-12.jpg` for a food's `thumbnail` (from the exporter's food `id`), and `photos/scan-3-front.jpg` and `photos/scan-3-panel.jpg` for the third pending scan. The JSON field (`thumbnail`, `frontPhoto`, `panelPhoto`) keeps its name and holds that path. The in-memory `HealthBackup` keeps these fields as `Data`, so HealthStore's exporter and restorer don't change. A missing or unreadable photo entry reads as no photo. The record still restores, as with any odd optional value. Content hashing (SHA-256) was ruled out because it needs CryptoKit or a new dependency, and record-based names are just as deterministic. |
| Is `backup.json` compressed? | Assumption: yes, with DEFLATE through the existing `Deflate.compress`. JSON shrinks several times over, and the compressor is deterministic, so the same backup gives the same bytes on every platform. If tests show it is too slow on a large backup, store the JSON uncompressed instead. That is still a valid zip and changes no reader. |
| What zip features does the reader accept? | Assumption: enough to read the app's own archives and the same files re-zipped by common tools (Info-ZIP `zip`, macOS Finder): stored and deflated entries, data descriptors (sizes read from the central directory), UTF-8 names, ignored extra fields and comments, and unknown entries (such as `__MACOSX/`) ignored. A single top-level folder prefix is accepted, as Finder adds one when compressing a folder. Encrypted entries, other compression methods and Zip64 are refused as damaged. CRC-32 is checked, and a mismatch means damaged. Entries are only looked up by name in memory and never extracted to disk, so path tricks such as `../` can't write anywhere. |
| What happens to the safety copies taken before each restore and Fresh Start? | Assumption: they use the new archive too (they hold the same photos), named `Safety Backup <stamp>.htbackup`. `SafetyBackupStore` lists and prunes `.json` and `.htbackup` copies together, sorted by their timestamp, so copies made before this change stay available in Restore Previous Data and count towards the newest five. |
| Is a bare `backup.json` taken out of an archive accepted? (refinement) | Assumption: yes, without photos. Its photo paths have nothing to resolve against and read as nil, as a missing optional value does (`docs/backup-format.md`: one odd value never makes the whole file unreadable). Refusing it would be stricter but would gain nothing for someone who unzipped a backup and kept only the JSON. |
| Does CSV export change? | Auto-resolved: no. CSV export writes two CSV files to a folder and never included photos (`docs/backup-format.md`). |
| Do the HealthStore exporter and restorer change? | Auto-resolved: no mapping changes. CLAUDE.md puts the format and its encoding in HealthCore (`HealthBackup`, `HealthBackupCodec`). HealthStore keeps mapping models to `HealthBackup`. Only `SafetyBackupStore` (file naming and listing) changes there. |
| Does this overlap other plans or open PRs? | Auto-resolved, see Notes: PR #160 (backup export order) changes `HealthBackupCodec` and `BackupExporter`. Plans 18 and 19 (PRs #143, #144) add optional backup fields. Plan 24 may reword backup messages. None conflict in design. Whichever lands second rebases. |

## Executive Summary

A backup is one JSON file today, and photos (food thumbnails and the two photos of each scan waiting in To Review) are base64 text inside it. Base64 makes each photo a third larger, and the whole file has to be held and parsed as one string. Photo-heavy features (scans, recipe photos in plan 18) will keep growing it.

This plan saves backups as a zip archive with the `.htbackup` extension. Inside are `backup.json` (today's JSON, with photo fields holding archive paths) and a `photos/` folder of plain JPEG files. The format version becomes 2. Restores keep reading version-1 `.json` files, including existing safety copies. The zip writer and reader are small additions to HealthCore built on its existing pure-Swift `Deflate`, so they build and test on Linux and add no dependency.

The result is smaller backups with photos at their real size. The files are still open: any unzip tool shows readable JSON and viewable photos. Older backups keep working.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A backup is one `HealthTracker Backup <date>.json` file. | A backup is `HealthTracker Backup <date>.htbackup`, a zip holding `backup.json` and `photos/`. | Issue #168. |
| Photos are base64 strings in the JSON, a third larger than the JPEG. | Photos are JPEG entries stored as they are. The JSON holds their paths. | Issue #168: base64 "could blow up significantly over time". |
| `formatVersion` is 1. | New backups are version 2. Version 1 files still restore. | CLAUDE.md: bump when data is read differently, and keep reading earlier versions. |
| The save and open panels use the plain JSON type. | They use the declared `.htbackup` type. The open panel also accepts `.json` for older backups. | So the new files can be saved and picked, and old ones still restored. |
| Safety copies are `.json` files. | New safety copies are `.htbackup`. Existing `.json` copies stay listed and restorable. | They hold the same photos, and existing copies must not be lost. |
| HealthCore has no zip support. | HealthCore has a minimal zip writer and reader on top of `Deflate`, with CRC-32. | HealthCore must build on Linux with Foundation only. No dependency is added. |

### Background

- `HealthBackupCodec.encode` returns pretty-printed, sorted-key JSON. `decode` checks the `format` marker and `formatVersion`, and throws `HealthBackupError` (`notJSON`, `notABackup`, `damaged`, `newerVersion`). Decoding is lenient per field (`c.lenient`), so one bad value doesn't fail the file.
- The only `Data` fields in `HealthBackup` are photos: `Food.thumbnail`, and `PendingScan.frontPhoto` and `panelPhoto`. They are JPEGs of at most a few hundred kilobytes (`LabelImage.thumbnailJPEG`).
- `HealthTracker/Backup/BackupFiles.swift` holds `BackupFile` (a `FileDocument` for `.json`), file names, and the UI-test folder helpers (`writeBackup`, `newestBackup`, filtered on `json`). `BackupFlow.swift` presents `fileExporter` and `fileImporter` with `.json`, and words the "Not a HealthTracker Backup" message around `.json`.
- `SafetyBackupStore` (HealthStore `BackupService.swift`) writes `Safety Backup <stamp>.json` files, keeps the newest five, and decodes them for Restore Previous Data.
- `Deflate` (HealthCore `Barcodes/Deflate.swift`) compresses deterministically and inflates any raw DEFLATE stream. The reference food generator unzips downloads with the system `unzip`, but that is a build tool and not app code.
- Tests: `BackupFormatTests` (HealthCore, with the committed `Fixtures/backup-v1.json`), `BackupTests` (HealthStore, including `theBackupCoversEveryStoredProperty`), and `BackupUITests` (export, restore, Restore Previous Data, Fresh Start through the UI-test folder).

## Architectural Approach

```mermaid
flowchart LR
    Store["HealthStore<br/>BackupExporter / BackupRestorer<br/>(unchanged mapping)"] <--> HB["HealthBackup<br/>(photos as Data)"]
    HB <--> Codec["HealthBackupCodec"]
    Codec -->|encode| Arch["BackupArchive v2<br/>backup.json + photos/*.jpg"]
    Arch --> Zip["Zip writer / reader<br/>+ CRC-32"]
    Zip --> Deflate["Deflate (existing)"]
    Codec -->|decode: starts with PK| Arch
    Codec -->|decode: otherwise| V1["Version 1 JSON path<br/>(base64 photos)"]
    App["App: BackupFile, fileExporter/Importer,<br/>UTType .htbackup"] <--> Codec
    Safety["SafetyBackupStore<br/>.htbackup + legacy .json"] <--> Codec
```

### Zip Container in HealthCore

**Objective**: Read and write zip files on Linux and Apple platforms with Foundation only.

- A small internal zip type in HealthCore, in `Backup/` or a sibling folder. **Writing** takes an ordered list of entries (name, bytes, and whether to deflate). It writes local headers, data, a central directory and the end record. Entry timestamps come from the backup's `exportedAt` (1980-01-01, the zip epoch, when it is absent), so output is deterministic. **Reading** finds the end record (searching back past any comment), walks the central directory, and returns entries by name. Sizes and CRCs come from the central directory, so entries written with data descriptors also read.
- CRC-32 (the standard IEEE polynomial, table-driven) is added next to it, and checked on every entry read.
- Supported: stored and deflated entries, UTF-8 names, extra fields skipped. Refused (as damaged): encryption, other methods, Zip64, entries whose sizes run past the data. No extraction to disk.
- `Deflate` stays where it is. It is already public within HealthCore, and moving it would only add churn.

### Version 2 Archive Layout and Codec

**Objective**: Store photos as files, keep the JSON readable, and keep every earlier version decoding.

- **Layout** (pending the first Open question, written for option (a)): `backup.json` first, deflated, then `photos/…jpg` entries, stored, in record order. `backup.json` has the same keys and conventions as version 1 (`format`, `formatVersion: 2`, sorted pretty-printed keys, millisecond dates). The one difference is that `thumbnail`, `frontPhoto` and `panelPhoto` hold a path within the archive. Readers ignore entries they don't know, so later additions stay compatible.
- **Encode**: `HealthBackupCodec.encode` returns the archive bytes. Photo `Data` values are collected into entries during JSON encoding and replaced by their paths. Names come from the record: food `id`, or the pending scan's position and side.
- **Decode**: bytes starting with the zip signature go through the archive path: find `backup.json` (at the root or under one top-level folder), check the header as today (`notABackup` if it is missing or has no marker, `newerVersion` above 2), and decode with photo paths resolved from the archive. A missing photo reads as nil. Other bytes go through today's JSON path unchanged. A bare `backup.json` taken out of an archive still restores, without its photos: its photo paths have no archive to resolve against, so they read as nil, like any missing optional value.
- `DecodedHealthBackup.formatVersion` reports 1 or 2, and re-saving still writes the current version.
- `HealthBackup.currentFormatVersion` becomes 2.

### File Type and App Wiring

**Objective**: Save, pick and name `.htbackup` files on iOS and macOS, and still accept old `.json` backups.

- `HealthTracker/Info.plist` gains a `UTExportedTypeDeclarations` entry for `ca.furrypaws.healthtracker.backup` (extension `htbackup`, conforming to `public.zip-archive` and `public.data`, description "HealthTracker Backup"). No `CFBundleDocumentTypes` unless the second Open question chooses (b). Nothing changes in `project.yml` itself, because the plist is already wired. After the change, run `xcodegen generate` on a Mac to confirm the project still generates.
- A `UTType.healthTrackerBackup` constant in the app target. `BackupFile` writes that type. `fileExporter` uses it. `fileImporter` for restore allows `[.healthTrackerBackup, .json]`.
- `BackupFiles`: `writeBackup` uses the `htbackup` extension, and `newestBackup` (UI tests) looks for `htbackup`. The "Not a HealthTracker Backup" message names the new file type and older `.json` backups, for example "Choose a backup saved with Export Backup (a .htbackup file, or .json from an earlier version)."
- `SafetyBackupStore` writes `.htbackup`, lists both extensions sorted by timestamp, prunes across both, and decodes each through `HealthBackupCodec.decode`. The file-name loop that keeps new names after the newest compares timestamps, not whole file names, so a `.json` copy and an `.htbackup` copy order correctly.

### Tests and Fixtures

**Objective**: Prove the archive round-trips, reads files made by other tools, and leaves version 1 intact.

- **HealthCore (Linux)**:
  - Zip round trip, including empty entries and many entries.
  - CRC-32 against known vectors.
  - A committed archive made by Info-ZIP `zip` (deflated JSON, one stored JPEG, a top-level folder) reads correctly.
  - A flipped byte reads as damaged.
  - An archive without `backup.json` is `notABackup`.
  - A missing photo entry gives a nil photo and the rest restores.
  - A bare version-2 `backup.json` restores without photos.
  - Encoding is deterministic: decoding the committed version-2 fixture and encoding it again reproduces the fixture's bytes, so the fixture also checks the writer.
  - A size check: a backup with photos is close to the photo bytes plus the compressed JSON, not four thirds of the photos.
  - A committed `Fixtures/backup-v2.htbackup` (tiny JPEGs, a few records) decodes to known values, and `backup-v1.json` still decodes unchanged.
  - The fixture helper accepts an extension.
- **HealthStore (Mac and CI)**: the existing round trips go through the archive, including thumbnails and pending scan photos. `SafetyBackupStore` lists, restores and prunes a mix of `.json` and `.htbackup` copies.
- **UI tests (CI)**: `BackupUITests` export and restore through the UI-test folder with the new extension. The export confirmation and the not-a-backup message are captured as screenshots (see Success Criteria).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Hand-written zip code has edge-case bugs**: wrong offsets or flags would make files other tools can't open, or files the app can't read back.
    - **Mitigation**: Keep to the documented basics (PKWARE APPNOTE, no Zip64). Test against an Info-ZIP-made fixture, and in Self Validation check the app's output with `unzip -t` and Python's `zipfile`. CRC is checked on every read.
- **`Deflate.compress` is slow on a large `backup.json`**: export and every safety copy compress the JSON.
    - **Mitigation**: Time a synthetic multi-year backup in a test. If it is too slow, store the JSON uncompressed (still a valid zip, no reader change).
- **Malformed or hostile archives**: huge declared sizes or overlapping entries.
    - **Mitigation**: Bounds-check every offset and size against the data, refuse anything inconsistent as damaged, and never write entries to disk.
- **Custom UTType behaviour differs between iOS and macOS**: the save panel might not add the extension, or Files might not show the type.
    - **Mitigation**: Declare the exported type with `public.zip-archive` conformance, and check save and open on a Mac and in the iOS Simulator (the UI-test folder bypasses the panels, so CI doesn't cover this).
</details>

<details>
<summary>Implementation Risks</summary>

- **Whole archive held in memory**: export and restore read and build the full file in memory, as they do today with the JSON.
    - **Mitigation**: Photos are at most a few hundred kilobytes each, and the archive is smaller than today's base64 file, so memory use goes down. Streaming is not needed now.
- **Breaking version-1 restores or existing safety copies**: users would lose access to backups made before this change.
    - **Mitigation**: `backup-v1.json` stays and its test is unchanged. A HealthStore test restores from a store that holds only `.json` safety copies.
- **Conflicts with in-flight backup PRs** (#160, #143, #144) on the same files.
    - **Mitigation**: Their changes are orthogonal (sort keys, new optional fields). Rebase whichever lands second and re-run `swift test`. See Notes.
- **App and UTType code can't be built on Linux**.
    - **Mitigation**: Keep the app changes small. Verify them in CI and on the Mac VM, and say so in the PR body.
</details>

## Success Criteria

### Primary Success Criteria

1. Export Backup… saves `HealthTracker Backup <date>.htbackup`, a zip that standard tools open. It holds `backup.json` with `formatVersion` 2 and every photo as a JPEG under `photos/`, with no base64.
2. Restore from Backup… restores the new archive, a version-1 `.json` backup, and an archive re-zipped by Info-ZIP or Finder. Newer-version, damaged and non-backup files get today's messages.
3. Restore Previous Data lists and restores safety copies of both kinds, and keeps the newest five across both.
4. `swift test` passes in `Packages/HealthCore` on Linux, including the committed version-1 and version-2 fixtures. HealthStore tests and `BackupUITests` pass in CI.
5. No new package dependency. HealthCore still imports Foundation only.
6. Screenshots from `BackupUITests` show the export confirmation naming the `.htbackup` file and the updated "Not a HealthTracker Backup" message, on iOS and macOS. Both meet the Demo Readiness checklist in `POST_EXECUTION.md` (the screens need these two states, using the existing `-seed-sample-data` data).

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the zip, codec and fixture tests pass.
2. Run `unzip -l` and `unzip -t` on the committed `Packages/HealthCore/Tests/HealthCoreTests/Fixtures/backup-v2.htbackup`. It is the codec's own output, as the determinism test proves. Confirm `backup.json` and `photos/*.jpg` are listed and test OK. Confirm `python3 -I -c 'import zipfile,sys; z=zipfile.ZipFile(sys.argv[1]); print(z.testzip())' <file>` prints `None`. Run `file` on an extracted photo and confirm it reports JPEG.
3. Extract `backup.json` and confirm `jq '.formatVersion'` is `2`, and that photo fields are `photos/…` paths, not base64.
4. Make an archive from the extracted files with `zip -r -X` (inside a top-level folder) and confirm the decode test path reads it with the same values.
5. Compare sizes for the same sample: the version-1 JSON encoding against the archive. Confirm the archive is smaller and photos aren't inflated by a third.
6. On the Mac VM or in CI: run the HealthStore tests and `BackupUITests`. Export from Settings > Data on macOS and in the iOS Simulator, and confirm the save panel shows a `.htbackup` name. Restore that file, an older `.json` backup, and Restore Previous Data with a pre-existing `.json` safety copy.
7. Attach the screenshots from step 6 to the PR, as `POST_EXECUTION.md` describes.

## Documentation

- `docs/backup-format.md`:
  - Describe the archive: extension, layout, entry compression, the photo path fields, and that readers ignore unknown entries.
  - Update `formatVersion` to 2.
  - Keep a short "Version 1" section saying it is a single JSON file with base64 photos and is still read.
  - Mention the version-2 fixture.
- README "Backup and export": the export file name and type, a note that any unzip tool opens it, restore accepting older `.json` backups, and safety copies in the new format.
- CLAUDE.md "Backups": add that the archive container (the zip writer and reader, and CRC-32) lives in HealthCore without dependencies, that photos are archive entries and not base64, and that the version-1 JSON and version-2 archive fixtures must both keep passing. No AGENTS.md exists, so nothing else needs updating.

## Resource Requirements

### Development Skills

Swift and Foundation byte handling, the zip file format (PKWARE APPNOTE basics), Swift Testing, SwiftUI `fileExporter`/`fileImporter` and UTType declarations.

### Technical Infrastructure

The Linux VM for HealthCore, with `zip`, `unzip` and `python3` (already installed) for interop checks. CI or the Mac VM (`utm-mac-1`) for HealthStore, app and UI tests. No new packages.

## Integration Strategy

HealthStore's model mapping is untouched. The format change is confined to `HealthBackupCodec` and the new zip code in HealthCore, the file naming in `SafetyBackupStore`, and the app's file type wiring. CloudKit, Health sync and the SwiftData schema aren't affected.

## Notes

### Ordering With Other Plans

- **Lands after:** PR #160 (`fix(backup)`: export order by millisecond), recommended. It edits `HealthBackupCodec` and `BackupExporter` and is small, so rebasing this plan on it is easier than the reverse.
- **No required order (whichever lands second rebases):**
  - Plan 18 (recipe photo and rating, PR #143) and plan 19 (recipe import, PR #144): both add optional fields to `HealthBackup`, `docs/backup-format.md` and the backup tests. Plan 18's recipe photo reuses `Food.thumbnail`, so it becomes a `photos/` entry here with no extra work.
  - Plan 25 (generated demo data, PR #150): uses Fresh Start and safety copies through `BackupService`. Its behaviour doesn't change.
- **Lands before:** plan 24 (UI text review), by convention: it reviews the reworded backup messages.
- Not in scope: opening `.htbackup` files from Finder or Files (unless chosen), CSV changes, encryption, incremental backups, and moving `Deflate`.

### Change Log

- 2026-12-05: Plan created from issue #168 without the user. Two rows are left **Open — needs user**: the archive's inner layout and opening files from Finder or Files.
- 2026-12-05 (refinement): A bare version-2 `backup.json` now restores without photos instead of being refused, which removes a special case. The committed version-2 fixture now doubles as a writer check (re-encoding reproduces its bytes), and Self Validation runs `unzip` and `zipfile` on it rather than on an unnamed helper's output. Added the zip-epoch fallback for entry timestamps when `exportedAt` is absent, and the in-memory risk.

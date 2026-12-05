---
id: 2
group: "healthcore"
dependencies: [1]
status: "pending"
created: 2026-12-05
skills:
  - swift
  - file-formats
complexity_score: 6
complexity_notes: "Encoding swaps photo Data for archive paths without changing the shared HealthBackup model or the HealthStore mapping, and the decoder must keep version 1 reading unchanged."
execution_profile: "demanding"
---
# Version 2 backup archive in HealthBackupCodec

## Objective
`HealthBackupCodec.encode` writes a version-2 `.htbackup` zip (`backup.json` deflated first, then `photos/*.jpg` stored), and `decode` reads both that archive and version-1 JSON, with committed fixtures proving both.

## Skills Required
swift, file-formats

## Acceptance Criteria
- [ ] `HealthBackup.currentFormatVersion == 2`. `backup.json` has the same keys and conventions as v1 (sorted, pretty, ms dates). `thumbnail`, `frontPhoto` and `panelPhoto` hold `photos/food-<id>.jpg`, `photos/scan-<n>-front.jpg` and `photos/scan-<n>-panel.jpg` (n is the 1-based position in `pendingScans`).
- [ ] Decode: data starting with `PK\u{3}\u{4}` takes the archive path: find `backup.json` at the root or under one top-level folder (ignore `__MACOSX/` and unknown entries); missing is `notABackup`; zip damage is `damaged`; a version above 2 is `newerVersion`. Photo paths resolve from the archive; a missing entry gives a nil photo. Other data takes the v1 JSON path unchanged (base64 photos). A bare v2 `backup.json` decodes with nil photos.
- [ ] `DecodedHealthBackup.formatVersion` reports 1 or 2; decoded backups carry `formatVersion = 2`.
- [ ] Committed `Tests/HealthCoreTests/Fixtures/backup-v2.htbackup` (tiny JPEGs, a few records) decodes to known values, and decoding then encoding reproduces its bytes exactly. A committed Info-ZIP re-zip of it (inside a top-level folder) decodes to the same backup. `backup-v1.json` tests stay unchanged and passing. The fixture helper accepts an extension.
- [ ] Tests: flipped byte is damaged; archive without `backup.json` is notABackup; missing photo gives nil and the rest restores; size check (archive with photos well under 4/3 of photo bytes plus JSON); a synthetic multi-year backup encodes in acceptable time (if deflating the JSON is too slow, store it).
- [ ] `cd Packages/HealthCore && swift test` passes, no warnings. `unzip -t` and Python `zipfile` accept the v2 fixture; `jq .formatVersion` of its `backup.json` is 2.

## Technical Requirements
Foundation only. `HealthBackup` keeps photos as `Data` (no HealthStore mapping change). Entry timestamp is `exportedAt` (zip epoch if nil). Plan 40 must be able to use `ZipArchive` unchanged, so keep everything backup-specific in the codec.

## Input Dependencies
Task 1's `ZipArchive` and `CRC32`. Existing `HealthBackupCodec.swift`, `HealthBackup.swift`, `BackupFormatTests.swift`, `Fixtures/backup-v1.json`.

## Output Artifacts
Updated `HealthBackupCodec.swift` and `HealthBackup.swift`, new fixtures, tests in `BackupFormatTests.swift`.

## Implementation Notes
<details>
Approach: keep `HealthBackup`'s Codable for v1. For v2, pass a photo context through `JSONEncoder.userInfo` / `JSONDecoder.userInfo`. When encoding in archive mode, `Food` and `PendingScan` encode a photo as a path string (the context assigns the name and collects the `Data`); when decoding in archive mode they read a path string and resolve it against the archive entries (nil if missing or not a string). In v1 mode, behaviour is today's base64. Food photo names use the exporter's food `id` sanitised to `[A-Za-z0-9._-]`, falling back to the food's index if the id is nil, unsafe or duplicated, so names are unique and deterministic. Note the encoder needs a class-based context (reference type) to collect photos, made Sendable-safe (e.g. a final class with a lock, or `@unchecked Sendable` with a comment, used only within one call).

Version and marker checks for an archive: decode `Header` from `backup.json`; not JSON or no marker is notABackup; version check as today. Bare `backup.json` with `formatVersion` 2 through the JSON path: photos are path strings with no archive, so they read as nil (the lenient decoder must not fail the record).

Fixtures: add a test guarded by an env var (e.g. `WRITE_BACKUP_FIXTURES=1`) that encodes a known backup (two foods, one with a tiny valid JPEG thumbnail, a meal with an entry, a weight, a pending scan with both photos) and writes `backup-v2.htbackup`. Then unzip it into `/tmp/x/HealthTracker Backup/` and `zip -r -X` the folder to a committed `backup-v2-infozip.zip`. Check how `Package.swift` exposes Fixtures to tests.

Self validation (record outputs in the task): `unzip -l`, `unzip -t`, Python `zipfile.testzip()` prints None, `file` on an extracted photo reports JPEG, `jq '.formatVersion'` is 2, sizes v1 vs v2 for the same sample.

Test philosophy: write a few tests, mostly integration. Test custom logic, edge cases and error conditions; don't test framework behaviour; combine related scenarios.
</details>

---
id: 6
group: "docs"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Document the archive format

## Objective
Update `docs/backup-format.md`, README "Backup and export" and CLAUDE.md "Backups" for the version-2 archive and opening backups from Finder and Files.

## Skills Required
technical-writing

## Acceptance Criteria
- [x] `docs/backup-format.md`: extension and layout (`backup.json` deflated, `photos/*.jpg` stored, naming), photo fields hold archive paths, readers ignore unknown entries and accept one top-level folder, `formatVersion` 2, a short "Version 1" section (single JSON, base64 photos, still read), the v2 fixture mentioned.
- [x] README "Backup and export": `.htbackup` file name and type, any unzip tool opens it (rename to `.zip`, since double-clicking opens HealthTracker), opening from Finder or Files shows the restore confirmation, restore accepts older `.json`, safety copies use the new format.
- [x] CLAUDE.md "Backups": `ZipArchive` and CRC-32 are format-neutral in `Sources/HealthCore/Archive/` with no dependency; opened files arrive through `RootView`'s `onOpenURL` and restore only after the confirmation; photos are archive entries, not base64; both the v1 JSON and v2 archive fixtures must keep passing.
- [x] `grep -n "htbackup" docs/backup-format.md README.md CLAUDE.md` shows each file updated.

## Technical Requirements
Match the documents' existing plain style and spelling.

## Input Dependencies
Task 2 (final naming and layout).

## Output Artifacts
`docs/backup-format.md`, `README.md`, `CLAUDE.md`.

## Implementation Notes
<details>
Read each section first and edit in place; don't restructure unrelated sections.
</details>

---
id: 6
group: "docs"
dependencies: [3, 4]
status: "completed"
created: 2026-12-03
skills:
  - technical-writing
complexity_score: 2
---
# Document the backup format, the commands and the rules

## Objective
Write `docs/backup-format.md`, a README "Backup and export" section, and the CLAUDE.md rules.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] `docs/backup-format.md` documents the JSON fields, units, dates, links between foods and entries, version rules, and the CSV columns.
- [ ] README "Backup and export": what's exported, where the commands are, what restore replaces, the safety backup and Restore Previous Data, the CloudKit caveat; the two-device checklist gains "restore a backup on one device and confirm the other matches".
- [ ] CLAUDE.md: Restore from Backup is the recorded shortcut exception; every schema change extends the backup format (the completeness test enforces it); format and CSV live in HealthCore; adding an optional field doesn't bump `formatVersion` and the decoder keeps reading every earlier version.
- [ ] `grep -n "backup" CLAUDE.md README.md docs/backup-format.md` shows the new sections.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown only.

## Input Dependencies
Tasks 3 and 4 (field names and command names).

## Output Artifacts
Docs.

## Implementation Notes
<details>

- Keep it short and factual; match the README's existing voice.
</details>

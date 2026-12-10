---
id: 6
group: "docs"
dependencies: [1, 2]
status: "completed"
created: 2026-12-09
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Update README, UI text glossary and CLAUDE.md for the new Settings

## Objective
Make every documented Settings path and glossary term match the new panes and names.

## Skills Required
Technical writing, following `docs/ui-text.md`'s voice.

## Acceptance Criteria
- [x] README.md: Settings > Data → Settings > Backup & Restore. Settings > Profile and Settings > Weight Goal (and "below Daily Goal") → Settings > My Goals, describing the new order (Profile, Weight Goal, Daily Calorie Goal). Settings > Sync → About's "iCloud Sync: Off" in builds without iCloud (CloudKit builds show no iCloud status). The credits line: Settings > About > Food Data Sources on both platforms, plus Help > Food Data Sources (no Food Data tab). Sample data: Settings > Backup & Restore > Developer on both platforms.
- [x] docs/ui-text.md: glossary rows for **My Goals**, **Daily Calorie Goal** (its field is the Daily Goal; not "Calorie Goal" as a header) and **Backup & Restore** (not "Data"). The Profile and Maintenance rows name My Goals.
- [x] CLAUDE.md: "Settings > Developer > Sample Data" → "Settings > Backup & Restore > Developer > Sample Data".
- [x] Verification: `grep -rn "Settings > Data\|Settings > Sync\|Settings > Profile\|Settings > Weight Goal\|Settings > Food Data\|Settings > Developer" README.md docs CLAUDE.md` prints nothing.

## Technical Requirements
Markdown only.

## Input Dependencies
Tasks 1 and 2: the final names and order.

## Output Artifacts
Updated README.md, docs/ui-text.md and CLAUDE.md.

## Implementation Notes
<details>
<summary>Details</summary>

- Run `grep -n "Settings" README.md` to find every path. Lines ~62, 66, 70, 164, 178, 183, 196, 229–238, 265, 313 name Settings paths. Keep Settings > Apple Health, Settings > Reminders and Settings > Units, which still exist.
- Line 164 ("Settings > Sync shows the account status") becomes: CloudKit builds show no sync status in Settings; builds without iCloud show "iCloud Sync: Off" in Settings > About.
- Glossary table format: `| Term | Meaning | Not |`. Keep sentences short.
</details>

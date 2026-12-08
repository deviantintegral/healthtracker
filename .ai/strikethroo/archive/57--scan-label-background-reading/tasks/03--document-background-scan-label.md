---
id: 3
group: "scan-label-background"
dependencies: []
status: "completed"
created: 2026-12-08
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Document background reading for Scan Label

## Objective
Update README and CLAUDE.md for Scan Label from Foods reading in the background.

## Skills Required
Technical writing in the repo's existing voice (short, plain sentences; the spelling README already uses).

## Acceptance Criteria
- [ ] README "Label scanning": Read Label from Foods (Scan Label, and on the Mac File > New Food from Photos…, drop and paste) queues the photos and closes the sheet; the draft waits in To Review. Add Food reads right away. The plan 56 early-work paragraph applies to Add Food only.
- [ ] README Privacy paragraph: Scan Label photos from Foods are stored (2048 px), synced and in backups until reviewed or dismissed, as barcode scans' are; only Add Food's are dropped when the sheet closes.
- [ ] README data model (`PendingScan`) and "To Review": no longer barcode-only; scans are read one at a time, oldest first; after Read Label, Foods clears a search or favourites filter that hides To Review and scrolls to the new scan.
- [ ] CLAUDE.md: one rule next to the label scanning bullets: Scan Label from Foods queues through `PendingScan.queue` and `PendingScanRunner` and never reads in the sheet; only Add Food reads right away.
- [ ] `grep -n -i 'barcode' README.md` around To Review and `PendingScan` shows no stale barcode-only claims.

## Technical Requirements
`README.md`, `CLAUDE.md`. No code.

## Input Dependencies
None (the behaviour is defined in the plan).

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Read plan 57 (`.ai/strikethroo/plans/57--scan-label-background-reading/plan-57--scan-label-background-reading.md`), its Documentation section and Plan Clarifications. Find the README sections with `grep -n '^#' README.md` and `grep -n -i 'to review\|PendingScan\|privacy\|early' README.md`. Keep edits minimal and in the existing style. CLAUDE.md bullets are long single lines; match that. No test is warranted (docs only).
</details>

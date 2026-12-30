---
id: 7
group: "docs"
dependencies: [3, 4, 5]
status: "completed"
created: 2026-12-29
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Document protein and sodium goals

## Objective
Update the pages the plan's Documentation section lists, except the backup format (task 3) and the seeds (task 6).

## Skills Required
technical-writing

## Acceptance Criteria
- [x] `docs/guide/goals.md`, `tour.md`, `backup.md`, `icloud.md`, `docs/ui-text.md`, `docs/architecture.md` and `AGENTS.md` are updated as the plan lists.
- [x] Every claim matches the code. `git diff --stat` shows small edits to shared files.
- [x] `git grep -n "newest is" docs/architecture.md` names SchemaV18.

## Technical Requirements
`docs/writing-guide.md` and `docs/ui-text.md`.

## Input Dependencies
The finished behaviour.

## Output Artifacts
Documentation.

## Implementation Notes
<details>
<summary>Details</summary>

- goals.md: how to set and clear each goal, what the rows say, and what an incomplete total means. Say that the app never suggests an amount. No type names.
- AGENTS.md: `NutrientGoal.set` in "Per-day records" and "Goals", the HealthCore owners, never suggest an amount, never "under limit" on an incomplete total, `NutrientGoal` in `SetupHold`'s list, and version 4 in "Backups". Keep edits small: plan 92 edits this file too.

</details>

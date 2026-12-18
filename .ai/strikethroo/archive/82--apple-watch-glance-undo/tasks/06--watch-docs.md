---
id: 6
group: "docs"
dependencies: [3, 4, 5]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Document the watch undo, gauge and waiting states

## Objective
Update README and CLAUDE.md for the watch changes.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README "Apple Watch": the Today bullet describes the gauge, the "eaten · goal" line and the two waiting states; the Log bullet describes Undo (last food only, until another log, a relaunch or the next day; "Deleted"; an old request says to delete it on the iPhone); the logging paragraph says undos, like logs, are written by the iPhone and don't join a window's undo history.
- [ ] CLAUDE.md's Apple Watch bullet lists the undo request among the HealthCore message formats and says the iPhone applies it through `WatchLogRequest.apply` inside `edit(undoManager: nil)`.
- [ ] `git diff --stat` shows only README.md and CLAUDE.md for this task.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`README.md`, `CLAUDE.md`.

## Input Dependencies
Tasks 3, 4 and 5 (final behaviour and wording).

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Keep the README's existing tone and length; replace sentences rather than appending paragraphs. Use the strings as implemented, not as drafted in the plan.
</details>

---
id: 8
group: "docs"
dependencies: [4, 5, 6]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Update README, CLAUDE.md and the UI text glossary

## Objective
Document plan 70's behaviour and rules. Plan 70, "Documentation".

## Skills Required
Technical writing in the project's voice.

## Acceptance Criteria
- [ ] README "Quick logging": search covers My Foods and Reference Foods ("Search All Foods", My Foods first); Add Food stays open and confirms each log with Undo; the quick-log button on Recent and Favourites; rows show the amount and energy they'd log; the destination subtitle.
- [ ] README "Logging meals": New Food and Quick Calories (if shipped) from Add Food's no-results view; Undo after deleting a logged food on iPhone.
- [ ] CLAUDE.md: a recorded exception that Add Food's quick-log buttons and Done have no menu command or shortcut (they act within a modal dialog; Done has Escape, Undo is Edit > Undo); and that Add Food logs only through the shared HealthStore helper from task 2.
- [ ] `docs/ui-text.md`: "Search All Foods" and "Done" glossary rows, and the banner wording ("Logged Oats", "Deleted Banana") if not covered.
- [ ] `git diff --stat` shows only README.md, CLAUDE.md and docs/ui-text.md for this task.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Follow `docs/ui-text.md` style; keep README entries short.

## Input Dependencies
Tasks 4–6 (final names and identifiers).

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Place the CLAUDE.md exception next to the other "Recorded exception" lines under the Mac-assed bullet. Name the helper by its final name from task 2.
</details>

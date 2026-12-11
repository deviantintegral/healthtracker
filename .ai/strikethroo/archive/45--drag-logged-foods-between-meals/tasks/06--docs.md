---
id: 6
group: "docs"
dependencies: [4]
status: "completed"
created: 2026-12-09
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# README and CLAUDE.md for drag and drop

## Objective
Document dragging foods between meals in README and name drag and drop in CLAUDE.md's move/paste rule.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README.md "Quick logging": one bullet saying logged foods can be dragged onto another meal on the same day (saved or empty) to move them, or Option-dragged to copy them, several at once where foods can be selected, with Undo; and that Cut, Copy and Paste do the same from menus and the keyboard.
- [ ] CLAUDE.md: the rule naming `Meal.moveIn` and `Meal.paste(_:)` mentions drag and drop alongside Siri and Paste.
- [ ] Text follows `docs/ui-text.md` terms; only README.md and CLAUDE.md change.

## Technical Requirements
Keep CLAUDE.md edits minimal (one clause).

## Input Dependencies
Task 4 (final behaviour).

## Output Artifacts
Updated README.md and CLAUDE.md.

## Implementation Notes
<details>
Find the section with `grep -n "Quick logging" README.md`. Match the README's existing bullet style. In CLAUDE.md, the rule starts "Re-logging and pasting create entries only through `FoodEntry.relog`…"; add drag and drop where it lists what moves entries through `Meal.moveIn`.
</details>

---
id: 8
group: "docs"
dependencies: [3, 4]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Document Quick Calories in CLAUDE.md, README and ui-text.md

## Objective
Record the new rules and wording where future work looks (plan: "Documentation and test map").

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] `CLAUDE.md`: a Quick Calories bullet (an entry with no Food and `isQuickCalories`; rules in HealthCore's `QuickCalories` and `SpokenQuickCalories`; create only through `FoodEntry.logQuickCalories` or Siri's `FoodEntry.log`; edit only through `FoodEntry.setQuickCalories`; `relog` keeps the flag; never create a Food for it); `setQuickCalories` added to the Health "edit synced records only through helpers" list and `logQuickCalories` to the HealthIntents helper list; "Intents never estimate or create Foods" amended: an item that states its energy logs a quick entry.
- [ ] `README.md` "Quick logging" and "Siri and Shortcuts" describe Quick Calories, the ⌥⌘E command and the phrase.
- [ ] `docs/ui-text.md` glossary row: Quick Calories (form and Add Food button; commands "Log Quick Calories…"; the field is "Energy"); don't use "Quick Add", "Calories Only".
- [ ] `grep -n "Quick Calories" CLAUDE.md README.md docs/ui-text.md` shows each file.

## Technical Requirements
Canadian English, concise, matching existing bullets.

## Input Dependencies
Tasks 3 and 4 (final helper names).

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
- `docs/backup-format.md` is updated by task 2.
</details>

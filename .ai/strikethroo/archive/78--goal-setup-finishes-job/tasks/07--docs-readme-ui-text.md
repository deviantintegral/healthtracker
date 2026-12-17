---
id: 7
group: "docs"
dependencies: [2, 3, 4]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# README and ui-text glossary updates

## Objective
Document the new welcome pages, warnings, gentler date and optional date rows.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README "Welcome and tips": Profile page with Current Weight (from Apple Health when connected), Weight Goal page with result, Use This Goal and Daily Goal, "Step N of M", Show Tips on the last page, Skip/Done.
- [ ] README weight goal section: the warning row and Change Target Date; Birth Date and Target Date rows save only once picked.
- [ ] `docs/ui-text.md`: Welcome, Profile (also a welcome page), Target Date (Add, Remove Target Date, Change Target Date to …), Current Weight, and a Warnings entry with the exact sentences.
- [ ] `grep -n "Show Tips toggle" README.md` no longer places it on the first page.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Follow `docs/ui-text.md`'s own style rules.

## Input Dependencies
Final wording from tasks 2–4.

## Output Artifacts
Updated README.md and docs/ui-text.md.

## Implementation Notes
<details>
No CLAUDE.md change: its weight-goal rule already names the writers the welcome uses.
</details>

---
id: 12
group: "docs"
dependencies: [7, 8, 9, 10]
status: "completed"
created: 2026-12-09
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Document the weight goal

## Objective
Update README, `docs/ui-text.md` and CLAUDE.md for the weight goal.

## Skills Required
Technical writing in the project's voice.

## Acceptance Criteria
- [ ] README: a "Weight goal" section (goal, recommendation, projection, maintenance estimate, warnings, where it appears); "Data model" adds `WeightGoal` and `UserProfile`; "Health integration" covers the read-only date of birth, sex and height permissions; "Backup and export" covers the two fields; "Apple Watch" covers the goal line.
- [ ] `docs/ui-text.md` glossary: Weight Goal, Goal Weight, Target Date, Projected Date, Maintenance, Use This Goal, Goal Reached, and the warning wording, matching the shipped strings (grep the app).
- [ ] CLAUDE.md gains the plan's one convention line, with the real type names.
- [ ] `grep -n "Weight goal\|WeightGoal" README.md CLAUDE.md docs/ui-text.md` shows the additions.

## Technical Requirements
`README.md`, `docs/ui-text.md`, `CLAUDE.md`.

## Input Dependencies
Tasks 7–10 (final strings).

## Output Artifacts
Documentation.

## Implementation Notes
<details>
- CLAUDE.md line: "Weight goal maths (maintenance estimate, recommendation, projection, warnings) lives in HealthCore's goal planner; write the goal and profile only through their HealthStore helpers; screens only draw the planner's result."
</details>

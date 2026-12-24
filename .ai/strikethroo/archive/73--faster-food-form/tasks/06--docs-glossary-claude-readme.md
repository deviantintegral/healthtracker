---
id: 6
group: "docs"
dependencies: [4]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Document More Nutrients, Show Food and the new rules

## Objective
Update the glossary, CLAUDE.md and README for plan 73's changes.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] `docs/ui-text.md` glossary: "More Nutrients" (the food form's collapsed nutrients; don't use "Other Nutrients", "Advanced") and "Show Food" (opens a food you already have from New Food's duplicate row).
- [ ] `CLAUDE.md`: the nutrient rule says to choose whether the food form always shows a new nutrient (the exhaustive switch in HealthCore forces it); the duplicate rule says New Food from Foods also checks, offering only Show Food.
- [ ] `README.md` "Duplicate Foods": one sentence that New Food points out a food you already have, with Show Food.
- [ ] `git diff --stat` shows only these three files for this task.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown edits only.

## Input Dependencies
Task 4 (final names of the property and button).

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Keep each addition to one or two sentences, in the files' existing voice (Canadian English, plain words). Use the actual HealthCore property name chosen in task 1.
</details>

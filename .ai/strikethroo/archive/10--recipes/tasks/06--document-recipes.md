---
id: 6
group: "docs"
dependencies: [3]
status: "completed"
created: 2026-12-04
skills:
  - technical-writing
complexity_score: 2
---
# Document recipes

## Objective
Document recipes in README.md (data model, two-device sync checklist) and CLAUDE.md (writes go through `RecipeStore`; recipe maths and graph rules live in HealthCore).

## Skills Required
Technical writing.

## Acceptance Criteria
- [x] README "Data model" explains recipes: a Food with ingredients, derived per-serving nutrition, nested recipes and loop detection, snapshots keep history, deleted ingredients.
- [x] README two-device checklist has a recipe step.
- [x] CLAUDE.md has the `RecipeStore` and HealthCore conventions.
- [x] `grep -n RecipeStore CLAUDE.md README.md` shows both.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown only.

## Input Dependencies
Task 3's API names.

## Output Artifacts
Updated README.md and CLAUDE.md.

## Implementation Notes
<details>

- The iPad CI step already exists (plan 6); only mention that it now also runs `RecipeTests` if the README lists those tests.
</details>

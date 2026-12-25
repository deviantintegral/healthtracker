---
id: 5
group: "docs"
dependencies: [2, 3, 4]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Document quicker recipes

## Objective
Update README "Recipes" and the CLAUDE.md Recipes bullet for plan 76, and confirm the UI test map needs no change.

## Skills Required
Technical writing.

## Acceptance Criteria
- [x] README "Recipes" says imported lines offer a suggested food, lines without an amount go to the method, and a shared recipe you already have can be opened instead of imported (renamed import otherwise).
- [x] CLAUDE.md's Recipes bullet adds that the suggestion rule lives in `IngredientMatcher.suggestion` and Save's reasons in `RecipeSaveCheck`, so views don't re-derive them.
- [x] `.github/scripts/ui-test-selection.sh --check` reports no unmapped path for the plan's changed files.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`README.md`, `CLAUDE.md`, `.github/scripts/ui-test-selection.sh`. Follow `docs/ui-text.md` names for UI strings quoted.

## Input Dependencies
Tasks 2–4 (final names and strings).

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Keep each addition to one or two sentences, in the files' existing style (Canadian English). Don't touch `docs/backup-format.md`: no format change.
</details>

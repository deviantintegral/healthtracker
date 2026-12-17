---
id: 8
group: "docs"
dependencies: [3, 4, 6]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Document Undo, the food-in-use confirmation and the discard guard

## Objective
Update README, CLAUDE.md and `docs/ui-text.md` for the new behaviour and the rules future features must follow.

## Skills Required
Technical writing (Canadian English, the project's plain style).

## Acceptance Criteria
- [ ] README: a short paragraph near the iOS shell description (line ~11): on iPhone and iPad a banner offers Undo after a delete or destructive edit; deleting a food a recipe or the log uses asks first (all platforms); the food form, recipe editor, scan review and recipe import ask before discarding changes. The To Review paragraph (~406) mentions the banner after a dismiss.
- [ ] CLAUDE.md: one convention bullet: iOS deletes and destructive edits offer Undo through the shared banner and `.undoBanner` (plan 70's undo guard; extend plan 70's bullet if it added one rather than adding a second), recorded through `ModelContext.edit(undoManager:_:)` with an action name; Foods deletes go through the food-in-use confirmation (`RecipeStore.deletionImpact`, HealthCore `FoodDeletionImpact`); forms holding more than a value or two use `guardsUnsavedChanges`.
- [ ] `docs/ui-text.md`: glossary or examples for "Discard Changes" / "Keep Editing", the banner's "Undo", and the "Deleted …" message pattern.
- [ ] `git diff --stat` shows only README.md, CLAUDE.md and docs/ui-text.md for this task.

## Technical Requirements
Match the final strings in the code (tasks 3–6); quote them exactly.

## Input Dependencies
Tasks 3, 4, 6.

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Keep each addition to a few sentences; README paragraphs are dense prose, CLAUDE.md bullets name types and helpers. Don't restate the plan.
</details>

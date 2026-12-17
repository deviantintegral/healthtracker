---
id: 6
group: "unsaved-changes"
dependencies: [5]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Unsaved-changes guard, recipe editor and recipe import

## Objective
Apply `guardsUnsavedChanges` to the recipe editor, Import Recipe (link or photos) and the shared recipe file review, each with its own dirty rule.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] `RecipeEditor`: a new `isDirty` comparing the form's state (name, servings, cooked weight, ingredients with their food and amount, method, source link, photo, rating) with what it opened with; true from the start when opened with an import. Titles "Discard this new recipe?" / "Discard your changes to this recipe?". The existing `hasUnsavedChanges` (Share gating) is unchanged.
- [ ] A blank New Recipe closes at once on Cancel.
- [ ] `RecipeImportSheet`: dirty once a link, text or photo is entered, or while reading; title "Discard this import?". After it hands over to the editor, the editor's rule applies.
- [ ] `RecipeImportReviewSheet`: dirty once a food choice changes from what it opened with; title "Discard this import?".
- [ ] Mac VM `build` passes (75 = no VM).

## Technical Requirements
- Snapshot the opened state in `init`/`onAppear` once, as a small `Equatable` value, rather than comparing field by field in several places.

## Input Dependencies
Task 5's modifier.

## Output Artifacts
Guarded recipe and import sheets.

## Implementation Notes
<details>
- `HealthTracker/Foods/RecipeEditor.swift`: `hasUnsavedChanges` ~106 (leave it), Cancel ~175, `init(recipe:imported:start:undoManager:)` ~75. A recipe started from a meal (`RecipeStart`, Log's "Save as Recipe") opens pre-filled: treat it as dirty from the start too, like an import, since closing loses the prefilled ingredients. (Coordinator choice consistent with the plan's rule "opens with unsaved work".)
- `HealthTracker/RecipeImport/RecipeImportSheet.swift`: Cancel ~65 (also cancels `task`).
- `HealthTracker/Sharing/RecipeImportReviewSheet.swift`: Cancel ~106; food choices in `FoodChoiceRow` ~248.
- Read the plan's "Guard unsaved changes" section.
</details>

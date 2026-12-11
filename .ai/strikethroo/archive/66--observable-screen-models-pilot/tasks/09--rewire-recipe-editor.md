---
id: 9
group: "pr-2-recipe-editor"
dependencies: [8]
status: "pending"
created: 2026-12-10
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "Heavily used 800-line screen and the SwiftData adapter with its live-label app test; kept whole because the adapter and the view change can't be verified apart."
execution_profile: "demanding"
---
# Rewire the recipe editor through an adapter (after "continue")

## Objective
Only after the user's recorded "continue" at stop 2: merge `main` into `refactor/66-recipe-editor-model`, open it as draft PR 2, adapt `RecipeIngredientDraft` to the model's ingredient protocol with an app-hosted unit test for the live label, and make `RecipeEditor` draw the model, with Save still one `ModelContext.edit` around `RecipeStore.save`.

## Skills Required
SwiftUI; SwiftData boundaries.

## Acceptance Criteria
- [ ] The user's dated "continue" is recorded first.
- [ ] The adapter re-reads the food's current label; an app-hosted unit test in `HealthTrackerTests` shows an ingredient edited elsewhere updates the model's nutrition.
- [ ] `RecipeStore`'s interface unchanged; undo, action names and reference-food copying unchanged.
- [ ] VM `build`, `ios --changed`, `macos --changed` pass or exit 75 recorded.

## Technical Requirements
Merge, never rebase or force-push.

## Input Dependencies
Task 8 and the user's answer.

## Output Artifacts
Draft PR 2 with the rewired editor.

## Implementation Notes
<details>
- Plan: "The recipe editor's model". Navigation, presenters, focus and selection stay in the view.
</details>

---
id: 3
group: "candidate-testing"
dependencies: [2]
status: "completed"
created: 2026-12-10
skills:
  - swift-observation
  - swift-testing
complexity_score: 6
complexity_notes: "The largest view in the app (800 lines, 27 @State); the generic ingredient boundary with SwiftData is the point of the stage. One task because the rules share one state and are tested together; the adapter and view work are later tasks."
execution_profile: "standard-implementation"
---
# Write the recipe editor's model and its Linux tests

## Objective
Write the recipe editor's `@Observable` model in `HealthScreenModels`, generic over the ingredient type, with Linux tests, touching no view. Per the plan it lives on a branch with no pull request until stop 2.

## Skills Required
Swift Observation and generics; Swift Testing.

## Acceptance Criteria
- [ ] `Sources/HealthScreenModels/RecipeEditorModel.swift` (plus a small protocol file if needed) imports only Foundation, Observation and HealthCore.
- [ ] The model holds name, servings, cooked weight, ingredients, method, source link, rating, photo data and its load token, and the import review's bookkeeping. It decides Save enablement, unsaved changes against a plain saved snapshot, ingredient move and remove, resolving or removing an imported line, the stale photo-load guard, and whether a suggested name replaces the default (HealthCore `RecipeNameSuggestion`). It computes the nutrition summary with `RecipeCalculator`.
- [ ] Tests cover each rule; `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` passes.
- [ ] Committed on branch `refactor/66-recipe-editor-model` (from task 2's commit), not on the PR 1 branch.
- [ ] `ledger.md` gains the editor's draft rows for `RecipeTests`, `MealRecipeTests` and the editor parts of `RecipeImportTests` (for example `testHandMadeRecipeMethodAndLink`'s invalid-link Save rule).
- [ ] A short finding for the stop 1 report: can the generic boundary keep the live-label behaviour (the app adapter re-reads the food), and would `RecipeStore`'s interface need to change?

## Technical Requirements
Read `HealthTracker/Foods/RecipeEditor.swift` (Save enablement near line 98, unsaved changes near 106, move/remove near 562, photo load near 511-540, save near 579), `HealthTracker/RecipeImport/RecipeImportReview.swift`, HealthStore's `RecipeIngredientDraft`, and HealthCore's `RecipeCalculator`, `RecipeNameSuggestion`, `RecipeLink`.
The ingredient protocol asks only for identity, label values and amount for the calculator, a hashable stored-food key, and whether it is an uncopied reference food.

## Input Dependencies
Task 2's target and package layout.

## Output Artifacts
`RecipeEditorModel` and tests on `refactor/66-recipe-editor-model`; ledger rows; boundary findings.

## Implementation Notes
<details>
- Follow the plan section "The recipe editor's model". The navigation path, `IngredientPicker`, `AmountForm`, photo presenters, the store loop check, focus and selection and alert wording stay in the view: don't model them.
- Photo: `Data?` plus a load token; starting a load returns a token, finishing with a stale token is ignored. Thumbnail creation from `CGImage` stays in the app.
- Save: the model returns plain values for the view to pass to `RecipeStore.save` inside `ModelContext.edit`. The model never writes.
- The initialiser has no side effects.
- Test philosophy: write a few tests, mostly integration. Test custom logic, edge cases and error conditions; don't test trivial getters or framework behaviour; combine related scenarios.
- Branching: create `refactor/66-recipe-editor-model` at task 2's commit, commit there, and switch back to `refactor/66-screen-models-pilot` when done. Never open a PR for it. Pushing the branch for safekeeping is fine.
</details>

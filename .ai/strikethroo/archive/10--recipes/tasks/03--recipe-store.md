---
id: 3
group: "store"
dependencies: [1, 2]
status: "completed"
created: 2026-12-04
skills:
  - swiftdata
  - unit-testing
complexity_score: 5
---
# RecipeStore: save, recalculate and delete

## Objective
Add `RecipeStore`, the only way to write recipes and the path every Food save and delete takes, so containing recipes are recalculated in dependency order within one undoable change.

## Skills Required
SwiftData; Swift Testing.

## Acceptance Criteria
- [x] `RecipeStore.save` validates (name, servings, cooked weight, ingredients, scalability, loops), writes the recipe's per-serving nutrients, basis and incomplete list, snapshots each ingredient, then recalculates every recipe containing it in update order.
- [x] `RecipeStore.foodDidChange` recalculates every recipe containing an edited Food, nested ones included; `RecipeStore.delete` deletes Foods leaving containing recipes' snapshots ("(deleted)" ingredients) and nutrition unchanged.
- [x] Tests: create and log a recipe (entry copies per-serving values and incomplete list); edit an ingredient and nested recipes update while an existing entry doesn't; delete an ingredient and a recipe; loop rejected; one undo reverts an edit and its whole chain.
- [x] Passes on macOS CI (runs 47364918403 and later).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthStore only; maths and graph rules come from HealthCore (task 1).

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
`RecipeStore` API for the recipe editor and Foods list (task 4).

## Implementation Notes
<details>

- Reuse existing ingredient rows by position, insert extras and delete leftovers.
- A recalculation keeps an ingredient's previous snapshot when its Food's new label can't scale the amount (like `FoodEntry.refreshSnapshot`), so a recipe never silently loses an ingredient.
- Only assign values that changed, so undo records stay small.
- Test philosophy: write a few tests, mostly integration.
</details>

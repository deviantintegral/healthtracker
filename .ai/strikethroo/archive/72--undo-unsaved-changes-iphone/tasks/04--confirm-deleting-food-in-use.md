---
id: 4
group: "food-delete"
dependencies: [1, 3]
status: "completed"
created: 2026-12-16
skills:
  - swiftdata
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Confirm deleting a food in use

## Objective
Count a food's uses in HealthStore and ask before deleting a food or recipe that a recipe contains or that has been logged, on every platform and every delete route in Foods.

## Skills Required
SwiftData (HealthStore query and test), SwiftUI (dialog).

## Acceptance Criteria
- [ ] `RecipeStore.deletionImpact(of foods: [Food], in context: ModelContext) -> FoodDeletionImpact` in HealthStore: counts live (undeleted) `usedIn` ingredients' recipes and live `entries`, excludes recipes in the same deletion.
- [ ] `RecipeStoreTests` covers: unused food; food in a recipe; logged food; recipe and its ingredient deleted together; deleted entries and deleted ingredient rows don't count. `swift test --package-path Packages/HealthStore` passes (Mac VM `packages`; 75 = no VM, rely on CI).
- [ ] `FoodsView` has one `requestDelete(_ foods:, scans:)` used by swipe, context menu and macOS `onDeleteCommand`: deletes at once (then offers the banner, task 3) when nothing is in use; otherwise presents a `confirmationDialog` attached to the Foods view (not a row: issue #256).
- [ ] Dialog: title "Delete <name>?" / "Delete <n> foods?"; message naming recipes and times logged, e.g. "It’s in 2 recipes and has been logged 14 times. The recipes and your log keep its nutrition values." (only the parts that apply); destructive "Delete Food" / "Delete <n> Foods"; Cancel. Whole sentences, inflected, curly apostrophes, per `docs/ui-text.md` rule 9.
- [ ] On the Mac, ⌫ with scans and a used food selected asks once and deletes scans and foods in one undoable edit.
- [ ] Mac VM `build` passes.

## Technical Requirements
- Delete only through `RecipeStore.delete` inside `ModelContext.edit(undoManager:_:)` (CLAUDE.md).
- `FoodDeletionImpact` from task 1 carries the rule; HealthStore only gathers inputs.

## Input Dependencies
Task 1 (`FoodDeletionImpact`), task 3 (Foods banner offers; same file).

## Output Artifacts
`RecipeStore.deletionImpact`, the food-in-use dialog.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom logic, edge cases and error conditions; don't test framework behaviour or trivial code. Combine scenarios.

- `Food.usedIn` is `[RecipeIngredient]?` (inverse of `RecipeIngredient.food`), `Food.entries` is `[FoodEntry]?`. Filter `!isDeleted`; an ingredient's recipe is `ingredient.recipe`.
- Existing test helpers in `Packages/HealthStore/Tests/HealthStoreTests/RecipeStoreTests.swift` build in-memory containers; reuse them.
- Existing UI tests that delete a used food (for example `RecipeSharingTests.delete`) are updated in task 7, not here.
</details>

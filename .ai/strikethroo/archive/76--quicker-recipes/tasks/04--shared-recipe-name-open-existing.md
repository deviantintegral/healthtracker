---
id: 4
group: "recipe-sharing"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftdata
  - swiftui
complexity_score: 6
complexity_notes: "Spans HealthStore (plan and importer, with tests) and the app's review sheet and FoodsView; small in each, kept together because the API and its only caller change together."
execution_profile: "demanding"
---
# Shared recipe review: editable name and Open Your Recipe

## Objective
When importing a shared recipe the user already has by name, offer to open theirs instead, and let the import be renamed (pre-filled with the next free name), while Import still always adds a new recipe (finding B16).

## Skills Required
SwiftData (HealthStore) and SwiftUI.

## Acceptance Criteria
- [x] `RecipeImportPlan.PlannedRecipe` carries the user's oldest live recipe with the same comparable name (`nameInUse` derived from it).
- [x] `RecipeShareImporter.importRecipe(_:usingSuggestions:name:in:undoManager:)` saves the root recipe with the given name through `RecipeStore.save` (`nil` keeps the file's); still one undoable edit, always a new recipe.
- [x] HealthStore tests: the plan finds the oldest same-named recipe (case and spaces ignored); importing with a name override saves that name and leaves the existing recipe untouched. `swift test --package-path Packages/HealthStore` passes (via `run.sh packages`).
- [x] `RecipeImportReviewSheet`: labelled name field pre-filled with `RecipeNames.nextFree` against the user's recipe names; Import disabled while blank; when the file's name is in use, "You already have a recipe named X." with Open Your Recipe (id `import-recipe-open-existing`), which dismisses without importing and calls a new `openExisting` callback.
- [x] `FoodsView` handles `openExisting` by closing the sheet and opening the recipe as a row tap does (selected), on iOS and macOS.
- [x] RecipeSharingTests gate test (iOS and macOS): import a file whose recipe exists, Open Your Recipe opens it and Foods still has one; import again with the pre-filled "… 2" name, it appears, Undo removes it. Evidence test screenshots the review with a name in use, light and dark in one launch.
- [x] `run.sh build` warning-free; `run.sh ios --changed` / `macos --changed` pass (or exit 75: then CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/RecipeShareImporter.swift` and its tests; `HealthTracker/Sharing/RecipeImportReviewSheet.swift`; `HealthTracker/Foods/FoodsView.swift` (`.reviewSharedRecipe` case, `openItem`/`select`); `HealthTrackerUITests/RecipeSharingTests.swift`.

## Input Dependencies
Task 1 (`RecipeNames.nextFree`).

## Output Artifacts
Updated importer API and review sheet.

## Implementation Notes
<details>

- In `plan(for:in:catalogue:)`, fetch recipes once, group by `comparableName`, pick the oldest by `createdAt` (skip `isDeleted`). `PlannedRecipe(id:name:existing: Food?)` with `public var nameInUse: Bool { existing != nil }`.
- `write(_:usingSuggestions:rootName:in:)`: for the last id in `importOrder` (the root), use `rootName ?? record.name ?? ""`.
- The review needs the user's recipe names for `nextFree`: query `Food` with `recipeServings != nil` in the sheet, or expose names from the plan (prefer adding `existingRecipeNames: [String]` to the plan, computed in the same fetch).
- `openExisting: (Food) -> Void`, defaulting to nothing for other callers if any. In `FoodsView`: `self.sheet = nil; select(recipe); open it as `openItem([.food(recipe.persistentModelID)])` would` — if presenting a new sheet right after clearing fails on macOS, defer one run-loop turn (`Task { @MainActor in … }`), as other sheet swaps in this file do.
- Nested recipe rows keep the existing "You already have…" line; only the root gets the name field and button.
- Text per `docs/ui-text.md`: "Open Your Recipe", "Name" label.

Test philosophy (copy for test work): write a few tests, mostly integration. Test custom business logic, critical workflows and edge cases; don't test framework behaviour or obvious code. Combine related scenarios in one test.
</details>

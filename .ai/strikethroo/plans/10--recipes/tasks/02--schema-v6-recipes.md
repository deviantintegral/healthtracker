---
id: 2
group: "store"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swiftdata
  - unit-testing
complexity_score: 5
---
# SchemaV6: recipe fields, RecipeIngredient and undo

## Objective
Add SchemaV6 with the recipe fields on `Food`, the new `RecipeIngredient` model and the incomplete list on `FoodEntry`, a lightweight V5→V6 stage, and undo coverage for every new property and model.

## Skills Required
SwiftData under CloudKit rules and versioned migration; Swift Testing.

## Acceptance Criteria
- [x] `SchemaV6` copies V5 and adds `Food.recipeServings`, `Food.recipeCookedWeightGrams`, `Food.incompleteNutrientsData`, `Food.ingredients` (cascade, inverse `RecipeIngredient.recipe`), `Food.usedIn` (nullify, inverse `RecipeIngredient.food`), `FoodEntry.incompleteNutrientsData` and `RecipeIngredient`. All optional or defaulted, no unique attributes, no `.deny`.
- [x] `HealthStoreMigrationPlan` lists V2–V6 with a lightweight V5→V6 stage; typealiases, extensions and `HealthStoreContainer` point at V6.
- [x] `FoodEntry.make`, `refreshSnapshot` and `relog` copy the incomplete list; `DaySummary` passes it to daily totals.
- [x] `UndoableModels.swift` covers every new property and `RecipeIngredient` (with a cascade for a recipe's ingredients and re-linking `usedIn` on undoing a delete); `ModelUndoTests` lists `RecipeIngredient`.
- [x] A V5→V6 migration test keeps existing Foods and entries (not recipes, nothing incomplete).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Apple-only HealthStore; verified on macOS CI (`swift test --package-path Packages/HealthStore`).

## Input Dependencies
Task 1's `LoggedNutrition`.

## Output Artifacts
The V6 models for tasks 3 and 4.

## Implementation Notes
<details>

- Keep `SchemaV5.swift` frozen. Copy it to `SchemaV6.swift`, then add fields. Move the `SchemaV5.X` extensions in `Queries.swift`, `HealthSyncRecords.swift`, `QuickLogging.swift` to `SchemaV6.X`.
- Incomplete lists are JSON arrays of `Nutrient` raw values; unknown values are dropped when decoding.
- Test philosophy: write a few tests, mostly integration. Cover the migration and undo; don't test trivial accessors.
</details>

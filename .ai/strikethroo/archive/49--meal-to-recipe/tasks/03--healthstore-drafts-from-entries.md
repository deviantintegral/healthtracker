---
id: 3
group: "healthstore"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swift
  - swiftdata
complexity_score: 3
execution_profile: "standard-implementation"
---
# HealthStore: recipe ingredient drafts from logged entries

## Objective
Map logged `FoodEntry`s to `RecipeIngredientDraft`s in one place: the entry's live food and amount, or (when the food was deleted) a snapshot of the entry's logged label, one draft per entry in logged order, never merged. Tested against an in-memory store.

## Skills Required
Swift, SwiftData.

## Acceptance Criteria
- [x] `public init(entry: FoodEntry)` on `RecipeIngredientDraft` (in `Packages/HealthStore/Sources/HealthStore/RecipeStore.swift`): `food` = the entry's food when it still exists (`modelContext != nil && !isDeleted`), `snapshot` = `IngredientSnapshot(food:)` for it; otherwise `food = nil` and `snapshot` built from the entry's `name`, `brand`, `snapshotBasis`, `snapshotServingSizes`, `labelNutrients`, `incompleteNutrients`. `amount` = `entry.amount` either way.
- [x] `public static func drafts(from entries: [FoodEntry]) -> [RecipeIngredientDraft]` (on `RecipeIngredientDraft` or `RecipeStore`) returns one draft per entry sorted by `createdAt`, repeats kept separate.
- [x] New tests (e.g. `Packages/HealthStore/Tests/HealthStoreTests/MealRecipeDraftTests.swift`, Swift Testing, in-memory `HealthStoreContainer.make(.inMemory)`) cover in one or two tests: a normal food with a serving amount, a gram amount, a repeated food (two drafts), a deleted food (draft `isDeleted`, label equals the logged values, not the food's), a logged recipe portion (draft's food is the recipe), a subset of a meal's entries, and that saving the drafts through `RecipeStore.save` creates a recipe with those ingredients (deleted-food row has no food and keeps the snapshot) while the meal's entries are unchanged.
- [x] `scripts/mac-vm/run.sh packages` passes with no warnings (exit 75 = no VM free: report it).

## Technical Requirements
HealthStore is Apple-only (SwiftData, no SwiftUI/UIKit/AppKit); it can't build on Linux. Verify on the Mac VM (`scripts/mac-vm/run.sh packages`, see `docs/mac-vm.md`). No schema change, no new stored property. CI fails on warnings.

## Input Dependencies
None.

## Output Artifacts
`RecipeIngredientDraft(entry:)` and `drafts(from:)` for the app (task 4).

## Implementation Notes
<details>
<summary>Details</summary>

- Read CLAUDE.md first (recipes only through `RecipeStore`; undo through `ModelContext.edit(undoManager:_:)`).
- `FoodEntry`'s logged-label accessors are in `SchemaV12.swift` (use the current typealiases `FoodEntry`, `Food`, never `SchemaV12.FoodEntry`). Food → entries uses `.nullify`, so after `context.delete(food)` and save, `entry.food` is `nil`; a food deleted in the same unsaved context may still be set with `isDeleted == true`, which is why the liveness check matters.
- Look at `RecipeStoreTests.swift` for the test container/edit helpers and how recipes are saved (`RecipeStore.save(nil, name:servings:cookedWeightGrams:photo:rating:ingredients:method:sourceURL:in:)`) and how foods are deleted (through `RecipeStore.delete`).
- To build a meal with entries in a test: `let meal = Meal(timestamp:..., mealType: .lunch)`, `context.insert(meal)`, `let entry = try FoodEntry.make(food: food, amount: ...)`, `context.insert(entry)`, `entry.meal = meal`. Set distinct `createdAt` values to test ordering.
- Test philosophy: write a few tests, mostly integration. Combine scenarios; don't test trivial getters.
- Never run `osascript` on a VM guest.
</details>

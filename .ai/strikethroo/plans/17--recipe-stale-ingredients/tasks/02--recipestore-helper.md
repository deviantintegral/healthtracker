---
id: 2
group: "stale-rule"
dependencies: [1]
status: "pending"
created: 2026-12-05
skills:
  - swiftdata
  - swift-testing
complexity_score: 3
---
# RecipeStore stale-ingredient helper

## Objective
Expose a read-only HealthStore helper that lists a recipe's stale ingredient rows, and make `RecipeStore.recalculate` use the same predicate.

## Skills Required
SwiftData and Swift Testing.

## Acceptance Criteria
- [ ] `RecipeStore.staleIngredients(of:)` (and a `Food` convenience for the warning) returns the recipe's rows, in order, whose live food can't scale the row's amount; none for a non-recipe or a deleted food.
- [ ] `recalculate` keeps a row's snapshot exactly when that predicate holds (one shared predicate).
- [ ] `RecipeStoreTests` cover: a weightless serving makes an 80 g row stale, convertible and deleted-food rows aren't, a non-recipe has none, saving with a serving amount clears it, restoring the weight clears it.
- [ ] No schema, backup or sync change.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthStore/Sources/HealthStore/RecipeStore.swift`, `Packages/HealthStore/Tests/HealthStoreTests/RecipeStoreTests.swift`. Verified by the Mac VM `packages` preset and CI.

## Input Dependencies
Task 1.

## Output Artifacts
Helper used by the Foods row (task 3).

## Implementation Notes
<details>
Write a few meaningful tests, mostly integration: custom logic and edge cases only, no tests for trivial getters or framework behaviour.
</details>

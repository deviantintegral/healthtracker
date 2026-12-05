---
id: 1
group: "stale-rule"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift
  - swift-testing
complexity_score: 3
---
# Stale ingredient rule in HealthCore

## Objective
Define, in HealthCore, when a recipe ingredient's stored amount no longer converts against its live food's label, and how the Foods list words the warning, tested on Linux.

## Skills Required
Swift (Foundation only) and Swift Testing.

## Acceptance Criteria
- [x] A HealthCore type (`StaleIngredients`) decides, per ingredient, whether it is stale: the food is live and `ServingScaler.canScale(amount, basis:servings:)` is false for its current label. A deleted food (no live label) is never stale.
- [x] The warning's wording stays in the app, which owns every user-facing string (HealthCore has none).
- [x] Linux tests cover: a gram amount after the serving loses its weight, a renamed serving, a basis switch from per 100 g to per 100 ml, a convertible amount, a deleted food.
- [x] `cd Packages/HealthCore && swift test` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Recipes/`, `Packages/HealthCore/Tests/HealthCoreTests/`.

## Input Dependencies
None.

## Output Artifacts
`StaleIngredients` API used by HealthStore (task 2) and the app (task 3).

## Implementation Notes
<details>
Write a few meaningful tests, mostly integration: custom logic and edge cases only, no tests for trivial getters or framework behaviour.
Follow HealthCore's existing precedent for user-facing strings (`String(localized:)` is available in Foundation).
</details>

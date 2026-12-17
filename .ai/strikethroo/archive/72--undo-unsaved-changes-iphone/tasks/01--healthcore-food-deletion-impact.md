---
id: 1
group: "food-delete"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 2
execution_profile: "standard-implementation"
---
# HealthCore rule: FoodDeletionImpact

## Objective
Add the Linux-testable rule for whether deleting foods needs a confirmation, and what it names (`FoodDeletionImpact`).

## Skills Required
Swift (Foundation only) and Swift Testing in `Packages/HealthCore`.

## Acceptance Criteria
- [ ] `Packages/HealthCore/Sources/HealthCore/Recipes/FoodDeletionImpact.swift` exists.
- [ ] Tests cover: unused food (no confirmation); in a recipe only; logged only; a recipe deleted together with its ingredient (that recipe doesn't count); several foods (distinct recipe count, summed logged count).
- [ ] `cd Packages/HealthCore && swift test` passes with no warnings, and the new tests appear in its output.
- [ ] No Apple-only import in HealthCore.

## Technical Requirements
- Init from an array of per-food inputs (food identifier as a generic `Hashable` ID, recipe IDs containing it, logged count) plus the set of IDs being deleted. Exposes `recipeCount` (distinct recipes not being deleted), `loggedCount`, `needsConfirmation` (either > 0), and `foodCount`.
- No banner rule here: plan 70's app-side undo guard handles the banner (plan Clarifications, Coordinator 2026-12-16).

## Input Dependencies
None.

## Output Artifacts
`FoodDeletionImpact` for task 4.

## Implementation Notes
<details>
Test philosophy (copied from the plan's task rules): write a few tests, mostly integration. Test custom logic, edge cases and error conditions in core functionality; don't test framework behaviour, trivial getters or obvious code. Combine related scenarios in one test where natural.

- Follow existing HealthCore style (look at `Recipes/RecipeGraph.swift` and its tests in `Tests/HealthCoreTests`).
- No user-facing text here: HealthCore has no localisation; the app builds the messages.
</details>

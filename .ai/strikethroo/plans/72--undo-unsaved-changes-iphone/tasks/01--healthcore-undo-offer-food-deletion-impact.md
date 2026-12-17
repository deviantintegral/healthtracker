---
id: 1
group: "healthcore-rules"
dependencies: []
status: "pending"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# HealthCore rules: UndoOffer and FoodDeletionImpact

## Objective
Add the two Linux-testable rules the plan needs: `UndoOffer` (when the Undo banner shows and hides) and `FoodDeletionImpact` (whether deleting foods needs a confirmation, and what it names).

## Skills Required
Swift (Foundation only) and Swift Testing in `Packages/HealthCore`.

## Acceptance Criteria
- [ ] First check `main`: if plan 70 already added `UndoOffer` (or an equivalent banner rule), extend it to the transitions below instead of adding a second type.
- [ ] `Packages/HealthCore/Sources/HealthCore/Undo/UndoOffer.swift` exists with the transitions in Technical Requirements.
- [ ] `Packages/HealthCore/Sources/HealthCore/Recipes/FoodDeletionImpact.swift` exists.
- [ ] Tests cover: offer then own group close stays visible; a second group close hides; offer without an expected close hides on the first close; `undone`, `redone`, `dismissed`, `screenLeft` hide; `undoTapped` hides; a new offer replaces the old. Impact: unused food (no confirmation); in a recipe only; logged only; a recipe deleted together with its ingredient (that recipe doesn't count); several foods (distinct recipe count, summed logged count).
- [ ] `cd Packages/HealthCore && swift test` passes with no warnings, and the new tests appear in its output.
- [ ] No Apple-only import in HealthCore.

## Technical Requirements
- `UndoOffer<Message: Equatable>`: `Equatable` value type. State: `message: Message?` (visible when non-nil) and a count of own group closes still expected (0 or 1). Mutating functions: `offer(_ message:, expectsOwnGroupClose: Bool)`, `groupClosed()`, `undone()`, `redone()`, `dismissed()`, `screenLeft()`, `undoTapped()`. `groupClosed()` consumes an expected close if one is pending, else hides.
- `FoodDeletionImpact`: init from an array of per-food inputs (food identifier as a generic `Hashable` ID, recipe IDs containing it, logged count) plus the set of IDs being deleted. Exposes `recipeCount` (distinct recipes not being deleted), `loggedCount`, `needsConfirmation` (either > 0), and `foodCount`.

## Input Dependencies
None.

## Output Artifacts
`UndoOffer` and `FoodDeletionImpact` public types for tasks 2 and 4.

## Implementation Notes
<details>
Test philosophy (copied from the plan's task rules): write a few tests, mostly integration. Test custom logic, edge cases and error conditions in core functionality; don't test framework behaviour, trivial getters or obvious code. Combine related scenarios in one test where natural.

- Follow existing HealthCore style (look at `Goals/` or `QuickLogging/` for doc comments and Swift Testing usage in `Tests/HealthCoreTests`).
- No user-facing text here: HealthCore has no localisation; the app builds the messages.
- `UndoOffer` mirrors the plan's "Shared banner and its hide rule" and the refinement row about `groupingLevel`: the app decides `expectsOwnGroupClose`; this type only applies the rule.
</details>

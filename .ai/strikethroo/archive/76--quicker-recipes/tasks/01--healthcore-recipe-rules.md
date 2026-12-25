---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# HealthCore rules for quicker recipes

## Objective
Add the four Foundation-only rules plan 76's views draw, with Linux tests: `RecipeSaveCheck`, `IngredientMatcher.suggestion(for:candidates:)`, the no-amount line rule, and `RecipeNames.nextFree(_:existing:)`.

## Skills Required
Swift (HealthCore, no Apple-only frameworks) and Swift Testing.

## Acceptance Criteria
- [x] `RecipeSaveCheck` returns the reasons Save is blocked in the plan's fixed order (name, servings, cooked weight, ingredients, unmatched lines, can't-convert amounts, link, photo loading) and `canSave`; no user-facing text.
- [x] `IngredientMatcher.suggestion` returns the best candidate (exact match tier, then names containing every food word; lower `rank`, then given order) with the line's amount when it fits, `nil` amount otherwise, and `nil` when no candidate shares a food word. Works for uncertain lines.
- [x] A named function says a parsed line has no amount ("Salt and pepper, to taste" and "Oil for frying": yes; "1 onion": no).
- [x] `RecipeNames.nextFree` returns the name when free, else "<name> 2", "<name> 3"…, comparing case-insensitively and ignoring surrounding spaces.
- [x] `cd Packages/HealthCore && swift test` passes on Linux, with the new tests running.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Files under `Packages/HealthCore/Sources/HealthCore/Recipes/` (`RecipeSaveCheck.swift`, `RecipeNames.swift`) and `RecipeImport/IngredientMatcher.swift`. Tests beside `Packages/HealthCore/Tests/HealthCoreTests/RecipeImportTests.swift` and the recipe tests. Public API, `Sendable` where the neighbours are.

## Input Dependencies
None. Plan 76's "HealthCore rules" section and Plan Clarifications.

## Output Artifacts
The four public APIs, consumed by tasks 2, 3 and 4.

## Implementation Notes
<details>

- `RecipeSaveCheck`: an initializer or static function taking `nameIsBlank: Bool`, `problems: [RecipeProblem]` (from `RecipeCalculation.problems`), `photoIsLoading: Bool`, `unmatchedLines: Int`, `linkIsInvalid: Bool`. Expose `reasons: [Reason]` (enum: `.name`, `.servings`, `.cookedWeight`, `.noIngredients`, `.unmatchedLines(Int)`, `.unconvertibleAmount`, `.invalidLink`, `.photoLoading`), `first`, `canSave`. Map `RecipeProblem.invalidServings` → `.servings`, `.invalidCookedWeight` → `.cookedWeight`, `.noIngredients` → `.noIngredients`, any `.unscalableIngredient` → one `.unconvertibleAmount`.
- `suggestion`: reuse `phraseWords`, `descriptors` and `isExact` from `match`. Tier 0: exact (whole phrase, then descriptors stripped). Tier 1: every stripped food word appears as a word in the candidate's name (reference: whole name with commas as spaces). Sort by tier, rank, original index. Return a small public struct `IngredientSuggestion<ID>` with `id` and `amount: EntryAmount?` (amount via `amount(for:basis:servingSizes:)`).
- No-amount rule: e.g. `IngredientMatcher.hasNoAmount(_ line: ParsedIngredientLine) -> Bool` (`line.quantity == nil`). Check the parser's output for "Oil for frying" in a test first.
- `nextFree`: compare with `trimmingCharacters(in: .whitespacesAndNewlines).lowercased()`, matching `RecipeShareImporter.comparableName`.

Test philosophy (copy for test work): write a few tests, mostly integration. Test custom business logic, edge cases and error conditions in core functionality; don't test framework behaviour, trivial getters or obvious code. Combine related scenarios in one test where natural.
</details>

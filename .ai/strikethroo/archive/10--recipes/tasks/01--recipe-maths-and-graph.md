---
id: 1
group: "core"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - unit-testing
complexity_score: 5
---
# Recipe maths and graph rules in HealthCore

## Objective
Put every recipe rule in Foundation-only HealthCore with Linux tests: summing scaled ingredients into per-serving nutrition and a basis, incomplete nutrients (including nested recipes and logged entries in daily totals), unscalable ingredients, and the recipe graph (loop check, candidates, update order, stored loops).

## Skills Required
Swift value types and graph algorithms; Swift Testing.

## Acceptance Criteria
- [x] `RecipeCalculator.calculate` returns total and per-serving nutrients, a `.serving(ServingSize(name: "serving", grams: cooked ÷ servings))` basis, the incomplete nutrient set and per-ingredient problems.
- [x] Mixed bases (per serving, per 100 g, per 100 ml) sum correctly; grams scale only when a cooked weight is set (through `ServingScaler`, no new scaling code).
- [x] A nutrient known for some ingredients but not others is a partial sum and incomplete; an ingredient's own incomplete set passes upwards.
- [x] `DailyNutrition.total` also treats an entry's stored incomplete set as incomplete for the day.
- [x] `RecipeGraph`: refuses adding X to R when X is R or contains R (direct, transitive); lists candidates; returns the update order after a change (chains and diamonds, inner recipes first); reports a stored loop as an error instead of hanging.
- [x] `cd Packages/HealthCore && swift test` exits 0.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. Swift 6, `Sendable`/`Equatable` value types. Graph generic over a `Hashable` identifier so HealthStore passes `PersistentIdentifier`.

## Input Dependencies
Plan 3's `NutrientValues`, `LabelBasis`, `ServingSize`, `EntryAmount`, `ServingScaler`, `DailyNutrition`.

## Output Artifacts
`RecipeIngredientValues`, `RecipeCalculator`, `RecipeCalculation`, `RecipeProblem`, `RecipeGraph`, `RecipeGraphError`, `LoggedNutrition` for tasks 2–4.

## Implementation Notes
<details>

- Files: `Packages/HealthCore/Sources/HealthCore/Recipes/RecipeCalculator.swift`, `RecipeGraph.swift`; tests `Tests/HealthCoreTests/RecipeTests.swift`.
- Problems: `.noIngredients`, `.invalidServings`, `.invalidCookedWeight`, `.unscalableIngredient(index)`. Per-serving values are empty when servings are invalid.
- Incomplete = known nutrients in the total that some ingredient doesn't state, plus any nutrient in an ingredient's incomplete set.
- Graph: DFS with white/grey/black colouring; a grey hit is a loop. Update order = post-order over ancestors of the changed food.
- Test philosophy: write a few tests, mostly integration. Test custom logic and edge cases; don't test trivial initialisers or framework behaviour.
</details>

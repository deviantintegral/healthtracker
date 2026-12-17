---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Add QuickCalories, SpokenQuickCalories and their Siri phrases to HealthCore

## Objective
Put every quick-calories rule in HealthCore, tested on Linux: validating and building a quick entry's snapshot (`QuickCalories`), parsing a spoken item that states energy (`SpokenQuickCalories`), and the Siri wording (`SiriAnswers`). See the plan's "HealthCore rules" section and Clarifications.

## Skills Required
Swift and Swift Testing in the Foundation-only HealthCore package.

## Acceptance Criteria
- [x] `QuickCalories` (new file in `Packages/HealthCore/Sources/HealthCore/QuickLogging/`): a `Hashable, Sendable` value with `name: String?`, `energyKilocalories` (per serving), `servings` (default 1), optional `proteinGrams`, `carbohydrateGrams`, `fatGrams` (per serving), `servingName` (default "serving").
  - `isValid`: energy > 0 and < 10,000; servings > 0 and ≤ 100; macros nil or ≥ 0; all finite.
  - `displayName`: trimmed name, or "Quick Calories" when empty or nil.
  - `labelBasis` = `.serving(ServingSize(name: servingName))` (no grams/ml), `servingSizes` = `[]`, `labelNutrients` (energy plus the macros given, using the `Nutrient` cases for protein, carbohydrate and fat), `amount` = `.servings(servings, servingName: servingName)`, `totalKilocalories`.
  - `init?(name:basis:amount:labelNutrients:)` reads one back from a stored snapshot (nil if the basis isn't a weightless serving or the amount isn't servings of it).
- [x] `SpokenQuickCalories` (new file in `Sources/HealthCore/Siri/`): `parse(_ item: String) -> Parsed?` where `Parsed` has name, servings, serving name, energy value in kcal, and `basis` (`.perServing`, `.total`, `.unclear`). Helper to turn a parse plus a chosen basis into `QuickCalories` (a total is divided by servings). Uses `SpokenText` (`words`, `number`, `leadingQuantity`, `singular`, `dropLeadingArticles`). Energy words: calorie(s), cal, kcal, kilocalorie(s) → kcal; kilojoule(s), kJ → converted with `EnergyUnit.kilojoulesPerKilocalorie`. Markers: "each", "apiece", "per <unit>", or a leading "at" before the number → per serving; "total", "in total", "altogether" → total. One serving is never unclear. Joining words ("at", "for", "with", commas) are dropped. Name is capitalised on its first letter; no name → nil (becomes "Quick Calories").
- [x] Returns `nil` when there is no stand-alone energy phrase, including names like "100 calorie pack" (number + energy word directly followed by more name words).
- [x] `SiriAnswers`: `quickCaloriesBasisQuestion(kilocalories:units:)` ("Is that 260 calories each, or in total?") and `quickItem(name:servings:servingName:totalKilocalories:units:)` ("2 slices of pizza, 520 calories"; one serving: "pizza, 300 calories"; no name: "300 calories"), using `spokenEnergy` so kJ users hear kilojoules. Follow `docs/ui-text.md` rule 13.
- [x] `cd Packages/HealthCore && swift test` passes, with new `QuickCaloriesTests` and `SpokenQuickCaloriesTests` covering at least: "2 slices of pizza at 260 calories each" → Pizza, 2 × slice, 260/serving; "2 slices of pizza, 520 calories in total" → 260/serving; "2 slices of pizza, 260 calories" → unclear; "300 calories" → no name, 1 serving; "a coffee, 90 calories" → Coffee; "two tacos for 180 kilojoules each" → kJ converted; "100 calorie pack" → nil; "two eggs" → nil; validation bounds; snapshot round trip through `init?(name:basis:amount:labelNutrients:)`.

## Technical Requirements
HealthCore only (no Apple frameworks). Look at `Sources/HealthCore/Siri/SpokenFoodMatcher.swift` (`SpokenText` is in that file, internal) and `Nutrition/Serving.swift`, `Nutrition/NutrientValues.swift`.

## Input Dependencies
None.

## Output Artifacts
`QuickCalories`, `SpokenQuickCalories`, new `SiriAnswers` functions, used by tasks 3, 4, 5 and 6.

## Implementation Notes
<details>
- Mirror the style of `QuickLogging.swift` and `SpokenFoodMatcher.swift` (doc comments on public API, enums of static functions).
- Keep `SpokenText` internal; the parser lives in the same module so it can call it.
- Energy is always stored in kcal; the app converts kJ input before building `QuickCalories`.
- Meaningful tests only ("write a few tests, mostly integration"): test custom business logic, critical workflows and data transformations, edge cases and error conditions, and integration points. Do not test framework behaviour, trivial getters or static configuration. Combine related scenarios.
</details>

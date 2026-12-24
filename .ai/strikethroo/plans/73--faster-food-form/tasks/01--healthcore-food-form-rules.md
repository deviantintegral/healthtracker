---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# HealthCore food form rules

## Objective
Add the food form's rules to HealthCore so they are tested on Linux: which nutrients the form always shows, when More Nutrients starts open, and a display name for each `LabelField` (plan 73, "HealthCore rules").

## Skills Required
Swift (Foundation-only HealthCore) and Swift Testing.

## Acceptance Criteria
- [ ] `Nutrient` has a property saying whether the food form always shows it, written as an exhaustive `switch` (no `default`), true for exactly: energy, totalFat, saturatedFat, transFat, totalCarbohydrate, dietaryFiber, totalSugars, protein, cholesterol, sodium, potassium, calcium, iron.
- [ ] Ordered lists of always-shown and More Nutrients nutrients, both in `Nutrient.allCases` order, that together partition `allCases`.
- [ ] A rule that More Nutrients starts open when any collapsed nutrient has a value in a `NutrientValues` or a flag on `LabelField.nutrient(_)` among given `[LabelFlag]`.
- [ ] `LabelField` has a display name: "Name", "Brand", "Serving", "Serving Weight", `nutrient.name`, and "Nutrition" for `.nutrients`.
- [ ] `cd Packages/HealthCore && swift test` passes, including new tests for the set, the partition and order, the open rule (no values; a collapsed value; a collapsed flag; only always-shown values and flags → closed) and every `LabelField` display name.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files: `Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift` (or a new file beside it, e.g. `NutrientFormLayout.swift`), `Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift` for `LabelField`.
- No Apple-only imports. Public API, since the app uses it.

## Input Dependencies
None.

## Output Artifacts
Public HealthCore API used by tasks 3 and 5.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom logic (the open rule, the partition); don't test trivial getters one by one — one parameterised test over `LabelField` cases is enough. Don't test framework behaviour.

- Name suggestions: `Nutrient.isAlwaysShownInFoodForm`, `Nutrient.alwaysShownInFoodForm`, `Nutrient.moreNutrients`, `NutrientFormLayout.moreNutrientsStartsOpen(values:flags:)`, `LabelField.displayName`.
- Display names are English, like `Nutrient.name`; the app localises them.
- Tests go in `Packages/HealthCore/Tests/HealthCoreTests/` (Swift Testing `@Test`, `#expect`), e.g. a new `NutrientFormLayoutTests.swift`, plus a case in `LabelCheckTests.swift` for display names.
- `LabelFlag` has `field` and `reason`; build test flags with `.modelUncertain` reason.
</details>

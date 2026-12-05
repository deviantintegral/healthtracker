---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - swift-testing
complexity_score: 3
---
# Today rules in HealthCore: energy per meal type, remaining or over

## Objective
Add the two small calculations Today needs to HealthCore, Foundation only, with Linux tests: today's energy per meal type, and whether Calories Remaining reads as remaining or over.

## Skills Required
Swift (Foundation only) and Swift Testing.

## Acceptance Criteria
- [ ] A HealthCore function takes the day's meals (meal type plus each entry's `LoggedNutrition`) and returns one row per `MealType.allCases`, in order, each with: nothing logged (no meals, or only meals without entries), unknown (entries but none lists energy), or an energy amount with a lower-bound flag when only some entries list it. It sums through `DailyNutrition.total(logged:)`, adding no new arithmetic.
- [ ] `RemainingCalories` gains a display value: no goal, remaining (amount ≥ 0, zero included) or over (the positive amount over).
- [ ] Tests cover an empty day, two snacks summed, an empty saved meal, entries without energy, a mix (lower bound), and under / exactly at / over the goal, and no goal.
- [ ] `cd Packages/HealthCore && swift test` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Daily/` (a new `MealTypeEnergy.swift`, and `DailyCalculations.swift` for `RemainingCalories`), tests in `Packages/HealthCore/Tests/HealthCoreTests/`. No Apple-only imports.

## Input Dependencies
None.

## Output Artifacts
Public HealthCore API used by `TodayView` (task 2).

## Implementation Notes
<details>
Write a few meaningful tests for the custom logic only; no tests for trivial getters. Group the meal-type cases in one test file. Keep the API small: an enum for a row's energy (`nothingLogged`, `unknown`, `kilocalories(Double, atLeast: Bool)`), a row struct with `mealType`, and a static function. For remaining: `enum Display { case noGoal, remaining(Double), over(Double) }` and a `display` property.
</details>

---
id: 1
group: "healthcore"
dependencies: []
status: "in-progress"
created: 2026-12-29
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Add the nutrient goal rules and wording to HealthCore

## Objective
Decide everything about a nutrient goal on plain values: kind, winning record, history, progress state and text (plan: "Rules in HealthCore").

## Skills Required
swift, swift-testing

## Acceptance Criteria
- [ ] `Packages/HealthCore/Sources/HealthCore/Goals/NutrientGoals.swift` holds `NutrientGoalKind`, `NutrientGoalRule`, `NutrientGoalRecord`, `NutrientGoalSelector` and `NutrientGoalProgress`. `NutrientGoalText.swift` beside it holds the wording.
- [ ] Every row of the plan's state table has a test for the amount text, the state line and the spoken text. An incomplete limit at or below its amount is `.unsettled` and its texts never contain "under limit".
- [ ] `Nutrient.format` is in HealthCore with a locale parameter, and the app's copy in `HealthTracker/Shared/Units.swift` is gone.
- [ ] `cd Packages/HealthCore && swift test` passes with no warnings.

## Technical Requirements
Foundation only. Shown and spoken text uses curly apostrophes and follows `docs/ui-text.md`. Follow `WeightGoalText` for structure (compact and spoken).

## Input Dependencies
None.

## Output Artifacts
The API below, which tasks 2 to 5 use by these exact names.

## Implementation Notes
<details>
<summary>Details</summary>

API contract (all `public`, `Sendable`):

- `enum NutrientGoalKind { case target, limit }`
- `enum NutrientGoalRule`: `static let nutrients: [Nutrient]` (protein, sodium: the order My Goals lists them), `static func kind(for: Nutrient) -> NutrientGoalKind?`, `static func shownNutrients(total: DailyNutritionTotal, goals: Set<Nutrient>, hasEntries: Bool) -> [Nutrient]` (label order; the goals' nutrients only when `hasEntries`).
- `struct NutrientGoalRecord: Equatable`: `nutrientRaw: String`, `amount: Double?`, `effectiveFrom: LoggedDay`, `createdAt: Date`, `updatedAt: Date`, and `nutrient: Nutrient?`.
- `enum NutrientGoalSelector`: `static func winner(nutrientRaw:on:in:) -> NutrientGoalRecord?` (latest effective day on or before the day, then `updatedAt`, `createdAt`, amount with none lowest; may be a cleared record), `static func goals(on: LoggedDay, in:) -> [Nutrient: NutrientGoalRecord]` (only nutrients with a kind and winners with an amount), `static func history(of:) -> [NutrientGoalRecord]` (newest day first, then `NutrientGoalRule.nutrients` order; one winner per nutrient and day; leaves out a cleared record when the row before it for that nutrient is missing or also cleared).
- `struct NutrientGoalProgress: Equatable`: `init(nutrient:kind:goal:total:isIncomplete:)`, `nutrient`, `kind`, `goal`, `total: Double?`, `isIncomplete`, `state`, `share: Double?` (0...1; nil when not listed), `isSettled`.
  `enum State { case underGoal(Double), goalReached, underLimit(Double), atLimit, overLimit(Double, atLeast: Bool), unsettled, notListed }`.
- `enum NutrientGoalText`: `name(_ nutrient:) -> String` ("Protein Goal", "Sodium Limit", built from the kind), `amount(_ progress, locale:)`, `state(_ progress, locale:)`, `spoken(_ progress, locale:)`, `setAction`, `clearAction`, `clearedMessage` for a nutrient ("Set Protein Goal", "Clear Protein Goal", "Cleared Protein Goal"), `none(_ nutrient:)` ("No goal", "No limit").

Rules: compare and subtract amounts rounded to one decimal, as shown. A goal of zero or less has share 1 once the total is above zero, else 0. Energy has no kind. No default or suggested amounts anywhere.

The shown "Not listed" line is "Goal 120 g. None of the foods list it" or "Limit 2,300 mg. None of the foods list it".

`SiriAnswers` has units as symbols; for the spoken form say "grams", "milligrams" and "micrograms" (singular for exactly 1).

Tests (`NutrientGoalTests.swift`): the state table; 119.96 of 120 g reached; 2,300.04 of 2,300 mg at limit; zero goal; ties in both input orders; the same day in two time zones is the caller's `LoggedDay`, so test equal days; cleared winner gives no goal; history; one French Canadian locale case.

Meaningful tests only ("write a few tests, mostly integration"): custom business logic, critical workflows and data transformations, edge cases and error conditions, integration points. No tests of framework behaviour, trivial getters or static configuration. Combine related scenarios.

</details>

---
id: 1
group: "breakdown"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swift
  - unit-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# HealthCore: where a day's nutrient total came from

## Objective
Add a pure, Foundation-only breakdown to `Packages/HealthCore/Sources/HealthCore/Daily/` that explains a day's nutrient total: which entries contributed, how much, their share, which entries don't list it (or list it as incomplete), grouped by meal in time order. Test it on Linux.

## Skills Required
Swift (value types, Foundation only) and the test framework already used in `Packages/HealthCore/Tests` (match its style).

## Acceptance Criteria
- [ ] New file `Packages/HealthCore/Sources/HealthCore/Daily/NutrientBreakdown.swift` with:
  - `public struct DayEntry: Equatable, Sendable, Identifiable`, the per-entry input: `id: UUID`, `name: String`, `brand: String?`, `mealType: MealType`, `mealTime: Date` (the meal's timestamp), `amount: EntryAmount`, `nutrition: LoggedNutrition`.
  - `public struct NutrientBreakdown: Equatable, Sendable` with `nutrient`, `total: Double`, `contributions` (entries that list the nutrient, largest amount first; ties broken by meal time, then name, then id, so order is deterministic), each a `Contribution { entry, amount, share: Double?, isIncomplete: Bool }` where `share = amount / total`, `nil` when `total` is 0; `meals: [MealGroup]` (contributions grouped by meal; groups ordered by meal time, then meal type order; inside a group largest first, same tie rule); and `notListed: [DayEntry]` (entries whose nutrition has no value for the nutrient, in meal-time order). `isIncomplete` on the breakdown is true when `notListed` is non-empty or any contribution is incomplete, and must equal `DailyNutrition.total(logged:).incomplete.contains(nutrient)` whenever the total has the nutrient.
  - `MealGroup` has `mealType`, `mealTime`, `contributions`, and `amount` (the group's sum). Entries belong to the same meal when they share `mealType` and `mealTime`.
  - `public static func compute(_ nutrient: Nutrient, entries: [DayEntry]) -> NutrientBreakdown`.
  - `total` equals `DailyNutrition.total(logged: entries.map(\.nutrition)).totals[nutrient] ?? 0` exactly (reuse `DailyNutrition` or sum in the same order, so floating-point results match).
- [ ] Tests in `Packages/HealthCore/Tests/HealthCoreTests/NutrientBreakdownTests.swift` covering: several contributors (order, shares summing to 1), ties, an entry without the nutrient (in `notListed`, breakdown incomplete), an incomplete recipe portion (in contributions with `isIncomplete`), zero total (share nil, no crash), energy, grouping by meal in time order, and that `total` and `isIncomplete` match `DailyNutrition.total(logged:)`.
- [ ] `cd Packages/HealthCore && swift build -Xswiftc -warnings-as-errors && swift test` passes with no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthCore is Foundation-only (no SwiftUI or HealthKit). Reuse `LoggedNutrition`, `DailyNutrition`, `Nutrient`, `MealType`, `EntryAmount` (`Nutrition/Serving.swift`). Document public API with doc comments in the existing style.

## Input Dependencies
None.

## Output Artifacts
`DayEntry` and `NutrientBreakdown` public types, used by HealthStore's `DaySummary` (task 2) and the Today inspector UI (task 3).

## Implementation Notes
<details>
Read `Packages/HealthCore/Sources/HealthCore/Daily/DailyCalculations.swift` first. The "≥" rule there: a nutrient is incomplete when some entry has no value for it, or lists it in `incomplete`. Mirror it exactly.

Test philosophy (mandatory): write a few tests, mostly integration. Test custom logic and edge cases (the cases listed above); don't test trivial getters or framework behaviour. Keep them in one file, a handful of focused tests.

Run `swift test` in `Packages/HealthCore` on this Linux VM; it must pass. Commit with a Conventional Commit message, for example `feat(today): add the nutrient breakdown behind Today's totals`, ending with the trailers:

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01WX2DCVJUt8MCcboQ5vXBwS

Run git commands one at a time (compound commands mentioning git are refused).
</details>

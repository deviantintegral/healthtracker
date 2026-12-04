---
id: 1
group: "rules"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swift
  - unit-testing
complexity_score: 5
---
# Repeat-logging rules in HealthCore

## Objective
Put every "what to repeat and how" rule in Foundation-only HealthCore, with Linux tests: recent-food ranking, last amount and its prefill check, the re-log snapshot choice, the Log Again target meal, and paste timing.

## Skills Required
Swift value types and pure functions; Swift Testing.

## Acceptance Criteria
- [x] `Packages/HealthCore/Sources/HealthCore/QuickLogging/` holds the rules, generic over the caller's food and meal identifiers so HealthStore can pass `PersistentIdentifier`s.
- [x] Recent foods: distinct foods, most recently logged first, limit 10 by default, entries without a food skipped, ties broken by a stable key.
- [x] Last amount: the most recently logged amount for a food; the prefill helper returns it only when it still scales against the food's current label.
- [x] Re-log snapshot choice: current label when the food exists and the amount scales against it, otherwise the old snapshot.
- [x] Log Again target: an entry on today goes back into its own meal; otherwise the latest of today's meals with the same type, or a new meal of that type. Whole meals on today are not offered.
- [x] Paste timing: the source's local time of day on the shown day, in the current time zone, including onto today when that time is later than now.
- [x] `cd Packages/HealthCore && swift test` exits 0 with tests covering each rule.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only (CLAUDE.md). Swift 6: types `Sendable` and `Equatable`/`Hashable`.

## Input Dependencies
None. Uses plan 3's `EntryAmount`, `LabelBasis`, `ServingScaler`, `MealType` and `LoggedDay`.

## Output Artifacts
`RecentFoods`, `AmountPrefill`, `RelogRule`, `LogAgainRule`, `PasteRule` for task 3 (HealthStore helpers) and task 4 (picker).

## Implementation Notes
<details>

- `LoggedFoodUse<FoodID>` { foodID: FoodID?, key: String (the entry's syncID), loggedAt: Date, amount: EntryAmount }. `RecentFoods.rank(_:limit:) -> [RecentFood<FoodID>]` where `RecentFood` carries `foodID`, `lastAmount`, `lastLoggedAt`. Sort by `loggedAt` descending, then `key` ascending.
- `AmountPrefill.initialAmount(lastAmount:basis:servingSizes:) -> EntryAmount?`.
- `RelogRule.source(amount:currentLabel:) -> RelogSource` (`.currentLabel` / `.previousSnapshot`), where `currentLabel` is an optional `(basis, servingSizes)` struct.
- `MealSlot<MealID>` { id, mealType, timestamp, day }. `LogAgainRule.target(forEntryIn:today:todaysMeals:)` returns `.existing(id)` or `.newMeal(type)`; `target(forMeal:today:todaysMeals:)` returns `nil` for a meal on today.
- `PasteRule.timestamp(of:sourceTimeZone:onto:timeZone:) -> Date` keeps hour, minute and second.
- Test philosophy: write a few tests, mostly integration. Test custom logic and edge cases (deleted foods, ties, several meals of a type, time zones); don't test trivial initialisers.
</details>

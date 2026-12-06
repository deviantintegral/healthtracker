---
id: 2
group: "store"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - swift
  - swiftdata
complexity_score: 3
execution_profile: "standard-implementation"
---
# HealthStore: DaySummary keeps the breakdown's inputs

## Objective
Make `DaySummary.load` keep, from the records it already reads, the day's entries as `DayEntry` values, the goal's start day and the activity record's `updatedAt`, so the Today inspector needs no second query.

## Skills Required
Swift and SwiftData in `Packages/HealthStore`.

## Acceptance Criteria
- [ ] `Packages/HealthStore/Sources/HealthStore/DaySummary.swift` gains `public let entries: [DayEntry]`, `public let goalEffectiveFrom: LoggedDay?` (the `effectiveDay` of the goal in effect) and `public let activityUpdatedAt: Date?` (from the `DailyActivity` that `DailyActivityStore.activity(for:in:)` returns). `nutrition` is still computed from the same entries (`DailyNutrition.total(logged: entries.map(\.nutrition))`). Add `public func breakdown(of nutrient: Nutrient) -> NutrientBreakdown`.
- [ ] Each `DayEntry` comes from a `FoodEntry`: `id` from the entry's `syncID` (check its type in `SchemaV11.swift`), `name`, `brand`, `mealType` and `mealTime` from its meal (check the real `Meal` property names), `amount`, `nutrition: loggedNutrition`. Use the current typealiases (`FoodEntry`, `Meal`), never `SchemaV11.*`.
- [ ] Existing users (HealthIntents' `SiriActions`/`AskIntents`, `WatchLogging.swift`, tests) still compile; update any that call `DaySummary`'s memberwise init.
- [ ] A HealthStore test, next to the existing `DaySummary` tests (`grep -rn DaySummary Packages/HealthStore/Tests`), checks for a day with two meals, an entry missing a nutrient, a goal and activity: the entries' count, `DailyNutrition.total(logged: summary.entries.map(\.nutrition)) == summary.nutrition`, `summary.breakdown(of: .energy).total == summary.eatenKilocalories`, `goalEffectiveFrom` and `activityUpdatedAt`.
- [ ] `cd Packages/HealthCore && swift test` still passes on Linux. HealthStore can't build on Linux; the orchestrator verifies it on a Mac VM. Read your code carefully for compile errors and warnings (CI fails on warnings).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthStore is Apple-only SwiftData; never import SwiftUI, UIKit or AppKit. No schema change and no backup change: nothing stored changes.

## Input Dependencies
Task 1's `DayEntry` and `NutrientBreakdown` in HealthCore.

## Output Artifacts
`DaySummary.entries`, `goalEffectiveFrom`, `activityUpdatedAt` and `breakdown(of:)` for the Today UI (task 3).

## Implementation Notes
<details>
Look at `Queries.swift` (`Meal.on`, `CalorieGoal.inEffect`) and `DailyActivityStore.swift`. Iterate meals, then each meal's entries, so each entry is mapped with its meal rather than through the entry's back-reference.

Test philosophy (mandatory): write a few tests, mostly integration; one focused test is enough here. Don't test trivial getters.

Commit with a Conventional Commit message (for example `feat(today): keep each entry's inputs in DaySummary`) ending with the trailers:

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01WX2DCVJUt8MCcboQ5vXBwS

Run git commands one at a time.
</details>

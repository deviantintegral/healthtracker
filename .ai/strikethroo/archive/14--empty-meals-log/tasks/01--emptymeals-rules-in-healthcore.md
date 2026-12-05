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
# EmptyMeals rules in HealthCore

## Objective
Add a Foundation-only `EmptyMeals` type in HealthCore's `Daily` folder with the typical times per meal type, which types need an empty meal on a day, and an empty meal's time, plus Linux tests.

## Skills Required
Swift (Foundation calendar handling) and Swift Testing.

## Acceptance Criteria
- [ ] `EmptyMeals.typicalTime(of:)` returns 8:00, 12:00, 18:00, 15:00 for Breakfast, Lunch, Dinner, Snack.
- [ ] `EmptyMeals.missingTypes(saved:unsaved:)` returns the `MealType.allCases` (in order) with no saved and no unsaved meal.
- [ ] `EmptyMeals.time(for:on:now:timeZone:fixed:)` returns the fixed time if given; the current minute (truncated) when `day` is today in `timeZone`; otherwise the typical time on that day in that zone, including on a daylight-saving change day.
- [ ] `cd Packages/HealthCore && swift test` passes, including the new `EmptyMealsTests`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Daily/EmptyMeals.swift`, `Packages/HealthCore/Tests/HealthCoreTests/EmptyMealsTests.swift`. Foundation only.

## Input Dependencies
`MealType`, `LoggedDay` in HealthCore.

## Output Artifacts
Public `EmptyMeals` API used by the app's Log view (task 2).

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; test custom logic and edge cases (empty day, some logged, unsaved fills slot, today vs past/future, minute truncation, fixed wins, DST change), not trivial getters or framework behaviour.

Use a gregorian calendar with `timeZone` set; build the typical time with `calendar.date(bySettingHour:minute:second:of:matchingPolicy: .nextTime ...)` from `day.start(in:)`, so a time in a DST gap moves forward. Today means `LoggedDay(date: now, timeZone:) == day`. Truncate to the minute.
</details>

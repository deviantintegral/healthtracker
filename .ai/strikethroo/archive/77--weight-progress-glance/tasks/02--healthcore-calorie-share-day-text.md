---
id: 2
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# HealthCore: calorie budget share, day wording and month grouping

## Objective
Add the rules for Today's calorie bar (eaten share of goal plus Active Energy) and for weight rows ("Today", "Yesterday", "Mon, Dec 14", year only outside this year; month sections), tested on Linux.

## Skills Required
Swift (HealthCore) and Swift Testing.

## Acceptance Criteria
- [ ] Beside `RemainingCalories` in `Packages/HealthCore/Sources/HealthCore/Daily/DailyCalculations.swift`, a value type (for example `CalorieBudget`) built from goal, eaten and Active Energy gives the budget (goal + active, or goal alone without activity) and the eaten share: `nil` without a goal, clamped to 0…1, 1 when over; with a budget ≤ 0, 0 when nothing was eaten and 1 otherwise. It agrees with `RemainingCalories.compute` (budget − eaten == remaining).
- [ ] A day-wording helper (for example `DayText.title(for:today:timeZone:locale:)`) returns "Today", "Yesterday", or a weekday + abbreviated month + day date, adding the year only when the day's year differs from today's.
- [ ] A month-grouping helper returns sections (month start + title like "December 2026") for a list of dates, newest first, preserving the input order within a section, in a given time zone.
- [ ] `cd Packages/HealthCore && swift test` passes with tests for: no goal, no activity, under, exactly at, over, zero/negative budget; today, yesterday, earlier this year, another year, a date near midnight in a non-UTC time zone; grouping across a year boundary.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- HealthCore only (Foundation). Use `LoggedDay` and `Date.FormatStyle` with explicit locale and time zone so tests are deterministic (`en_CA` or `en_US_POSIX` as existing tests do).
- No warnings.

## Input Dependencies
None.

## Output Artifacts
Calorie share type (task 6) and day/month helpers (task 4; plan 71 may reuse the day wording).

## Implementation Notes
<details>
<summary>Guidance</summary>

- Look at `WeightGoalText.dayText` for the existing date-style pattern (year only when it differs).
- Localised strings: "Today" and "Yesterday" as whole words; avoid concatenating fragments.
- Put the day/month helpers in a sensible existing folder (for example `Daily/` or a new `Dates/` file); keep the names short and documented.
- Test philosophy: write a few tests, mostly integration. Test custom business logic, calculations and edge cases; don't test framework behaviour, trivial getters or static configuration; combine related scenarios into parameterised tests.
</details>

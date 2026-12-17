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
# HealthCore rules for the Log day view and moving foods

## Objective
Add the Foundation-only rules the plan puts in HealthCore, with Linux tests: the meal display order (A7), the relative day label (A6), the compact summary's wording case (A5), the Move To targets and labels (A8), and the destination meal for a day-and-type change (user request).

## Skills Required
Swift (Foundation only) and Swift Testing in `Packages/HealthCore`.

## Acceptance Criteria
- [ ] `EmptyMeals` has an order function: saved meals by time; empty meals by set time, else their type's typical time on the day (never the clock); ties: saved first, then `MealType.allCases`, then stable ID. Its doc comments no longer claim display order is `MealType.allCases`.
- [ ] A day label rule returns today, yesterday, tomorrow, or a date with weekday (year only when not the current year), tested in a fixed locale and time zone.
- [ ] The summary wording case (eaten and left, eaten and over, eaten only) comes from `RemainingCalories.display` in HealthCore (reuse plan 69's if it already exists; add only what's missing).
- [ ] A Move To rule (beside `LogClipboardRule` in `QuickLogging`) returns the day's meals except the one all chosen foods are in, in display order, with a time added to the label only when two targets share a meal name; it also marks, per meal type, the target the ⌃⌘1–4 shortcut lands on (latest saved of that type, else that type's empty meal).
- [ ] A destination rule for (target day, meal type, the day's saved meals of that type, source meal type and time, now, time zone) returns: no move (same type and day), the latest saved meal of that type, or a new meal time (`PasteRule.timestamp` when type unchanged; `EmptyMeals.time(for:on:now:timeZone:)` when type changed).
- [ ] `cd Packages/HealthCore && swift test` passes, including tests for: 15:00 snack before 18:00 dinner; two saved meals of one type; an empty meal with a set time; today's clock-following empty meals not moving; a daylight-saving day; the destination rule's three outcomes and the two-meals-of-a-type case.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthCore must not import Apple-only frameworks. Strings shown to people stay localisable whole sentences (`docs/ui-text.md` rule 14); where the rule returns a case, the app formats it.

## Input Dependencies
Plan 69 merged to `main` (start from a fresh branch off `origin/main`). Read what plan 69 added to HealthCore before adding anything, to avoid duplicates.

## Output Artifacts
Public HealthCore APIs used by tasks 2–6.

## Implementation Notes
<details>
Files: `Packages/HealthCore/Sources/HealthCore/Daily/EmptyMeals.swift` (order), `Daily/LoggedDay.swift` or a new `Daily/DayLabel.swift` (label), `QuickLogging/QuickLogging.swift` (Move To targets, destination). Use generic `ID: Hashable` parameters like `EmptyMeals.savedMeal` so the app can pass `PersistentIdentifier`s and the tests strings.

Do not reuse `SpokenLogTarget.make` for the destination rule: its times (12:30, 18:30, now for the hour's type) are Siri's, not the Log's (plan Clarifications, refinement row).

Test philosophy (copy for every test task): write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases of core functionality and integration points. Don't test framework behaviour, trivial getters or obvious code. Combine related scenarios into a few tests.
</details>

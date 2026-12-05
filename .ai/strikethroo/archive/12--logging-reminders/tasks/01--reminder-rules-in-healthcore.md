---
id: 1
group: "rules"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - unit-testing
complexity_score: 5
---
# Reminder rules in HealthCore

## Objective
Add the Foundation-only reminder model and planner (`Reminder`, `ReminderSettings`, `ReminderPlanner`, notification text) plus the "today's meal of a type" target rule, with Linux tests.

## Skills Required
Swift value types and date/calendar handling; Swift Testing.

## Acceptance Criteria
- [x] `Reminder` enum: `breakfast`, `lunch`, `dinner`, `weight` (`CaseIterable`, `Codable`, `Sendable`), with `mealType: MealType?` (nil for weight) and a default time of day: 9:00, 13:00, 19:00, 8:00.
- [x] `ReminderSettings` (`Codable`, `Equatable`, `Sendable`): per reminder, on/off and hour+minute. Default: all off at default times. Decoding tolerates missing keys (falls back to defaults).
- [x] `ReminderPlanner.plan(settings:loggedState:now:calendar:days:)` returns `[PlannedReminder]` (identifier, fire date, reminder kind, title, body), sorted by fire date. Window: `days` (default 7) local days starting today in `calendar.timeZone`. Leaves out: off reminders, fire dates `<= now`, days whose meal type has an entry, days with a weight. A time skipped by a daylight-saving jump resolves to the next valid time.
- [x] Logged state type: per `LoggedDay`, the set of `MealType`s with at least one entry plus whether the day has a weight.
- [x] Identifier is stable: `"reminder.<kind>.<yyyy-MM-dd>"`; a static prefix and a parser back to the `Reminder` kind.
- [x] Text: "Log breakfast" / "You haven't logged breakfast today." (likewise lunch, dinner) and "Log your weight" / "You haven't logged your weight today."
- [x] `LogAgainRule.target(forMealType:today:todaysMeals:)` returns the latest of today's meals of that type, else `.newMeal(type)`; `target(forEntryIn:…)` reuses it.
- [x] `cd Packages/HealthCore && swift test` exits 0 with tests for: all off → empty; past times today skipped, future today kept; 7-day window; logged meal and weight days skipped; a meal type with no entry still planned; a daylight-saving spring-forward day and fall-back day keep local wall time; identifier round-trip; settings decode from partial JSON; target-for-type picks the latest meal or a new meal.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- `Packages/HealthCore/Sources/HealthCore/Reminders/Reminders.swift` (new folder); tests in `Packages/HealthCore/Tests/HealthCoreTests/ReminderPlannerTests.swift` using Swift Testing.
- Foundation only.
- The target rule goes in `QuickLogging/QuickLogging.swift` next to `LogAgainRule`.

## Input Dependencies
None.

## Output Artifacts
Public API used by HealthStore (logged state) and the iOS app (scheduler, settings UI, tap routing).

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test the planner's custom logic and edge cases (off, past, logged, window, DST); don't test trivial getters or Codable synthesis beyond the tolerant decoding.

- Pure static planner. Today = `LoggedDay(date: now, timeZone: calendar.timeZone)`; for each offset 0..<days, fire date = `calendar.date(from: DateComponents(year:month:day:hour:minute:))`, resolving DST gaps forward.
- Body wording uses lowercase meal names via a private helper; don't change `MealType.name`.
</details>

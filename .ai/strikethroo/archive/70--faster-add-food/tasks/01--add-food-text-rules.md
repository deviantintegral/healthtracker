---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - unit-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# Add Food text rules in HealthCore: destination and catalogue count

## Objective
Add a Foundation-only HealthCore function that turns a meal type and a logged day (relative to today) into Add Food's destination subtitle: "Lunch · Today", "Dinner · Yesterday", "Breakfast · Tue, Dec 15" (year added outside the current year), and a rule that rounds the Reference Foods catalogue's size for the search-scope footer (12,345 → "12,000+"; under 1,000 the exact number). Plan 70, finding A3 and "Search scope".

## Skills Required
Swift (Foundation only) and Swift Testing on Linux.

## Acceptance Criteria
- [ ] A public function in `Packages/HealthCore/Sources/HealthCore/QuickLogging/QuickLogging.swift` (or a new file in that folder) returns the destination text from a `MealType`, a `LoggedDay` and today's `LoggedDay` (plus locale/calendar inputs as the existing day formatting needs).
- [ ] A public function returns the rounded count text ("12,000+") from an `Int`, using the locale's grouping; exact below 1,000.
- [ ] Tests cover today, yesterday, an earlier day this year, and a day in another year; and the count below 1,000, at an exact thousand, and above.
- [ ] `cd Packages/HealthCore && swift test` passes on Linux with no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- HealthCore must not import Apple-only frameworks.
- Meal names come from `MealType.name`; separator is " · " (space, middle dot, space).
- Day text: "Today", "Yesterday", else abbreviated weekday, month and day ("Tue, Dec 15"), adding the year when the day isn't in today's year. Use localised `String(localized:)`-compatible strings and `Date.FormatStyle` as other HealthCore text does.

## Input Dependencies
None.

## Output Artifacts
The destination-text function (task 5's subtitle) and the count rule (task 6's scope footer).

## Implementation Notes
<details>
Look at how HealthCore already formats days (grep for `LoggedDay` and `FormatStyle` under `Packages/HealthCore/Sources/HealthCore`) and follow that style; reuse any existing "Today"/"Yesterday" helper rather than adding a second one. Make the function deterministic for tests by taking the time zone/calendar and locale as parameters with defaults.

Test philosophy (copy for test work): write a few tests, mostly integration. Test custom logic, critical workflows, edge cases and error conditions; don't test framework behaviour, trivial getters or obvious code. Combine related scenarios into one test where it reads well.
</details>

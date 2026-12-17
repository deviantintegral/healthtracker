---
id: 3
group: "log-day-view"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Day bar label and swipe, compact summary, meals by time

## Objective
Wire A5, A6 and A7 into the Log: the day bar's label button and swipe, the one-line calorie summary under it, and the shared meal list ordered by task 1's rule.

## Skills Required
SwiftUI (iOS and macOS) and XCUITest gate tests.

## Acceptance Criteria
- [ ] `DayNavigationBar` shows the HealthCore label in a button that opens a popover with a graphical date-only `DatePicker`; Previous Day, Next Day and Today (on other days) stay; its VoiceOver label includes the full date.
- [ ] On iOS a horizontal drag past a threshold on the bar changes day; taps still open the popover; the list gets no new gesture.
- [ ] Under the bar, inside the same top inset, one line from `DaySummary.load(day:)` using plan 69's calorie summary component in a compact form: eaten and left, eaten and over, or eaten only; kcal or kJ per the energy setting; one VoiceOver element; wraps rather than truncates; updates after a log, delete or undo.
- [ ] The shared meal list (plan 69's, else `DayMealsList.meals`) uses the HealthCore order.
- [ ] Gate tests: the summary text after logging a food; the label reading Today then Yesterday after Previous Day; a 15:00 snack above an 18:00 dinner.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings, and `ios --changed` / `macos --changed` pass (or exit 75: leave to CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Mac keeps ⌘[, ⌘], ⇧⌘T (`DayCommands`). Per-window state stays `@State`. Follow `docs/ui-text.md`.

## Input Dependencies
Task 1; plan 69 merged (its shared meal list and calorie summary).

## Output Artifacts
Updated `DayNavigation.swift`, `LogView.swift` (or plan 69's shared files) and gate tests.

## Implementation Notes
<details>
First read what plan 69 merged: where the shared meal list and calorie summary live and how Today reloads its `DaySummary` on store changes; reuse that. If a compact style is missing, add it to the shared component, never a Log-only copy.

Existing UI test classes for the Log are in the `log` group of `.github/scripts/ui-test-selection.sh` (`EmptyMealsTests`, `LoggingFlowTests`, …). Put the tests there, or in a new `LogDayTests` class added to that group (run `--check`).

The today empty meals still display the clock (A10 is a follow-up issue); only their sort position changes.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases of core functionality and integration points. Don't test framework behaviour, trivial getters or obvious code. Combine related scenarios into a few tests.
</details>

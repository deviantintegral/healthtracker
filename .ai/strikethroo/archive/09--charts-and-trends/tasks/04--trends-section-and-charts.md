---
id: 4
group: "app"
dependencies: [3]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
  - swift-charts
complexity_score: 7
complexity_notes: "Three charts share one card layout, selection pattern and empty-state rules; splitting them would duplicate that scaffolding. Mac range commands and the UI tests are separate tasks."
---
# Trends section with weight, calories and macros charts

## Objective
Add the Trends section (fifth tab, sidebar row, View > Trends ⌘5) with a range picker and three demo-ready Swift Charts cards.

## Skills Required
SwiftUI layout, Swift Charts.

## Acceptance Criteria
- [x] `AppSection.trends` (system image `chart.xyaxis.line`) after Weight; the iOS tab, sidebar row and ⌘5 come from existing plumbing.
- [x] A segmented range picker; range kept per window in `@SceneStorage`.
- [x] Weight card: weigh-ins as points, trend as a line, non-zero-based y-axis, headline = trend change in the user's weight unit.
- [x] Calories card: eaten bars, budget solid line with points, goal dashed step line; headline = average eaten vs average budget plus "on budget N of M days", in the user's energy unit.
- [x] Macros card: protein, carbohydrate and fat lines with distinct symbols and line styles; incomplete days marked "≥"; a row of average shares.
- [x] Empty states with real copy and a next step: No Weights (New Weight Entry), no weights in range (names the range), No Meals Logged (Log a Meal; replaces the calories and macros charts), no calorie goal footnote with a button that opens Settings.
- [x] Tap/drag (iOS) or hover (Mac) selects the nearest day or week and shows its values in a label and a rule mark.
- [x] Each chart has an accessibility label and summary value; marks have labels and values.
- [x] Refreshes on data changes (`@Query`) and at midnight (`.NSCalendarDayChanged`).
- [x] Cards stack on iPhone and use an adaptive grid on iPad and Mac. System colours and materials only.
- [x] CI compiles the app for iOS and macOS (unverifiable on Linux).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI + Swift Charts (Apple framework, no new dependency). App code can't be built on Linux.

## Input Dependencies
Task 3's `TrendLoader`; existing `NewItem`, units, `SettingsView`.

## Output Artifacts
`HealthTracker/Trends/` views and accessibility identifiers used by tasks 5 and 6.

## Implementation Notes
<details>

- `TrendsView` owns `@SceneStorage("trendRange")`, `today` and the picker; an inner content view builds `@Query`s windowed on the range (like `TodayView`) and is re-identified by range and day.
- Selection state lives inside each card, so hovering doesn't reload the report.
- Use `.chartXSelection(value:)`, `.value("Day", date, unit: .day / .weekOfYear)` for every mark so lines centre on bars.
- Identifiers: `trends-range`, `trends-weight-chart`, `trends-calories-chart`, `trends-macros-chart`, `trends-*-selection`, `trends-*-headline`.
</details>

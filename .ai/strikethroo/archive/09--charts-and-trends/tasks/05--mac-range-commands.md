---
id: 5
group: "app"
dependencies: [4]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
complexity_score: 3
---
# View menu range commands for Trends

## Objective
Add View > Week, Month, 6 Months and Year (⌥⌘1–⌥⌘4), enabled only when the focused window shows Trends.

## Skills Required
SwiftUI commands and focused values.

## Acceptance Criteria
- [x] A focused scene value exposes the Trends range binding only while Trends is shown.
- [x] Four View menu items with ⌥⌘1–⌥⌘4 and a check mark on the current range; disabled outside Trends.
- [x] Each window keeps its own range (the binding is per scene).
- [x] CI compiles on macOS and iOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Follows the `SectionCommands` / `selectedSection` pattern.

## Input Dependencies
Task 4's `TrendsView` range state.

## Output Artifacts
`TrendRangeCommands`, registered in `HealthTrackerApp`; used by task 6's macOS UI test.

## Implementation Notes
<details>

- `extension FocusedValues { @Entry var trendRange: Binding<TrendRange>? }`, set with `.focusedSceneValue` in `TrendsView`.
- Use `Toggle`s bound to "range == r" so the menu shows the current range.
</details>

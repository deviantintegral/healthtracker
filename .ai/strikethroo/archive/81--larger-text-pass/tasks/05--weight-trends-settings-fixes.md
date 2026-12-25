---
id: 5
group: "phase-2-fixes"
dependencies: [2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
complexity_notes: "Refined 2026-12-25 from task 2's results."
execution_profile: "standard-implementation"
---
# Larger-text fixes: Weight, Trends and Settings

## Objective
Fix every problem "Phase 1 Results" records for Weight and the Log Weight form, Trends' ranges and summary lines, My Goals (including Birth Date), and the Settings root rows, so they read and work at accessibility text sizes without changing the default-size or Mac layouts.

## Skills Required
`swiftui`: adaptive layout with Dynamic Type.

## Acceptance Criteria
- [x] Each "Phase 1 Results" row for these screens marked as a problem (not "issue") is fixed; rows marked OK are left alone.
- [x] Fixes use `ViewThatFits` or `AnyLayout` on `dynamicTypeSize.isAccessibilitySize`, let text wrap, and keep controls at full size. `git diff origin/main -- HealthTracker | grep -n "^+.*\(minimumScaleFactor\|\.dynamicTypeSize(\)"` prints only the day bar's existing scale factor, which moved and is off at accessibility sizes.
- [x] Accessibility identifiers and UI text are unchanged (unless `docs/ui-text.md` requires otherwise).
- [x] If a fixed state needs a different view to show it, the matching `LargerTextTests` step is updated.
- [x] `scripts/mac-vm/run.sh build` passes with no warnings, and `scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/LargerTextTests` shows the fixed screens (or exit 75: CI on the ready PR).

## Technical Requirements
iOS layout only; `isAccessibilitySize` is false on the Mac. No HealthCore change.

## Input Dependencies
Task 2's "Phase 1 Results" table, merged on `main`.

## Output Artifacts
Layout fixes in the app's views for these screens.

## Concrete Fixes

From the 2026-12-25 refinement. Each applies only at accessibility text sizes.

- Trends (`Trends/TrendCards.swift`): legends and macro shares stack; the y-axis labels only its first and last lines, with the unit at the other side; days label only the first date; the "≥" marks are whole; a chosen day's values aren't cut at two lines; Goal Weight is named in the legend or under the chart.
- Settings root (`Settings/SettingsView.swift`): the title without its icon. (The icon above the title was tried first: the taller rows pushed the last panes off the screen.)
- Backup rows (`Settings/DataSettingsSection.swift`): the button under the text.
- Backup & Restore's title: the inline title, which reads whole.
- Not changed: Trends' range picker (user's decision).

## Implementation Notes
<details>
<summary>Guidance</summary>

- Start by re-reading "Phase 1 Results" and the screenshots for these screens; if `st-refine-plan 81` already rewrote this task with concrete fixes, follow those.
- Known candidate (D17): the Settings root's `Label(pane.title, systemImage:)` rows in `SettingsView` hyphenate ("Re-minders") and wrap under the icon at accessibility sizes; let the title read whole by stacking the icon above the title or dropping it there. The repeated section headers are C21, in plan 80: leave them.
- If the screenshot shows a candidate already fine (another plan fixed it), record that and change nothing.
- Read `@Environment(\.dynamicTypeSize)` in the view and switch with `let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())`, or wrap alternatives in `ViewThatFits(in: .horizontal)` (as `EntryForm` and `TodayView` already do).
- Never add `.lineLimit(1)` to names; prefer wrapping.
</details>

---
id: 3
group: "phase-2-fixes"
dependencies: [2]
status: "pending"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
complexity_notes: "Scope is set by task 2's results; refine with st-refine-plan before starting. Split the task if the results list more than a few views."
execution_profile: "standard-implementation"
---
# Larger-text fixes: Log, Add Food and amount

## Objective
Fix every problem "Phase 1 Results" records for the Log (meal headers, entries, the Log Again banner and any Undo banner), Add Food (rows with stars, search results) and the amount screen (presets, unit picker), so they read and work at accessibility text sizes without changing the default-size or Mac layouts.

## Skills Required
`swiftui`: adaptive layout with Dynamic Type.

## Acceptance Criteria
- [ ] Each "Phase 1 Results" row for these screens marked as a problem (not "issue") is fixed; rows marked OK are left alone.
- [ ] Fixes use `ViewThatFits` or `AnyLayout` on `dynamicTypeSize.isAccessibilitySize`, let text wrap, and keep controls at full size. `git diff origin/main -- HealthTracker | grep -n "^+.*\(minimumScaleFactor\|\.dynamicTypeSize(\)"` prints nothing.
- [ ] Accessibility identifiers and UI text are unchanged (unless `docs/ui-text.md` requires otherwise).
- [ ] If a fixed state needs a different view to show it, the matching `LargerTextTests` step is updated.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings, and `scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/LargerTextTests` shows the fixed screens (or exit 75: CI on the ready PR).

## Technical Requirements
iOS layout only; `isAccessibilitySize` is false on the Mac. No HealthCore change.

## Input Dependencies
Task 2's "Phase 1 Results" table, merged on `main`.

## Output Artifacts
Layout fixes in the app's views for these screens.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Start by re-reading "Phase 1 Results" and the screenshots for these screens; if `st-refine-plan 81` already rewrote this task with concrete fixes, follow those.
- Known candidates (A18): the meal header in `LogView` (one `HStack`: name · time, energy, Meal Actions menu) should put energy on its own line under name · time at accessibility sizes, keeping the menu reachable; `LogAgainBanner` (one `HStack` in a capsule) should stack the message above Show Today and Dismiss when they don't fit (`ViewThatFits`). Plan 71 keeps the favourite star's VoiceOver label.
- If the screenshot shows a candidate already fine (another plan fixed it), record that and change nothing.
- Read `@Environment(\.dynamicTypeSize)` in the view and switch with `let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())`, or wrap alternatives in `ViewThatFits(in: .horizontal)` (as `EntryForm` and `TodayView` already do).
- Never add `.lineLimit(1)` to names; prefer wrapping.
</details>

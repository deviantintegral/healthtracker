---
id: 4
group: "weight-screen"
dependencies: [2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Weight screen: Log Weight wording, focused form, scannable rows, empty state

## Objective
Apply the small Weight findings: "Log Weight" everywhere (D10), a new weight form that opens focused with the last weight as placeholder and a "Date" row (C14, D19), rows titled by day with the time below and the value in primary colour under month headers (C13, D18), an empty state with Log Weight and Connect Apple Health (C12, D9), and the Weight tip's trend sentence (C1).

## Skills Required
SwiftUI and XCUITest.

## Acceptance Criteria
- [ ] Wording: Weight toolbar button "Log Weight" (`add-weight` kept); form title "Log Weight" for a new weight, "Edit Weight" kept; File menu "Log Weight…" (`HealthTracker/App/NewItemCommands.swift`); Trends' empty and no-recent buttons "Log Weight" (`trends-new-weight` kept). `grep -rn "New Weight Entry\|Record your weight" HealthTracker HealthTrackerUITests` returns nothing.
- [ ] Empty Weight: "No Weights", "Log your weight to track it over time.", a Log Weight button (`weight-empty-log`), and on iOS `ConnectHealthPrompt` (with an identifier parameter; Weight's is `weight-connect-health`, Today's stays `today-connect-health`). Trends' "No Weights" card uses the same sentence.
- [ ] Form: for a new weight, the Weight field is focused when the sheet appears (iOS and macOS, including from a reminder); placeholder is the latest weight in the display unit ("Weight" when none); the date picker label is "Date"; Save disabled until a value is typed. Editing doesn't move focus.
- [ ] Rows: title from task 2's day wording, secondary line the time, then note and Health source; value in primary colour; month section headers from task 2's grouping. Swipe to delete, Mac Delete command, context menu and inspector selection still work (delete by entry, not flat offset).
- [ ] `WeightTip` message says progress is measured from the trend weight, which smooths out daily ups and downs; title unchanged.
- [ ] UI tests: `LoggingFlowTests` weight flow types a value without tapping the field first and its Mac menu loop uses "Log Weight…"; `ReminderTests` (iOS) expects the "Log Weight" navigation bar with the field focused; `TrendsTests` uses the new button title if it matches by label; a gate check (in the class that already seeds weights, `FoodsWeightInspectorTests` or `HealthUITests`) that a row today reads "Today" and that the empty state has `weight-empty-log`. Evidence screenshots of the empty Weight screen, the history list and the focused form (light, dark, larger text), plus the screen recording described in the plan's Self Validation.
- [ ] `scripts/mac-vm/run.sh build` warning-free; `ios --changed` / `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files: `HealthTracker/Weight/WeightView.swift` (rows, empty state, button), `HealthTracker/Weight/WeightForm.swift`, `HealthTracker/Shared/NumberField.swift` (an optional external focus binding), `HealthTracker/App/NewItemCommands.swift`, `HealthTracker/Trends/TrendCards.swift` (empty card text/buttons only), `HealthTracker/Onboarding/ScreenTips.swift`, `HealthTracker/Today/TodayView.swift` (`ConnectHealthPrompt` identifier parameter only), UI tests named above.
- The Siri phrase "Record my weight" in `HealthTracker/Siri/HealthShortcuts.swift` stays.

## Input Dependencies
Task 2: day wording and month grouping. Task 3 also edits `WeightView.swift` (the header); whichever runs second rebases its edits.

## Output Artifacts
Renamed strings, focused form, sectioned rows, empty state, updated tests.

## Implementation Notes
<details>
<summary>Guidance</summary>

- `NumberField` owns a private `@FocusState`; add an optional `FocusState<Bool>.Binding` (or a `Binding<Bool>` request) so `WeightForm` can focus it, keeping existing callers unchanged. Set focus in `.onAppear`/`.task` after the sheet appears, as `MealForm` and `RecipeEditor` do.
- Sectioned list: `ForEach(sections) { Section(title) { ForEach(section.weights) … .onDelete { offsets in delete(offsets.map { section.weights[$0] }) } } }`; keep `.siriEntity`, `.deleteDisabled(weight.isReadOnly)`, `List(selection:)` and the header row above the sections.
- Row value: `Text(...)` with default (primary) foreground instead of LabeledContent's secondary value styling.
- Keep `docs/ui-text.md` rules: title case on buttons, sentence case with full stop in descriptions, ellipsis only on the menu command.
- Test philosophy: write a few tests, mostly integration. Test critical user workflows; don't test framework behaviour or trivial strings beyond what the flows need.
</details>

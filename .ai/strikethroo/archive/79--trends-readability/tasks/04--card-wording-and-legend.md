---
id: 4
group: "trends-views"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Trends cards: one term per figure, legend always shown, goal row below the chart

## Objective
Name every Calories figure with the glossary's words and label the headline (C7); keep the legend visible with a chosen day's readout on its own clearable line, and move the Goal Weight row below the weight chart (C8).

## Skills Required
SwiftUI (Trends views) and the project's UI text rules.

## Acceptance Criteria
- [x] Calories caption with a budget: "Daily average eaten of budget · On budget \(n) of \(m) days"; the other two captions unchanged.
- [x] Footnote below the Calories chart when `hasGoal`: "Budget is your Daily Goal plus Active Energy."
- [x] "Daily Goal" replaces "Goal" for the calorie goal in the legend, readout, mark accessibility labels and the inspector's week details; the weight chart's goal annotation and VoiceOver label say "Goal Weight". `grep -n '"Goal"' HealthTracker/Trends/*.swift` prints nothing.
- [x] `LegendOrSelection` always shows the legend; the readout (same identifiers) is a line below it, shown only while a bucket is chosen. On iOS it has an icon-only Clear button (`xmark.circle.fill`, VoiceOver "Clear Selection", identifier like `trends-<card>-clear-selection`). On iOS a tap elsewhere on the card clears the card's selection without blocking its buttons. Applies to Weight, Calories and Macros. Each legend gets an identifier (`trends-weight-legend`, `trends-calories-legend`, `trends-macros-legend`) for the UI tests.
- [x] `WeightGoalHeader` (`trends.weightGoalSummary`) is below the weight chart.
- [x] `docs/ui-text.md`: Budget row added; Daily Calorie Goal and Goal Weight rows note the Trends labels (plan 79 "Documentation").
- [x] All strings are whole sentences via `String(localized:)` or `LocalizedStringKey`; no new build warnings (`scripts/mac-vm/run.sh build`, or CI).

## Technical Requirements
`HealthTracker/Trends/TrendCards.swift`, `HealthTracker/Trends/TrendsInspector.swift`, `docs/ui-text.md`. App code can't be built on Linux: verify on a Mac VM or CI and say so.

## Input Dependencies
None.

## Output Artifacts
Updated cards and glossary; identifiers used by task 6.

## Implementation Notes
<details>
<summary>Details</summary>

- Plan 79 "Views: one term per figure, labelled headline", "Views: legend and chosen day", and the clarification rows on terms, the readout and the goal row.
- Card-wide tap: add the gesture in the card's content (each card owns its `@State selection`), inside `#if os(iOS)`. SwiftUI buttons inside win over a parent `.onTapGesture`. Don't change `BucketSelection`'s chart behaviour (tap on the chosen bucket or outside the plot already clears; the Mac clears on hover end).
- Keep the legend's `.font(.footnote)` / secondary style; the readout keeps `.footnote.weight(.semibold)` and `.monospacedDigit()`; drop the fixed `minHeight: 34` swap logic.
- Don't touch Today (plan 69 owns it) or the weight headline's value/caption (plan 77 may change it).
</details>

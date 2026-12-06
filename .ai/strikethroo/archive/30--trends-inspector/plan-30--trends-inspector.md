---
id: 30
summary: "Show a clicked Trends day's details, or a week's averages, in the inspector on Mac and iPad"
created: 2026-12-04
---

# Plan: Trends Inspector: Daily Details Where You Click

## Original Work Order

> **#92 Do something useful with the right-hand sidebar on the Trends view**
>
> Perhaps Daily details based on where you click?

Batch instruction: one consistent inspector design across Log, Today and Trends.

This plan was split out of plan 21 (inspector-pane) on 2026-12-04 at the user's request. Plan 21 keeps the shared inspector and the Log; this plan takes the Trends inspector.

## Plan Clarifications

These rows moved from plan 21 when it was split. Each keeps its original source. The shared decisions (platforms, shown by default, the layout, ⌥⌘I, no data change) stay in plan 21 and apply here.

| Question | Answer |
| --- | --- |
| Is plan 21 split, and what does this plan cover? (split) | User (2026-12-04): plan 21 was split into four plans so that each lands as one PR. This plan (30) covers the Trends day and week details (#92). It depends on plan 21. |
| Which platforms, and is the inspector shown by default? | User, recorded in plan 21: Mac and iPad in regular width; iPhone and compact iPad keep today's behaviour, so Trends keeps its in-card readout there. The inspector is shown by default and selection doesn't open a hidden one. See plan 21. |
| What does the Trends inspector show? | Assumption from #92 ("Daily details based on where you click"): clicking (Mac) or tapping (iPad) a day in any chart shows that day's details: the same Calories and Nutrients summary Today shows, for that day, plus its weight. On the 6-month and year ranges, where a chart point is a week, it shows that week's averages from `TrendReport` instead. With nothing clicked, it shows the latest day or week. Previous and Next buttons step through the range, so the keyboard and VoiceOver can reach every day without the pointer. |
| What happens to Trends' hover readout on the Mac? | Auto-resolved from `BucketSelection` in `TrendCards.swift`: hover keeps setting each card's own readout. A click sets the inspected day, shared by all three cards, shown with its own rule mark. Hover alone would change the inspector too fast to read. |

## Executive Summary

Trends shows charts whose points can only be read one card at a time, through a hover (Mac) or tap (iOS) readout. This plan uses plan 21's shared inspector on Mac and on iPad in regular width:

- **Trends**: click a day on any chart to see that day's details. On weekly ranges, that week's averages.

The day view reuses Today's Calories and Nutrients rows, read-only, through a view extracted from `TodayView`. It is all SwiftUI, verified only in CI and on a Mac. iPhone and compact iPad keep their in-card readouts.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Trends charts show a hover (Mac) or tap (iOS) readout inside each card. | Clicking a day shows its full details in the inspector. Hover readouts stay. | #92. |
| After plan 21, Trends' inspector shows only the shared empty state. | It shows the inspected day or week, defaulting to the latest. | #92. |

### Background

- `TrendsView` / `TrendsContent` build a `TrendReport` (HealthCore) through `TrendLoader`. Each card in `TrendCards.swift` keeps its own `@State selection: TrendBucket?` through the `BucketSelection` modifier: hover on Mac, tap on iOS.
- Plan 21 provides the section-owned `.inspector`, the shared `InspectorPane` layout, the per-window `inspectorShown` (shown by default) and the Show/Hide button.

## Architectural Approach

```mermaid
flowchart LR
    Trends["TrendsContent<br/>inspectedBucket (shared by 3 cards)"] --> Day["Day bucket<br/>DaySummary, Today's rows, weight"]
    Trends --> Week["Week bucket<br/>TrendReport averages"]
    Day & Week --> Shell["Shared InspectorPane layout (plan 21)<br/>Previous / Next"]
```

### Trends: Daily Details Where You Click

**Objective**: Show the clicked day's details (#92).

- `TrendsContent` owns one `inspectedBucket: TrendBucket?`, shared by the three cards. `BucketSelection` keeps hover (Mac) and tap (iOS) for each card's own readout. A click on Mac, or a tap on iPad in regular width, also sets `inspectedBucket`. Every card draws a distinct rule mark at the inspected bucket. The inspected bucket is cleared when the range changes (the content is already rebuilt per range).
- **Day buckets** (Week and Month ranges): the inspector loads `DaySummary` for that day and shows the same Calories and Nutrients groups as Today, read-only, plus that day's weight from `report.weight.selection(for:)`. A shared day-summary view is extracted from `TodayView` so both use the same rows and formatting.
- **Week buckets** (6 Months and Year): the inspector shows that week's values from `TrendReport` (average eaten and budget from `CaloriePoint`, macros from `MacroPoint`, weight from `WeightSelection`), titled "Week of …" as the cards already do.
- With nothing clicked, the inspector shows the latest bucket. Previous and Next buttons in the inspector step through `report.buckets`, so keyboard and VoiceOver users can reach any day without the pointer.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Mac hover versus click in Trends**: the chart overlay's hover handler might swallow clicks.
    - **Mitigation**: add a click handler to the same overlay. Cover it with a macOS UI test that clicks a chart and reads the inspector's title.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlapping edits**: extracting the shared day-summary view touches `TodayView.swift`, which plans 22 and 29 also change.
    - **Mitigation**: rebase on `main` before opening the PR, and keep the extraction to the existing Calories and Nutrients rows.
</details>

## Success Criteria

### Primary Success Criteria

1. On Mac and regular-width iPad, clicking a day in any Trends chart shows that day's Calories, Nutrients and weight in the inspector. On 6 Months and Year it shows that week's averages. Previous and Next reach every bucket without the pointer.
2. iPhone and compact-width iPad behaviour is unchanged: Trends keeps its in-card readout.
3. The UI tests pass in CI.
4. Screenshots of every Trends inspector state below, on macOS and iPad, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm it still passes.
2. Push and confirm CI's macOS, iPhone and iPad UI test jobs pass.
3. UI tests attach screenshots (XCUITest attachments, exported to CI's `ui-media` artifact), on macOS and on iPad, in light mode, using realistic sample data (`-seed-trends YES`):
   - Trends: a clicked day on Month; a clicked week on 6 Months; the default latest bucket; a day with nothing logged.
4. Numbered screenshots record the multi-step flow (XCTest can't screen-record under `xcodebuild test`, as earlier plans found): click a Trends day → Next → Previous. Make a video from them for the PR.
5. Look at each downloaded screenshot and check it against Demo Readiness: no truncation, locale number and unit formatting, VoiceOver labels on Previous and Next.
6. Say in the PR which items only CI or a real Mac verified.

## Documentation

- README.md: the Trends section gets one sentence: on Mac and iPad the inspector shows a clicked Trends day. No AGENTS.md exists. CLAUDE.md needs no change.

## Resource Requirements

### Development Skills

SwiftUI `inspector` on macOS and iPadOS; Swift Charts overlays; XCUITest on macOS and iPad.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or the `utm-mac-1` VM), `xcodegen`. No new dependencies.

## Integration Strategy

The change is confined to the app target. It reads the existing `DaySummary` and `TrendReport`; no schema, backup, Health sync or Siri change.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 21 (inspector pane: shared inspector and Log), required. It builds on plan 21's shared inspector.
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:**
  - plan 24 (UI text review), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
- **No required order (whichever lands second rebases):**
  - plan 22 (Today summary and logging): Both change `TodayView`; plan 30 extracts a shared day-summary view from it.
  - plan 29 (Today inspector): Both change `TodayView`; plan 30 extracts a shared day-summary view from it.

- **Depends on plan 21** (shared inspector shell and Log). Land it first.
- **Plans 22 and 29** change `TodayView`, from which this plan extracts the shared day-summary view. Rebase whichever lands second.
- **Plan 24 (ui-text-review, #82)** may reword the inspector's strings. Write them plainly and in the existing style.
- Not in scope: a "Show in Log" jump from Trends, and any iPhone or compact-width change.

## Change Log

- 2026-12-04: Split out of plan 21 at the user's request so the Trends inspector (#92) lands as its own PR. Its clarifications, design, risk, criteria and screenshots moved here unchanged; nothing was re-decided. Added the `TodayView` overlap created by the split.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: TrendReport inspection helpers] --> 003[Task 003: Trends inspector UI]
    002[Task 002: Extract day-summary sections] --> 003
    003 --> 004[Task 004: Trends inspector UI tests]
```

### ✅ Phase 1: Shared Pieces
**Parallel Tasks:**
- ✔️ Task 001: TrendReport inspection helpers
- ✔️ Task 002: Extract the shared day-summary sections from TodayView

### ✅ Phase 2: Trends Inspector
**Parallel Tasks:**
- ✔️ Task 003: Trends inspector UI (depends on: 001, 002)

### ✅ Phase 3: UI Tests and Evidence
**Parallel Tasks:**
- ✔️ Task 004: Trends inspector UI tests (depends on: 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results
- HealthCore: `TrendReport.inspectedBucket(_:)`, `bucket(before:)` and `bucket(after:)` with Linux tests (`TrendInspectionTests`); `swift test` passes (292 tests).
- Today's Calories and Nutrients sections moved, unchanged, into `DaySummarySections`; Today's private `NutrientTotalRow` was replaced by the identical shared `InspectorNutrientRow`.
- Trends applies its own inspector (`TrendsInspector`): the clicked day (Today's rows plus weight) or week (average eaten, budget, goal, macros, weight), defaulting to the latest; Previous and Next buttons; View > Previous Day/Next Day (Previous Week/Next Week on weekly ranges) and Go to Today step it with their existing shortcuts (⌘[, ⌘], ⇧⌘T). Every chart marks the inspected bucket while the inspector is shown. iPhone and compact iPad are unchanged.
- `TrendsTests.testInspectorShowsClickedDayAndWeek` (Mac and iPad) and an empty-day check in `testTrendsEmptyStates`. README's Trends section updated.
- Mac VM: macOS `TrendsTests` and `TodayTests` passed (7 tests); iPad `TrendsTests` and `TodayTests/testSummaryStates` passed (5 tests). No new build warnings in the macOS log.

### Noteworthy Events
- Tasks 1 and 2 ran on Sonnet sub-agents (routed `native-override`); tasks 3 and 4 were written by the orchestrator, which already held the design context.
- Code review gate JSON line:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. [...] codex, cursor, gemini, copilot, opencode: executable not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}`
  (The readiness check fails because the reviewer can't write its readiness file in this environment; the shared brief says to record it and not fix it.)
- An independent general-purpose review of `git diff origin/main...HEAD` found nothing serious. Acted on: `.id(bucket.start)` on the day details so their windowed queries follow Previous and Next; Go to Today disabled when already on the latest bucket; the week summary reworded to "Daily averages" (budget and goal average over days with a goal, not logged days); README mentions Go to Today. Ignored: a brief ProgressView in the inspector on range change (the report is rebuilt per range); a leftover `.failed` state from the previous range (only after a load failure, which already shows an error); the `staticTexts[...]` lookup for the empty-day text (TodayTests does the same); the iPad-with-keyboard risk that a hidden Log tab still publishes `logDay` (recorded as unverified; the existing range commands rely on the same assumption).

### Necessary follow-ups
- Check ⌘[ / ⌘] on an iPad with a hardware keyboard after visiting the Log tab.
- Plan 29 changes the rows now in `DaySummarySections`; whichever PR lands second merges main.

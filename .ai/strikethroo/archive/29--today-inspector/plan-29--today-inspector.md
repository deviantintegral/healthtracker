---
id: 29
summary: "Let a Today row be selected on Mac and iPad and show in the inspector where its number came from, with the breakdown in HealthCore and tested on Linux"
created: 2026-12-04
---

# Plan: Today Inspector: Where a Number Came From

## Original Work Order

> **#87 On the Today view, allow selecting a table entry and then showing where that nutrient or other info came from in the right-hand info pane**
>
> (no body)

Batch instruction: one consistent inspector design across Log, Today and Trends.

This plan was split out of plan 21 (inspector-pane) on 2026-12-04 at the user's request. Plan 21 keeps the shared inspector and the Log; this plan takes the Today inspector.

## Plan Clarifications

These rows moved from plan 21 when it was split. Each keeps its original source. The shared decisions (platforms, shown by default, the save rule, the layout, ⌥⌘I, one item at a time, no data change) stay in plan 21 and apply here.

| Question | Answer |
| --- | --- |
| Is plan 21 split, and what does this plan cover? (split) | User (2026-12-04): plan 21 was split into four plans so that each lands as one PR. This plan (29) covers the Today inspector, the "where did this number come from" breakdown in HealthCore and its Linux tests (#87). It depends on plan 21. |
| Which platforms, and is the inspector shown by default? | User, recorded in plan 21: Mac and iPad in regular width; iPhone and compact iPad keep today's behaviour, so Today rows aren't tappable there. The inspector is shown by default and selection doesn't open a hidden one. See plan 21. |
| What does the Today inspector show, and for which rows? | Assumption from #87 ("where that nutrient or other info came from"): every row is selectable. A nutrient row (and Food, which is energy) lists the day's entries that contributed, largest first, each with its meal, amount and share of the total. Entries that don't list the nutrient are listed separately, explaining the "≥". Active Energy says it comes from Apple Health and when it was last updated. Goal says which goal is in effect and since when, with a link to Settings. Remaining shows its sum: goal − food + Active Energy. |
| Where does the "where it came from" logic live? | Auto-resolved from CLAUDE.md: the breakdown (contributions, shares, which entries lack a nutrient) is a pure function in HealthCore, tested on Linux. HealthStore's `DaySummary` gains the per-entry inputs it needs, since it already reads the day's entries. |
| What does `DaySummary` need to add for Today's inspector? (refinement) | Auto-resolved from `DaySummary.swift`, `DailyActivityStore.swift` and `SchemaV7.swift`: today it keeps only numbers. It also needs the per-entry inputs, the goal's start day (`CalorieGoal.effectiveDay`) and the activity record's `updatedAt`. All three come from records `load` already reads. |
| Where does Active Energy come from on the Mac? (refinement) | Auto-resolved from README and `project.yml`: the Mac build has no HealthKit; it gets `DailyActivity` from the iPhone through iCloud sync. So the inspector says "From Apple Health" and "Updated <time>" from `updatedAt`, without claiming the Mac read Health itself. The same wording rule applies to Health-origin weights on the Mac (plan 31). |
| Does this overlap other plans? | Auto-resolved, see Notes: plan 22 changes `TodayView.swift`. |

## Executive Summary

Today shows numbers (calories, nutrients, Active Energy, the goal, Remaining) with no way to see behind them. This plan makes each Today row selectable on Mac and on iPad in regular width, and uses plan 21's shared inspector to explain it:

- **Today**: select a row (Protein, Food, Active Energy, Goal…) to see where its number came from: which foods, how much each gave, and which foods don't list it.

The calculation behind the breakdown goes in HealthCore with Linux tests. `DaySummary` keeps the inputs it already reads. The UI uses plan 21's layout, empty and multiple-selection states and Show/Hide control. The UI is verified only in CI and on a Mac. iPhone and compact iPad are unchanged.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Today's rows are plain text. | Each row can be selected, and the inspector explains it: contributing foods and shares, missing values, the goal's source, Active Energy's source, Remaining's sum. | #87. |
| After plan 21, Today's inspector shows only the shared empty state. | It shows the selected row's breakdown. | #87. |

### Background

- `TodayView` loads a `DaySummary` (HealthStore) and draws a `List` with a Calories section and a Nutrients section (`NutrientTotalRow`). `DaySummary` has the day's `DailyNutritionTotal` (totals plus the `incomplete` set), goal and Active Energy, but not the entries behind them.
- Plan 21 provides the section-owned `.inspector`, the shared `InspectorPane` layout, the per-window `inspectorShown` (shown by default) and the Show/Hide button.

## Architectural Approach

```mermaid
flowchart LR
    Store["DaySummary.load<br/>+ entry inputs, goal start day,<br/>activity updatedAt"] --> Today["TodayView<br/>selected row"]
    Core["HealthCore breakdown<br/>(Daily/, Linux tests)"] --> Today
    Today --> I2["Source inspector"]
    I2 --> Shell["Shared InspectorPane layout (plan 21)"]
```

### Today: Where a Number Came From

**Objective**: Explain each Today row (#87).

- **HealthCore**: add a pure breakdown next to `DailyNutrition` in `Daily/`. Given a nutrient and the day's entries as value types (an ID, name, meal type, meal time, amount text and `LoggedNutrition`), it returns the contributing entries, largest first, each with its amount and share of the total. It also returns the entries that don't list the nutrient, or list it as incomplete (the "≥" cases), and the total, which must equal `DailyNutritionTotal`'s. Linux tests cover: several contributors, ties, an entry without the nutrient, an incomplete recipe portion, zero totals, and energy.
- **HealthStore**: `DaySummary.load` already reads the day's entries, goal and activity. It also keeps the entries' value-type inputs, the goal's start day and the activity's `updatedAt`, so Today doesn't query twice. HealthStore tests (macOS CI) check the inputs match the totals.
- **Today UI**: `TodayView`'s list gets single selection in regular width. Rows get stable selection tags (Goal, Food, Active Energy, Remaining, and one per nutrient). The inspector shows:
  - **A nutrient, or Food**: the total, then the contributing foods grouped by meal in time order, each with its amount and share. Then "Not listed by" with the foods missing it, and a sentence explaining why the total shows "≥".
  - **Active Energy**: the value, "From Apple Health", and when this device last received it (`DailyActivity.updatedAt`; on the Mac it arrives from the iPhone through iCloud sync), or the existing "No activity data" wording with the iOS Connect Apple Health prompt.
  - **Goal**: the goal in effect and the day it started (`CalorieGoal.effectiveFrom`), with the existing Set a Goal / Settings link.
  - **Remaining**: its sum, goal − food + Active Energy, each term with its value, matching `RemainingCalories.compute`.
- Selection is cleared when the day rolls over (Today's view is already rebuilt with `.id(today)`).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **List selection on iPad outside edit mode** (Today): single selection must not break swipe actions or context menus. (Moved from plan 21's shared risk.)
    - **Mitigation**: enable it only in regular width and outside edit mode, and keep the existing actions. iPad UI tests select rows.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlapping edits**: plan 22 changes `TodayView.swift`'s layout.
    - **Mitigation**: rebase on `main` before opening the PR. Keep the Today change to selection and the inspector, so plan 22's new top section fits around it.
</details>

## Success Criteria

### Primary Success Criteria

1. On Mac and regular-width iPad, selecting a Today nutrient row lists the foods that gave it with amounts and shares, adding up to the row's total, and names the foods that don't list it when the row shows "≥". Food, Active Energy, Goal and Remaining each explain their source.
2. iPhone and compact-width iPad behaviour is unchanged: Today rows aren't tappable.
3. `swift test` passes in `Packages/HealthCore` with the new breakdown tests. HealthStore tests and the UI tests pass in CI.
4. Screenshots of every Today inspector state below, on macOS and iPad, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the breakdown tests pass on Linux.
2. Push and confirm CI's HealthStore tests and macOS, iPhone and iPad UI test jobs pass.
3. UI tests attach screenshots (XCUITest attachments, exported to CI's `ui-media` artifact), on macOS and on iPad, in light and dark mode, using realistic sample data (`-seed-quick-logging YES`):
   - Today: Protein selected (several contributors); a "≥" nutrient with "Not listed by"; Active Energy with and without data; Goal set and not set; Remaining.
4. Look at each downloaded screenshot and check it against Demo Readiness: no truncation with long food names, locale number and unit formatting.
5. Say in the PR which items only CI or a real Mac verified.

## Documentation

- README.md: one sentence in the app overview: on Mac and iPad the inspector explains a selected Today row. No AGENTS.md exists. CLAUDE.md needs no change.

## Resource Requirements

### Development Skills

SwiftUI `inspector` and `List` selection on macOS and iPadOS; Swift in HealthCore with XCTest on Linux; XCUITest on macOS and iPad.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or the `utm-mac-1` VM), `xcodegen`, Swift on Linux for HealthCore. No new dependencies.

## Integration Strategy

The change is confined to the app target, one HealthCore file plus tests, and `DaySummary` in HealthStore. No schema, backup, Health sync or Siri change. `DaySummary`'s new field is additive, and its existing users (Siri in `HealthIntents`) ignore it.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 21 (inspector pane: shared inspector and Log), required. It builds on plan 21's shared inspector.
  - plan 22 (Today summary and logging), recommended. Both change `TodayView`, and plan 29 tags plan 22's new rows for selection.
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:**
  - plan 24 (UI text review), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
- **No required order (whichever lands second rebases):**
  - plan 30 (Trends inspector): Both change `TodayView`; plan 30 extracts a shared day-summary view from it.

- **Depends on plan 21** (shared inspector shell and Log). Land it first.
- **Plan 22 (today-summary-logging, #88 and #84)** also changes `TodayView`. Land this plan after plan 22: its larger top section replaces the Calories section's top rows, and this plan's Today row tags should cover whatever Calories rows remain plus the new summary values (Calories Remaining and Active Energy explain themselves the same way). If plan 22 adds meals to Today, selecting a logged entry there should use the Log's entry inspector (plan 21), not a second design.
- **Plan 30 (trends-inspector)** extracts a shared day-summary view from `TodayView` for the Trends day inspector. Rebase whichever lands second.
- **Plan 24 (ui-text-review, #82)** may reword the inspector's strings. Write them plainly and in the existing style.

## Change Log

- 2026-12-04: Split out of plan 21 at the user's request so the Today inspector (#87) lands as its own PR. Its clarifications, design, risks, criteria, screenshots and the plan 22 overlap moved here unchanged; nothing was re-decided.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: HealthCore nutrient breakdown] --> 002[Task 002: DaySummary keeps the inputs]
    002 --> 003[Task 003: Today selection and inspector]
    003 --> 004[Task 004: Today inspector UI tests]
```

### ✅ Phase 1: Breakdown in HealthCore
**Parallel Tasks:**
- ✔️ Task 001: HealthCore nutrient breakdown with Linux tests

### ✅ Phase 2: DaySummary inputs
**Parallel Tasks:**
- ✔️ Task 002: DaySummary keeps the breakdown's inputs (depends on: 001)

### ✅ Phase 3: Today UI
**Parallel Tasks:**
- ✔️ Task 003: Selectable Today rows and the inspector (depends on: 002)

### ✅ Phase 4: UI tests
**Parallel Tasks:**
- ✔️ Task 004: Today inspector UI tests and screenshots (depends on: 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results
- HealthCore: `DayEntry` and `NutrientBreakdown` (`Daily/NutrientBreakdown.swift`) explain a day's nutrient total: contributions largest first with shares, grouped by meal in time order, the foods that don't list it, and an optional meal-type filter. 10 Linux tests; the total and "≥" rule match `DailyNutrition`.
- HealthStore: `DaySummary` keeps the day's entries as `DayEntry` values (in a stable order), the goal's start day and Active Energy's `updatedAt`, plus `breakdown(of:mealType:)`. One new test in `QueryTests`; `BackupTests` pins `DailyActivity.updatedAt` to whole seconds, since summaries now compare it.
- App: on the Mac and regular-width iPad, Today's Goal, Food, meal-type and nutrient rows are selectable, and the Calories Remaining and Active Energy figures select on click or tap (and by a VoiceOver action). `TodayInspector` explains each. iPhone and compact iPad keep a plain list.
- UI tests: `TodayInspectorTests` (a gate test, an evidence test, an iPhone check), a `-seed-today-inspector` seed, and the class in the iPad list. README mentions the Today inspector.
- Mac VM: package tests, macOS, iPad and iPhone builds (no warnings), and `TodayInspectorTests` plus `TodayTests` all pass.

### Noteworthy Events
- Code review gate JSON line (verbatim, long reviewer stderr elided by the gate's own output): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. …","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. …"}`
- An independent review subagent reviewed the diff instead. Fixed: a nutrient no food lists showed "≥ 0" (now "Not listed", and `isIncomplete` follows `DailyNutrition`); a stale nutrient selection after its row disappears (now the empty state); meal-type filtering moved into HealthCore; "Nothing logged today." for an empty meal type; Remaining's Food term lacked "≥"; the figures had no VoiceOver action; the Mac footer claimed iCloud sync, which the default build lacks. Not changed: separately rounded Remaining terms can differ from the result by 1 (the result matches Today's own figure); arrow keys don't reach the two figures on the Mac, since they share one list row (click or VoiceOver selects them).
- Task 4 found that an identifier on the Food row's `LabeledContent` hid `today-food` on macOS, which other UI tests read; the row identifier was dropped.

### Necessary follow-ups
- Plan 30 also changes `TodayView` (this plan moved the list into `rows(_:)`); whichever lands second merges.

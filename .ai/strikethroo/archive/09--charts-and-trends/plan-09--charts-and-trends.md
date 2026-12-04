---
id: 9
summary: "Trends section with Swift Charts: smoothed weight trend, daily calories against goal plus Active Energy, and macros over time, with aggregation in HealthCore"
created: 2026-12-03
---

# Plan: Charts and Trends

## Original Work Order

> Charts and trends: weight trend, daily calories against your goal, and macros over time.

Context: plan 3 put charts and trends out of scope. Plan 4 (HealthKit syncing) imports weight history and daily Active Energy, which is what fills these charts, so this plan follows plan 4. The charts must still work with data entered only in the app.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Where do the charts live? | User: a new **Trends** section, the fifth tab on iPhone, a sidebar row on iPad and Mac, and View > Trends (⌘5). Today and Weight don't change. |
| How is the weight trend computed? | User: exponential smoothing, weighted by time, drawn over the raw weigh-ins. |
| What are daily calories compared against? | User: the goal plus that day's Active Energy (the "budget" behind Today's remaining calories), with the plain goal as a reference line. |
| How are macros shown? | User: daily grams of protein, carbohydrate and fat, plus each macro's average share of calories over the range. |
| Which time ranges? | Assumption carried from the Health app, confirmed by the coordinator as the default: Week, Month, 6 Months and Year. 6 Months and Year are drawn as weekly averages. |
| Is backwards compatibility needed? | Auto-resolved: no question arises. The plan only reads existing data and adds no schema version. |
| Does the plan depend on plan 4's code? | Auto-resolved: no. The charts read `WeightEntry.timestamp`/`kilograms` and `DailyActivity`, which exist in `SchemaV2`. Plan 4 adds data, not fields the charts need. Run this plan after plan 4 merges to avoid conflicts in shared app files. |
| Does "demo ready" apply? | Coordinator: yes. Every UI change must meet the Demo Readiness checklist being added to `POST_EXECUTION.md` (real empty states, no placeholder or debug UI, correct on iPhone, iPad and Mac in light and dark mode). |
| Today is only partly logged. Does it count in averages? | User (refinement, 2026-12-03): today's bar is drawn, but today is left out of range averages, macro shares and the on-budget count until the day is over. |
| How is the iPad layout verified? | User (refinement, asked across all plans): a shared CI step takes screenshots on an iPad simulator, only when app code changes. Add the shared iPad screenshot CI step if no earlier plan has added it yet. CI screenshots cover light and dark mode. |
| Can the user read a single day's values? | User (refinement): yes. Tapping (iOS) or hovering (Mac) a day or week shows its values. |
| Can the user browse earlier periods? | User (refinement): no. Every range ends today. |
| What does "Month" mean, and where do weekly buckets end? | Assumption (refinement): Month is the last 30 days, not a calendar month. Weekly buckets for 6 Months and Year end with the current, partial week. |

## Executive Summary

This plan adds a Trends section that answers three questions over time: where is my weight heading, how am I doing against my calorie budget, and what is my macro balance. It uses Swift Charts, which is part of Apple's SDK, so there is no new dependency. A segmented range picker switches every chart between Week, Month, 6 Months and Year, all ending today. Tapping (iOS) or hovering (Mac) a day shows its values.

All the numbers come from pure Swift in HealthCore, tested on Linux: bucketing records into days and weeks, averages that skip days with nothing logged, the time-weighted exponentially smoothed weight trend, the budget per day (the goal in effect plus Active Energy), and macro grams and energy shares. HealthStore gets one thin loader that fetches a range's records and maps them to HealthCore value types. The app draws the results. Nothing new is stored: daily totals stay computed, and there is no schema change.

The section is built to be shown to someone: designed empty states with a next step, VoiceOver descriptions for each chart, distinct line styles so nothing depends on colour alone, correct layout on iPhone, iPad and Mac in light and dark mode, and Mac menu commands with shortcuts for the section and each range. Each window keeps its own range.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No charts; four sections (Today, Log, Foods, Weight) | A fifth section, Trends, with three charts and a range picker | The user wants to see progress over time |
| Weight is a list of entries | A chart of weigh-ins with a smoothed trend line and the trend's change over the range | Daily weigh-ins are noisy; the trend shows direction |
| Calories are visible one day at a time on Today | Daily eaten calories against the budget (goal + Active Energy) and the goal, with range averages | See adherence across days and weeks |
| Nutrient totals are only per day | Daily protein, carbohydrate and fat in grams, with average shares of calories | See macro balance over time |
| HealthCore computes one day | HealthCore also aggregates ranges, weeks, averages and the weight trend | Keep logic Linux-testable, per CLAUDE.md |
| View menu has ⌘1–⌘4 | View > Trends ⌘5 and View > Week/Month/6 Months/Year ⌥⌘1–⌥⌘4 | Mac-assed: every feature has menu commands and shortcuts |

### Background

- Data available (`SchemaV2`): `WeightEntry` (timestamp, kilograms), `Meal` with time zone and `FoodEntry` nutrient snapshots, `CalorieGoal` (effective day, kcal), and `DailyActivity` (day, active kcal). `DaySummary.load` computes one day from these. `CalorieGoalSelector` picks the goal in effect and `DailyNutrition.total` sums a day and flags incomplete nutrients.
- `LoggedDay` is the local calendar day in the time zone a meal was logged in. `DayWindow` widens a UTC day by 14 hours each side, then filters by each meal's own zone. The range loader reuses that approach.
- `WeightEntry` has no stored time zone. Weigh-ins are assigned to days in the device's current time zone.
- On the Mac, weights from Health and Active Energy arrive only through iCloud sync (plan 4), so a Mac without sync shows only app-entered weights and no Active Energy. Days without Active Energy count it as 0, as Today does.
- Display units follow the per-device kg/lb and kcal/kJ preferences (`BodyWeightUnit`, `EnergyUnit`). Storage stays kg and kcal.
- Plan 4 adds a fake HealthKit gateway via a launch argument for UI tests. This plan seeds chart data the same way: a UI-test-only launch argument, never visible UI.

## Architectural Approach

```mermaid
graph LR
  subgraph HealthCore["HealthCore (Foundation, Linux-tested)"]
    Range[TrendRange: days and buckets]
    Weight[Weight trend: time-weighted EWMA]
    Cal[Calorie series: eaten, budget, goal]
    Mac[Macro series: grams and shares]
  end
  subgraph HealthStore["HealthStore (SwiftData)"]
    Loader[Trend data loader]
  end
  subgraph App["HealthTracker (SwiftUI + Swift Charts)"]
    Trends[Trends section: picker + three charts]
    Cmds[View menu: Trends ⌘5, ranges ⌥⌘1–4]
  end
  Loader --> Range & Weight & Cal & Mac
  Trends --> Loader
  Cmds --> Trends
```

### Aggregation in HealthCore

**Objective**: Put every number the charts show into pure, Linux-tested Swift.

- **Range**: an enumeration of Week (7 days), Month (the last 30 days, not a calendar month), 6 Months (26 weeks) and Year (52 weeks), each ending on the current `LoggedDay`. It gives the list of days, and for 6 Months and Year the list of weeks (weeks start on the locale's first weekday, passed in as a parameter). Range lengths are fixed so bars line up and tests are simple.
- **Day series input**: per `LoggedDay`, the nutrient totals of that day's entries (from `DailyNutrition.total`, with incomplete flags), whether anything was logged, the goal in effect (from `CalorieGoalSelector`) and the Active Energy, if any.
- **Calorie series**: per day, eaten kcal, budget kcal (goal + Active Energy, 0 when missing; no budget when there is no goal) and goal kcal. Weekly buckets average eaten kcal over the days that have something logged, and average budget and goal over the days that have a goal. Range summary: average eaten per logged day, average budget, and the number of logged days at or under budget out of logged days with a goal.
- **Macro series**: per day or week, grams of protein, total carbohydrate and total fat, averaged over logged days, with a flag when any included day's total for that macro is incomplete. The range summary gives each macro's share of macro energy using 4, 4 and 9 kcal per gram. Shares are of the three macros' combined energy, so they add up to 100%; label energy is not used, because it rarely equals the macro sum exactly.
- **Weight trend**: weigh-ins are averaged per day, then smoothed with a time-weighted exponential moving average. The smoothing factor is 0.1 per day: after a gap of `d` days the weight is `1 − 0.9^d`, so missed days don't stall or jump the line. The trend is computed over all history before the range, so the line starts at the true trend, not the first visible weigh-in. Weekly buckets show the trend at the last day of each week and the mean of that week's weigh-ins. Range summary: the trend's change from the range start to its end (or from its first point in the range when history is shorter).
- **Days with nothing logged** are excluded from averages and drawn as gaps, never as zero.
- **Today** is drawn (its bar and macro points) but is left out of every range average, the macro shares and the on-budget count, because it is still being logged. In weekly buckets, the current week's averages also leave today out. The weight trend does include today's weigh-ins, because a weigh-in is complete when it is recorded.
- **Selection values**: for a selected day or week, HealthCore gives the values the selection label shows (eaten, budget, goal, grams, raw weigh-ins and trend), so the app doesn't recompute them.
- All values are metric (kg, kcal, g). Unit conversion stays in the app's existing formatters.

### Range Loader in HealthStore

**Objective**: Fetch a range's records in a few queries and hand HealthCore value types.

- One function loads everything for a range: meals in the range's widened window (the `DayWindow` approach, then filtered by each meal's `loggedDay`), all calorie goals, `DailyActivity` rows in the range through `DailyActivityStore`'s duplicate-safe read, and all weights (needed for trend seeding; a weight history is small).
- It maps records to the HealthCore inputs and returns the three series. It never writes.
- Tests use in-memory containers: meals in other time zones near midnight, duplicate `DailyActivity` rows, goal changes mid-range, and an empty store.

### Trends Section

**Objective**: Show the three charts natively and demo-ready on iPhone, iPad and Mac.

- `AppSection` gains `trends` (system image `chart.xyaxis.line`) after Weight, so the iOS tab, the sidebar row and View > Trends ⌘5 come from the existing plumbing.
- Layout: a range picker (segmented) at the top, then three chart cards: Weight, Calories and Macros. They are stacked in a scroll view on iPhone and arranged in an adaptive grid when the width allows (iPad, Mac). Each card has a title, a headline figure from the range summary, the chart and a short legend.
- **Weight card**: raw weigh-ins as points, the trend as a line. Headline: the trend's change over the range in the user's weight unit (for example "−1.8 kg"). The y-axis is scaled to the data, not zero-based.
- **Calories card**: eaten energy as bars, the budget as a solid line with point marks, and the goal as a dashed step line. Headline: average eaten against average budget in the user's energy unit, plus "on budget N of M days".
- **Macros card**: protein, carbohydrate and fat in grams as three lines, each with its own symbol shape and line style. Days with incomplete data are marked, as on Today. Below the chart, a row shows the three average shares of calories.
- **Empty states** (`ContentUnavailableView`, with real copy and a next step):
  - No weights at all: "No Weights" with a New Weight Entry button (the existing `NewItem` request, which also switches to Weight).
  - No weights in this range: a message naming the range.
  - Nothing logged in the range: "No Meals Logged" with a Log a Meal button (`NewItem.meal`). It replaces both the Calories and Macros cards' charts.
  - No calorie goal: the calories chart still shows eaten bars, and a footnote says "Set a calorie goal to compare" with a button that opens Settings (the Settings sheet on iOS, `SettingsLink` on macOS).
- **Reading a value**: tapping or dragging on iOS, or hovering on the Mac, selects the nearest day (or week for 6 Months and Year). A rule mark and a small label show that day's values in the user's units, for example "Tue 12 Nov · Eaten 1,720 kcal · Budget 2,310 kcal". Leaving or tapping outside clears it. VoiceOver users get the same values from the marks' accessibility values.
- **Range state**: per window in `@SceneStorage`, so two Mac windows can show different ranges and windows restore their range.
- **Mac commands**: a View menu group with Week, Month, 6 Months and Year (⌥⌘1–⌥⌘4). They are enabled only when the focused window shows Trends, through a focused scene value like `selectedSection`. Undo doesn't apply: the section only reads data.
- **Refresh**: like Today, `@Query` properties trigger recomputation when weights, meals, entries, goals or activity change, and the section rebuilds when the day changes (`.NSCalendarDayChanged`).
- **Accessibility**: each chart has an accessibility label and a summary value (for example "Trend down 1.8 kg over the month"). Marks get labels and values, so VoiceOver and Audio Graphs read them. Series are told apart by shape and line style as well as colour. Text uses Dynamic Type, and the cards reflow at large sizes.
- **Visuals**: system colours and materials only. Budget, goal and the three macros use semantic colours that read in both light and dark mode. Numbers, dates and axes are formatted for the locale.

### Tests and UI Evidence

**Objective**: Lock down the maths and show the finished screens.

- HealthCore (Swift Testing, Linux): range day and week lists (including a week crossing a year boundary and a locale whose week starts on Monday); averages that skip unlogged days; budget with and without goal or activity; goal changes mid-range; weekly buckets; macro grams, incomplete flags and shares adding to 100%; trend with one weigh-in, several weigh-ins in a day, multi-day gaps and seeding from earlier history.
- HealthStore (macOS CI): the loader against in-memory data, as listed above.
- UI test `TrendsTests` (iOS Simulator and macOS): launched with a UI-test-only seed argument that fills the in-memory store with realistic data. The data is about 7 months of weigh-ins drifting from 84 to 79 kg with daily noise and missed days, and 3 to 4 meals a day of real-looking foods (oatmeal with berries, chicken salad, salmon with rice, Greek yogurt). The goal moves from 2,000 to 1,800 kcal partway through, Active Energy runs 250–650 kcal, and a few days are left unlogged. The test opens Trends, switches to each range, selects a day to show its value label, and screenshots Month and Year in light and dark mode. On macOS it also uses ⌘5 and ⌥⌘3 from the menu and hovers a bar. A second test, with an empty store, screenshots the empty states.
- Dark mode in screenshots: the UI-test launch passes an appearance argument that applies `preferredColorScheme`, honoured only with `-ui-testing`. If an earlier plan has already added a shared way to capture light and dark screenshots, use that instead.
- **iPad**: add the shared iPad screenshot CI step if no earlier plan has added it yet. It runs on an iPad simulator, only when app code changes, and runs the screenshot tests (here `TrendsTests`) in light and dark mode, uploading the results with the other `ui-media`. If the step already exists, add `TrendsTests` to it. Lint the workflow with `actionlint`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Loading a year of meals on the main thread**: a year is about 1,100 meals with several entries each.
    - **Mitigation**: One windowed fetch per range, aggregation as plain value-type work, and a measured check with the Year seed data in the HealthStore tests. Move the work off the main actor only if the test shows it is slow.
- **Day assignment for weights**: `WeightEntry` has no time zone, so a weigh-in near midnight while travelling can land on a neighbouring day.
    - **Mitigation**: Use the device's current time zone and document it. The trend is smoothed, so a one-day shift barely moves it.
- **Swift Charts on macOS and iOS differ in hover and selection behaviour**, and a selection gesture can fight the iOS scroll view.
    - **Mitigation**: Use the built-in `chartXSelection` on both platforms rather than custom gestures. Check on the iPhone simulator that vertical scrolling still works over a chart. The UI test drives selection on both platforms.
- **The iPad CI step adds run time**: another simulator boot of about 3–4 minutes cold.
    - **Mitigation**: It runs only when app code changes, and only the screenshot tests.
</details>

<details>
<summary>Implementation Risks</summary>

- **Apple code unverifiable on Linux**: the loader, the section and the tests only build on CI or a Mac.
    - **Mitigation**: All maths in HealthCore, verified locally. Push early and use CI as the compiler, as plans 2 and 3 did.
- **Scope creep**: goal forecasts, more nutrients, custom ranges, export and widgets are tempting.
    - **Mitigation**: All are listed as out of scope in Notes.
- **Conflicts with plan 4**: both touch `AppSection`, `RootView`, the UI tests and the README.
    - **Mitigation**: Start this plan after plan 4's PR merges and branch from the updated `main`.
</details>

## Success Criteria

### Primary Success Criteria

1. `swift test` in `Packages/HealthCore` passes on Linux, with tests for every rule in "Aggregation in HealthCore".
2. HealthStore tests for the range loader pass on macOS CI.
3. The app has a Trends section (fifth tab on iPhone, sidebar row on iPad and Mac) showing the weight trend over weigh-ins, eaten calories against budget and goal, and macro grams with average shares, for Week, Month, 6 Months and Year.
4. On macOS, View > Trends (⌘5) and View > Week/Month/6 Months/Year (⌥⌘1–⌥⌘4) work, the range items are disabled outside Trends, and two windows keep separate ranges.
5. No schema version is added and nothing is stored: `git diff` shows no change to `SchemaV2` or `MigrationPlan.swift`, and no new dependency.
6. Demo ready, per `POST_EXECUTION.md`: the PR embeds screenshots of Trends with realistic seeded data for Month and Year, with a selected day's value label, in light and dark mode, on iPhone, iPad and Mac, plus the empty states. It contains no placeholder text, debug UI or raw identifiers.
7. Today's bar is drawn but excluded from averages, shares and the on-budget count (HealthCore tests cover this).
8. An iPad simulator screenshot step exists in CI (added by this plan or an earlier one), runs only when app code changes, passes `actionlint`, and includes `TrendsTests`.
9. All CI jobs pass.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0, with test names covering ranges, averages, budget, macros, shares and the weight trend.
2. Run `grep -rnE 'import (SwiftUI|UIKit|AppKit|HealthKit|SwiftData|Charts)' Packages/HealthCore` and confirm no matches. Run `git diff origin/main --stat -- Packages/HealthStore/Sources/HealthStore/SchemaV2.swift Packages/HealthStore/Sources/HealthStore/MigrationPlan.swift` and confirm it is empty.
3. Grep the new Trends code for `TODO`, `FIXME`, `lorem` and `print(` and confirm none.
4. If the workflow changed, run `actionlint .github/workflows/ci.yml` and confirm no findings, and confirm the iPad step's condition skips it when only docs or plans change.
5. Push and watch CI with `gh run watch`. On failure, read `gh run view --log-failed` and report excerpts.
6. Download `ui-media` with `gh run download <run-id> -n ui-media`. Look at each screenshot (iPhone, iPad and Mac, light and dark) and confirm:
   - all three charts render with data, and axes and headlines are in the expected units
   - the selected-day label shows values
   - today's bar is present
   - the iPad shows the grid layout
   - dark mode screenshots are actually dark
   - the empty states show their copy and buttons

   Embed the screenshots in the PR description with `gh pr edit --attach` and verify each URL returns HTTP 200, per `POST_EXECUTION.md`.
7. In the PR, list VoiceOver reading, large Dynamic Type and hover on a real Mac as unverified unless they were checked, and say how.

## Documentation

Yes:

- **README.md**: mention the Trends section in the app overview (it currently lists four sections), and add a short "Trends" paragraph to the Data model section covering the ranges, budget = goal + Active Energy, unlogged days excluded from averages, the weight trend method, and macro shares from 4/4/9 kcal per gram. Mention the ⌘5 and ⌥⌘1–⌥⌘4 commands where the Mac commands are listed.
- **CLAUDE.md**: one line under Conventions: chart and trend aggregation (ranges, averages, smoothing) lives in HealthCore; views only draw.

## Resource Requirements

### Development Skills

Swift Charts (marks, scales, accessibility, Audio Graphs); SwiftUI layout for adaptive grids and Dynamic Type; SwiftData fetching; time series smoothing; Swift Testing and XCUITest.

### Technical Infrastructure

Apple frameworks only (SwiftUI, Swift Charts, SwiftData, Foundation). No new dependency. Existing CI, plus the shared iPad simulator screenshot step if no earlier plan has added it.

## Integration Strategy

- Reuses `LoggedDay`, `DayWindow`, `DailyNutrition`, `CalorieGoalSelector`, `DailyActivityStore` reads, the unit preferences and formatters, the `NewItem` request plumbing and the focused-value command pattern from plans 2 and 3.
- Plan 4's Health-imported weights and Active Energy appear in the charts with no extra work. Health-origin weights are only read.

## Notes

- Out of scope: goal or weight forecasts; nutrients other than protein, carbohydrate and fat; custom or "all time" ranges; browsing earlier periods (every range ends today); chart export or sharing; widgets; writing anything to Health; any new stored data.
- Plans 2, 3 and 4 must be complete before this plan runs.

### Change Log

- 2026-12-03: Refined. Today is drawn but excluded from averages, shares and the on-budget count. Added tap and hover selection of a day's values. Confirmed ranges end today. Added the shared iPad screenshot CI step (if not already present) and light and dark screenshots on iPhone, iPad and Mac. Defined Month as the last 30 days and weekly buckets as ending with the current week.

## Task Dependencies

```mermaid
graph TD
    001[Task 1: Ranges, calorie and macro series] --> 002[Task 2: Weight trend and report]
    001 --> 003[Task 3: Range loader]
    002 --> 003
    003 --> 004[Task 4: Trends section and charts]
    004 --> 005[Task 5: Mac range commands]
    004 --> 006[Task 6: UI tests, seed data, iPad step]
    005 --> 006
    004 --> 007[Task 7: Documentation]
    005 --> 007
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Range and series aggregation
**Parallel Tasks:**
- ✔️ Task 1: Trend ranges, calorie series and macro series in HealthCore

### ✅ Phase 2: Weight trend
**Parallel Tasks:**
- ✔️ Task 2: Weight trend and combined trend report in HealthCore (depends on: 1)

### ✅ Phase 3: Loader
**Parallel Tasks:**
- ✔️ Task 3: Trend range loader in HealthStore (depends on: 1, 2)

### ✅ Phase 4: Trends section
**Parallel Tasks:**
- ✔️ Task 4: Trends section with weight, calories and macros charts (depends on: 3)

### ✅ Phase 5: Mac commands
**Parallel Tasks:**
- ✔️ Task 5: View menu range commands for Trends (depends on: 4)

### ✅ Phase 6: Evidence and documentation
**Parallel Tasks:**
- ✔️ Task 6: Trends UI tests, seed data and iPad screenshot step (depends on: 4, 5)
- ✔️ Task 7: Document Trends in README and CLAUDE.md (depends on: 4, 5)

### Post-phase Actions

### Execution Summary
- Total Phases: 6
- Total Tasks: 7

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-04

### Results
A Trends section (fifth tab, sidebar row, View > Trends ⌘5) shows the weight trend over weigh-ins, eaten calories against budget and goal, and macro grams with average shares, for Week, Month, 6 Months and Year. View > Week…Year (⌥⌘1–⌥⌘4) switch the focused window's range and are disabled outside Trends. Each window keeps its range in `@SceneStorage`.

All numbers come from HealthCore (`TrendRange`, `CalorieSeries`, `MacroSeries`, `WeightSeries`, `TrendReport`), tested on Linux (45 tests pass). `TrendLoader` in HealthStore reads a range's records without writing, tested on macOS CI. No schema version and no dependency were added.

`TrendsTests` seeds seven months of realistic data and screenshots Month and Year in light and dark mode on iPhone, iPad and Mac, plus the empty states. CI gained an iPad simulator step (inside the macOS job, so it only runs when app code changes) that runs `TrendsTests`.

### Noteworthy Events
- Review gate JSON line, verbatim (Code Review: Failed, no certified review):

  ```json
  {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM stdout: I didn't create `strikethroo-readiness.txt`. The shell command was blocked because Claude Code asks for approval before a shell command writes a file in this workspace, and the write wasn't approved.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:0525acb4-6562-4571-8b34-678751039e4f\\n' > strikethroo-readiness.txt\n```\n\nIt writes exactly that content with one trailing newline. If you approve it, I'll run it again and check the file's bytes. You can also add a Bash permission rule for this workspace so I don't need to ask each time. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM stdout: I didn't create `strikethroo-readiness.txt`. The shell command was blocked because Claude Code asks for approval before a shell command writes a file in this workspace, and the write wasn't approved. This is the command I tried: ```bash printf 'strikethroo-readiness:0525acb4-6562-4571-8b34-678751039e4f\\n' > strikethroo-readiness.txt ``` It writes exactly that content with one trailing newline. If you approve it, I'll run it again and check the file's bytes. You can also add a Bash permission rule for this workspace so I don't need to ask each time. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
  ```

  No findings were produced, so none were acted on. The review is uncertified, not clean.
- iOS selection is tap-to-select (tap again to clear), not drag: a drag gesture over a chart would compete with the scroll view. Hover selects on the Mac.
- The first UI-test runs on CI surfaced three problems, each root-caused and fixed: the empty state's container identifier masked its button's identifier; annotating every macro point made the accessibility tree slow enough that predicate polls took about 9 seconds on iOS and the iPad test runner died mid-snapshot (fixed by annotating only incomplete points and waiting with one element query); and a cold iPad simulator exceeded XCUITest's launch timeout (fixed by booting it first).
- Screenshot review found the sample data unrealistic ("on budget 201 of 201 days") and the "≥" markers missing; the seed now has occasional pizza nights and desserts, and the marker is drawn as the point's symbol.
- main was merged in three times (plan 4's squash merge, #31 and #38) without conflicts.

### Necessary follow-ups
- VoiceOver and Audio Graphs reading, large Dynamic Type, hover with a real mouse on a Mac, and two Mac windows keeping separate ranges have not been checked on a device.

---
id: 77
summary: "Show weight progress at a glance: a Weight tab header with the trend weight, a start-to-goal bar and the change since the goal was set; the trend weight beside every \"to go\"; a calorie bar and a full Goal, Food, Active Energy, Remaining sum on Today; \"Log Weight\" everywhere; a focused weight form; scannable weight rows; and an actionable empty Weight screen"
created: 2026-12-16
---

# Plan: Weight Progress at a Glance

## Original Work Order

> Write Strikethroo plan 77, "Weight progress at a glance", from findings C1, C2, C4, C12, C13, C14, C17 (findings-C-progress.md) and D9-for-Weight, D10, D18, D19 (findings-D-crosscutting.md). User decision: "to go" stays trend-based but always shows the trend weight next to it (record as User). Coordinator: progress header on the Weight tab; calorie progress as a bar not a ring (C4 — note plan 69 is rebuilding Today's calorie summary on another branch; coordinate: plan 77 applies the bar to whatever summary component 69 lands); "Log Weight" wording everywhere incl. menu command; weight form focuses the field. Goal maths stays in HealthCore Goals/ and TrendReport; screens read through WeightGoalStatus.load.

The findings, summarised (from the 2026-12-16 UX review of `main` at `a40ac8c`, screenshots and code only):

- **C1** "My scale says 79.0, my goal is 75.0, why does it say 4.6 kg to go?" Distance, projection and Goal Reached use the trend weight, which is shown nowhere except by selecting a chart day.
- **C2** The Weight tab doesn't answer "how am I doing?": a list of timestamps with a Goal Weight row that looks like another weigh-in.
- **C4** Today shows Calories Remaining and Active Energy side by side with no picture and no sum; the Calories section lists Goal and Food only, so the numbers don't visibly add up.
- **C12 / D9 (Weight)** The empty Weight screen says "Record your weight to track it over time." with no button and no mention of Apple Health; Trends' empty card has both.
- **C13 / D18** Every weight row reads "Dec 16, 2026 at 6:45 AM", with the value in grey.
- **C14 / D19** New Weight Entry opens with no keyboard, even from a weight reminder; the date row is labelled "Time".
- **C17** "about 2,152 kcal" maintenance next to a 2,150 recommendation: an estimate to the single calorie.
- **D10** "Record", "Log" and "New Weight Entry" for the same action; the glossary says "Log Weight".

## Plan Clarifications

"User" rows are the user's decisions (2026-12-16, relayed by the coordinator). "Coordinator" rows are the coordinator's judgements from triage, or this plan's agent's decisions under the user's instruction to judge further questions; each gives its reasoning so the user can check it.

| Question | Answer |
| --- | --- |
| **User (C1).** Is progress still measured from the trend weight? | **Yes. "To go" stays trend-based, but the trend weight is always shown next to it**, wherever a distance to the goal appears: the Weight header, the Trends goal line, the Apple Watch's goal line, and My Goals' result. |
| **Coordinator (C2).** Where does progress at a glance go? | **A progress header at the top of the Weight tab** (not the Trends weight card moved there). It replaces the current Goal Weight row. |
| **Coordinator (C4).** Bar or ring for Today's calories? | **A bar** under Calories Remaining. It reads at accessibility text sizes and doesn't copy Fitness's rings. |
| **Coordinator (C4).** How does this fit plan 69, which is rebuilding Today's summary on another branch? | **Plan 77 runs after plan 69 merges and applies the bar and the full sum to whatever calorie summary 69 lands** (69's plan: the figures, then a Calories section split out of `DaySummarySections`, with `today-row-goal` and `today-food` kept). Its tasks name the component by role ("the Calories Remaining figure", "the Calories section"), not by file, and re-read Today before starting. |
| **Coordinator (D10).** What is the weigh-in action called? | **"Log Weight" everywhere**: the Weight toolbar button, the empty states (Weight and Trends), the form's title for a new weight, and the File menu command. "Edit Weight" stays for editing. The Siri phrase "Record my weight" stays (invocation phrases never change). |
| **Coordinator (D19 / C14).** Does the weight form focus its field? | **Yes, for a new weight**, on every platform and however it opens (button, menu, empty state, reminder). Editing an existing weight doesn't move focus. |
| **Coordinator.** Goal maths and reads. | **New maths lives in HealthCore** (`Goals/` for goal progress, `Daily/` beside `RemainingCalories` for the calorie bar). Screens read goal data only through `WeightGoalStatus.load`, as now. |
| **Coordinator (auto-resolved).** What does the Weight header show? | **With a goal**: a "Trend Weight" caption over the trend weight in large type, "Goal 75.0 kg" beside it; a bar from the start weight to the goal; the existing progress line ("4.6 kg to go · by Mar 12"); and a change line ("Down 2.4 kg from 82.0 kg"). **Without a goal** (but with weigh-ins): the trend weight and a Set a Goal button. **No weigh-ins**: no header, only the empty state. The header doesn't repeat "Trend 79.6 kg" in its progress line, since the figure sits directly above it. Reasoning: the trend figure is the one number C1 says is missing, the bar answers "how far along", and the change line gives direction. |
| **Coordinator (auto-resolved).** Is there a 30-day sparkline in the header (C2's suggestion)? | **No.** Trends is one tab away, the change line already gives direction, and a chart in a list row is the hardest part to make work at accessibility sizes. Can follow as an issue if the header feels bare. |
| **Coordinator (auto-resolved).** How is the trend weight worded where it sits next to "to go"? | **In the shared progress line, from `WeightGoalText`**: compact "Trend 79.6 kg · 4.6 kg to go · by Mar 12"; spoken "Trend weight 79.6 kilograms, 4.6 kilograms to go, by March 12"; reached "Goal Reached · Trend 75.2 kg". The Weight header asks for the line without the trend (it shows it as the figure). With no trend weight, the line is unchanged. Reasoning: one wording, shared by Trends and the watch, so they agree (CLAUDE.md, `WeightGoalText`). |
| **Coordinator (auto-resolved).** Does tapping the header open My Goals? | **Yes.** This is the remainder of C15 that plan 69 left out ("Weight's Goal Weight header is outside this plan"). On iPhone and iPad the whole header (with a goal) is a button with a chevron that presents Settings on My Goals, as Today's Set a Goal does; on the Mac it opens the Settings window on My Goals (`SettingsSelection`, `openSettings`; ⌘, already exists, so no new shortcut). Without a goal, the Set a Goal button does the same. |
| **Coordinator (auto-resolved).** How does the bar count progress? | **Fraction of the way from the start weight to the goal, by trend weight**, clamped to 0…1: 0 at the start or when moving away, 1 once reached (the planner's Goal Reached). Direction comes from the start weight, as the planner's does, so passing the goal never flips it. Computed in HealthCore and carried on `WeightGoalSummary` with the start and trend weights. |
| **Coordinator (auto-resolved).** What does Today's Calories section show? | **The full sum, in order: Goal, Food, Active Energy, Remaining (or Over)**, with Food shown as a minus and Active Energy as a plus so the column reads as a sum. The Active Energy row is left out when there is no activity data (the sum still holds); the Remaining row is left out without a goal. This follows C4's recommendation. The large figures stay above; the rows repeat two of their numbers on purpose, as the working. Trends' day details use the same section, so they show the same sum for a past day. |
| **Coordinator (auto-resolved).** What does the calorie bar show and how is it coloured? | **Food eaten as a share of the day's budget (goal plus Active Energy)**, clamped at full. It has one colour in every state: over budget the bar is simply full, and "Calories Over" stays neutral, as now. No goal: no bar. VoiceOver reads it as part of the Calories Remaining figure ("882 of 2,616 kcal eaten"), not as a separate element. The fraction comes from HealthCore, beside `RemainingCalories`. |
| **Coordinator (auto-resolved).** Is the menu command "Log Weight" or "Log Weight…"? | **"Log Weight…"** in the File menu: it opens a form that needs input first (`docs/ui-text.md` rule 3, like "Scan Food…"). Toolbar and empty-state buttons are "Log Weight", as buttons that open sheets elsewhere carry no ellipsis. |
| **Coordinator (auto-resolved).** Does the File menu command get a keyboard shortcut? | **No new shortcut in this plan.** New Weight Entry has none today (nor does New Food); choosing one is outside this plan's findings. Recorded as a follow-up issue to open, not as a CLAUDE.md exception. |
| **Coordinator (auto-resolved, C12).** What does the empty Weight screen say and offer? | **"No Weights", "Log your weight to track it over time.", a Log Weight button and, on iOS when Apple Health is available and not connected, Connect Apple Health** (the existing `ConnectHealthPrompt`). Trends' empty weight card uses the same sentence and button name; its "No Recent Weights" button becomes Log Weight too. Reasoning: Trends' current sentence names Apple Health in shared code, where the Mac has none (rule 10); the prompt names it only where it applies. |
| **Coordinator (auto-resolved, C13 / D18).** How do weight rows read? | **Title: the day** ("Today", "Yesterday", else "Mon, Dec 14"; the year only when it isn't this year). **Secondary line: the time**, then the note and the Health source, as now. **Value in the primary colour.** Rows are grouped under month headers ("December 2026"). The day wording is a HealthCore rule (tested on Linux) so plan 71 can reuse it for the Log's day label. |
| **Coordinator (auto-resolved, C14).** Does the form prefill the last weight? | **No prefill; the last weight is the field's placeholder** (grey, in the display unit), so typing starts from empty and an untouched field still can't be saved. The date row's label becomes "Date". |
| **Coordinator (auto-resolved, C1).** Where is "measured from the trend" explained? | **Once in My Goals' weight goal footnote** ("Progress is measured from your trend weight, which smooths out day-to-day changes.", before "These numbers are estimates.") **and in the Weight screen tip**'s message. Nowhere else, to keep screens short. |
| **Coordinator (auto-resolved, C1).** Does My Goals' result show the trend weight? | **Yes**: its "4.6 kg to go" lines name the trend weight ("4.6 kg to go from your trend weight of 79.6 kg, with 30 days left."). Same user decision; a one-line change in the result section, which plan 78 also edits (warnings), so whichever lands second rebases. |
| **Coordinator (auto-resolved, C17).** How is maintenance rounded? | **To the nearest 10 kcal in My Goals' footnote**, with the rounding in HealthCore (the planner already rounds goals to 10). The estimator's own value, used by the planner, is unchanged. |
| **Coordinator (auto-resolved).** Does the Apple Watch carry the trend weight? | **Yes**, so its goal line matches the iPhone's: `WatchSnapshot` gains an optional `trendKilograms` filled from the summary (older snapshots still decode; an older watch ignores it). Plan 82 also changes the watch; this is an additive field and one line in `WeightLogView`. |
| **Coordinator (verification).** Do the findings hold against the code? | **Yes, all of them**, with one correction to C2: the Weight tab does already have a header (`WeightGoalHeader`, "Goal Weight 75.0 kg" with the progress line), so the finding's "no goal shown" is wrong; its point that the screen shows no current weight, no change and nothing visual holds. C4's sum, C12's missing button, C13's date format (`WeightView.swift:216`), C14's missing focus and "Time" label, C17's unrounded footnote and D10's mixed wording (`WeightView.swift:58,68`, `WeightForm.swift:39`, `TrendCards.swift:226,265`, `NewItemCommands.swift:78`) are as described. No finding is dropped. |
| **Coordinator (refinement, auto-resolved).** Which seeds give the header's states? | `UITestSeed+WeightGoal.swift`'s `full` variant (start 82 kg, goal 75 kg, a downward trend) for the header with a goal, `reached` for Goal Reached, and the Trends seed (weigh-ins, no goal) for the no-goal header. No new seed is needed. |
| **Coordinator (refinement, auto-resolved).** How is the header tapped on the Mac, inside a selectable list? | **A borderless button covering the header** (as Today's Set a Goal is borderless in its row), with the row `.selectionDisabled()`, so a click opens Settings instead of selecting. Tests on macOS check that the Settings window opens on My Goals with the existing `closeSettings` helper. |
| **Coordinator (refinement, auto-resolved).** Where do reminder checks run? | **iOS only**: reminders are iOS-only (`ReminderTests` is wrapped in `#if os(iOS)`). Focus on macOS is covered by `LoggingFlowTests`' File menu loop. |
| **Coordinator.** Backwards compatibility? | **Nothing beyond the project's usual rules.** No schema change, no backup change, no new stored property. The watch snapshot field is optional. |

## Executive Summary

The goal maths is sound but invisible. The app measures progress from the smoothed trend weight, yet the only place that weight appears is a chart selection, so "4.6 kg to go" beside a 79.0 kg weigh-in and a 75.0 kg goal looks wrong. The Weight tab is a list of timestamps, and Today shows two calorie numbers that don't visibly add up. This plan makes progress readable where the user already looks, without changing how anything is calculated.

The Weight tab gets a progress header: the trend weight in large type, the goal, a bar from the start weight to the goal, the existing progress line and the change since the goal was set; tapping it opens My Goals. Every other "to go" (the Trends goal line, the watch, My Goals' result) names the trend weight beside it, as the user asked. Today gets a calorie bar under Calories Remaining and a Calories section that reads as a sum: Goal, Food, Active Energy, Remaining. Around these, the Weight screen gets the small fixes the review found: "Log Weight" as the one name for weighing in (menu command included), a form that opens with the keyboard up, rows that read "Today · 6:45 AM" with the value prominent, and an empty state with a button.

All new maths (progress fraction, change since start, calorie share, maintenance rounding, day wording) goes into HealthCore and is tested on Linux. Screens keep reading goal data only through `WeightGoalStatus.load`. Today's part waits for plan 69 to merge and is applied to the summary 69 builds.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The trend weight shows only when a chart day is selected | The trend weight is the Weight header's figure and sits next to every "to go" | C1, User: progress is trend-based, so name the trend |
| Weight's header is "Goal Weight 75.0 kg" and a progress line | Trend weight, goal, start-to-goal bar, progress line, change since start; taps open My Goals | C2: "how am I doing?" at a glance; C15 remainder |
| No header without a goal | Trend weight and Set a Goal | C2: the current weight is useful without a goal |
| Today: Calories Remaining and Active Energy figures; Calories section has Goal and Food | A bar under Calories Remaining; Calories section Goal, Food (−), Active Energy (+), Remaining (=) | C4: a picture and a sum that adds up |
| "Record your weight…", "New Weight Entry" (button, form, Trends, File menu) | "Log your weight…", "Log Weight" (button, form, Trends), "Log Weight…" (File menu) | D10: one name per concept (glossary) |
| Weight form opens unfocused; date row labelled "Time" | New weight focuses the field, last weight as placeholder; row labelled "Date" | C14, D19: one tap less every day |
| Rows: "Dec 16, 2026 at 6:45 AM", value grey | "Today" over "6:45 AM", value primary, month headers | C13, D18: scannable history |
| Empty Weight: text only | Text, Log Weight, and Connect Apple Health on iOS | C12, D9: empty states offer the next step |
| Maintenance footnote "about 2,152 kcal" | "about 2,150 kcal", plus one line saying progress uses the trend | C17, C1 |
| Watch goal line "4.6 kg to go · by Mar 12" | "Trend 79.6 kg · 4.6 kg to go · by Mar 12" | User decision, everywhere |

### Background

- **Goal data path.** `WeightGoalStatus.load` (HealthStore) assembles the trend (`WeightSeries.trendKilograms(on:)`), the goal record (with `startKilograms`), the plan and `WeightGoalSummary` (HealthCore `Goals/WeightGoalPlanner.swift`). `WeightGoalText` words the progress line for Weight, Trends, Today and the watch. `WeightGoalHeader` (`HealthTracker/Shared/WeightGoalDisplay.swift`) draws it on Weight and as the Trends weight card's footer. The watch's snapshot is built from the same summary (`WatchSnapshot.init(weightGoal:)`).
- **Plan 69** (implementing, other branch) removes Today's Weight Goal row and its inspector pane, splits `DaySummarySections` into Calories and Nutrients sections tagged by a caller mapping, and makes the Goal row open My Goals. Plan 77's Today work starts from that result.
- **Plan 78** (Goal setup) edits My Goals' sections (warnings, welcome, optional dates). Plan 77 touches only the result section's "to go" lines and the footnote.
- **Plan 79** (Trends readability) changes the weight card's layout (legend, goal row position, axis). Plan 77 changes only `WeightGoalHeader`'s content and the empty card's text and button.
- **Plan 82** (Apple Watch) changes the watch's glance and log page; plan 77 adds one optional snapshot field and passes it to the goal text.
- **Plan 71** (Log day view) may reuse the HealthCore day wording for the Log's "Today"/"Yesterday" label.
- **Plan 81** (Larger text pass) audits accessibility sizes; the header and bar here must already work at them (evidence tests at larger text).
- The Weight tab has no dedicated UI test class; `HealthTracker/Weight/` maps to `FoodsWeightInspectorTests HealthUITests LoggingFlowTests ScrollingTests`. The header is covered by `WeightGoalTests` (seeded goal), which the Weight line of the map does not reach yet.

## Architectural Approach

```mermaid
flowchart LR
  subgraph HealthCore
    S[WeightGoalSummary<br/>+ start, trend, fraction, change]
    T[WeightGoalText<br/>progress with trend, change line]
    B[CalorieBudget<br/>eaten share of goal + active]
    D[DayText<br/>Today / Yesterday / Mon, Dec 14]
    M[Maintenance rounding]
  end
  WGS[HealthStore WeightGoalStatus.load] --> S
  S --> WH[Weight header]
  S --> TG[Trends goal line]
  S --> WS[WatchSnapshot.trendKilograms] --> W[Watch goal line]
  T --> WH & TG & W
  B --> TD[Today bar + Calories sum]
  D --> WR[Weight rows]
  M --> MG[My Goals footnote]
```

### HealthCore: goal progress and its wording
**Objective**: every number the header and the progress lines show is computed and worded once, on Linux.

`WeightGoalSummary` gains the start weight, the trend weight (optional), the progress fraction (optional, 0…1) and the signed change since the start (optional), filled by `WeightGoalSummary.make` from the goal record and the plan's trend. The fraction is the share of the start-to-goal distance covered by the trend, clamped to 0…1, and exactly 1 when the summary is reached; with start equal to goal it is 1. New fields default so existing initialisers and tests keep compiling. `WeightGoalPlanner` already has the trend it planned from; the planner's results are unchanged.

`WeightGoalText.progress` gains an option to include the trend weight (on by default): compact "Trend 79.6 kg · 4.6 kg to go · by Mar 12", spoken "Trend weight 79.6 kilograms, 4.6 kilograms to go, by March 12", reached "Goal Reached · Trend 75.2 kg" (spoken "Goal reached, trend weight 75.2 kilograms"). Without a trend weight the line is as today. The plain-values overload the watch uses gains the trend too. A new change line, "Down 2.4 kg from 82.0 kg" / "Up 0.8 kg from 82.0 kg" / "No change from 82.0 kg" (spoken forms in words), comes from the same file. Rounding follows `WatchWeightPicker`, as the existing text does, so a displayed difference never disagrees with displayed weights by more than rounding.

Maintenance for display is rounded to the nearest 10 kcal by a public HealthCore helper (the planner's private `roundedToTen` made shared), used by My Goals' footnote.

### HealthCore: calorie budget share
**Objective**: Today's bar fill comes from the same rule as Calories Remaining.

Beside `RemainingCalories` in `Daily/DailyCalculations.swift`, a small value type gives, for a goal, food eaten and Active Energy: the budget (goal plus Active Energy, or the goal alone without activity data) and the eaten share clamped to 0…1 (`nil` without a goal; 1 when over; with a budget of zero or less, 0 when nothing was eaten and 1 otherwise). A signed energy format for the sum rows ("−882 kcal", "+616 kcal") is added where `EnergyUnit` formatting lives, so kJ users see kJ.

### HealthCore: day wording
**Objective**: weight rows say "Today", "Yesterday" or a short date, with one tested rule.

A `DayText` (name may change) helper returns "Today", "Yesterday", or a weekday-month-day date, adding the year only when the day isn't in today's year; it takes a `LoggedDay`, today, time zone and locale. A month-grouping helper returns the month sections ("December 2026", newest first) for a list of dates. Both live in HealthCore so the Log (plan 71) can reuse the first.

### Weight header
**Objective**: the top of the Weight tab answers "how am I doing?".

`WeightView` keeps loading through `WeightGoalStatus.load`, but keeps the whole status (trend weight and summary) rather than the summary alone, so the header shows the trend without a goal. `WeightGoalHeader` splits into the Trends footer form (goal and the progress line with the trend) and a new Weight header view:

- With a goal: "Trend Weight" caption and the trend weight (large, monospaced digits), "Goal 75.0 kg" trailing; a linear bar (SwiftUI `ProgressView` or `Gauge`, single tint) labelled with the start and goal weights; the progress line without the trend; the change line. Reached: bar full, "Goal Reached". No trend yet: goal and "Log your weight to see your progress." without a bar.
- Without a goal: the trend weight and a Set a Goal button.
- On iPhone and iPad the header with a goal is one button (chevron, button trait, VoiceOver hint "Opens My Goals in Settings."); its accessibility label is the trend weight and goal, its value the spoken progress and change lines, and the bar's percentage is in the value, not a separate element. On the Mac the same tap target opens the Settings window on My Goals. Settings opens the way Today does (`SettingsView(initialPane: .myGoals)` sheet on iOS; `SettingsSelection.pane = .myGoals` and `openSettings` on macOS), through the view's single `.sheet(item:)` with `.observes(sheet == nil)` kept.
- The header row stays `.selectionDisabled()` and stacks its parts vertically when they don't fit side by side (`ViewThatFits`), as Today's figures do. It isn't shown when there are no weights.
- Identifiers: the header keeps `weight.goalHeader` with a goal; new `weight.trendHeader` (no goal), `weight.trendValue`, `weight.goalProgressBar`, `weight.setGoal`.

The Trends footer form shows the progress line with the trend ("Trend 79.6 kg · 4.6 kg to go · by Mar 12"); its identifier `trends.weightGoalSummary` stays.

### Today: calorie bar and the full sum
**Objective**: Today's calories have a picture and visibly add up. Applied to plan 69's summary once 69 merges.

- Under the Calories Remaining figure (or Calories Over), a slim linear bar of the eaten share; hidden without a goal. Both layouts of the figures (side by side and stacked) show it. Identifier `today-calorie-bar`. The figure's accessibility value gains "882 of 2,616 kcal eaten".
- The Calories section shows Goal, Food (signed minus), Active Energy (signed plus; left out with no activity data), then Remaining or Over (left out without a goal), with labels matching the figures ("Remaining", "Over"). New rows keep the existing tag pattern so the inspector explains them where rows are selectable (Active Energy and Remaining reuse the figures' `TodayRow` cases and panes). Identifiers: `today-row-active-energy`, `today-row-remaining`; `today-row-goal` and `today-food` stay. The Trends inspector's day details show the same rows through the shared section, with its own prefix.
- "Calories Over" and the bar stay neutral in colour.

### Weight screen fixes
**Objective**: the small Weight findings, in the same files.

- **Wording (D10)**: toolbar button "Log Weight" (`add-weight` stays), form title "Log Weight" for a new weight ("Edit Weight" kept), File menu "Log Weight…", Trends' empty and no-recent buttons "Log Weight" (`trends-new-weight` stays). `WeightView`'s comment about "New Weight Entry's form" is updated.
- **Form (C14, D19)**: a new weight focuses the Weight field when the sheet appears (iOS keyboard up; Mac first responder), through a focus binding `NumberField` accepts. The field's placeholder is the latest weight in the display unit (from the weights query; "Weight" when there is none). The date picker's label is "Date". Save stays disabled until a value is typed.
- **Rows (C13, D18)**: title from the HealthCore day wording, secondary line the time, then note and source; value in the primary colour; month section headers. Swipe to delete, the Mac's Delete command, context menus and inspector selection keep working per section (deleting by entry, not by flat offset).
- **Empty state (C12, D9)**: "No Weights", "Log your weight to track it over time.", a Log Weight button (`weight-empty-log`) and `ConnectHealthPrompt` on iOS (given an identifier parameter so Weight's is `weight-connect-health`). Trends' "No Weights" card uses the same sentence.
- **Tip (C1)**: `WeightTip`'s message says progress is measured from the trend weight, which smooths out daily ups and downs. Its title stays "Log Your Weight".

### My Goals and the watch
**Objective**: the remaining places that show "to go" name the trend.

- `WeightGoalResultSection`: the recommendation and projection "to go" lines name the trend weight; the footnote rounds maintenance to 10 and adds the trend sentence before "These numbers are estimates."
- `WatchSnapshot` gains optional `trendKilograms` (from `WeightGoalSummary`), no format-version bump; `WeightLogView` passes it to `WeightGoalText`. The watch computes nothing new.

### UI text, tests and test selection
**Objective**: the wording is recorded and every changed screen is tested and shown.

- `docs/ui-text.md`: the Goal Weight row's progress examples gain the trend form; a new **Trend Weight** row ("The smoothed weight progress is measured from: the Weight header's 'Trend Weight', 'Trend 79.6 kg' in progress lines." Don't use: "Average Weight", "Smoothed Weight"); the Weight row notes "Log Weight" (button, form) and "Log Weight…" (File menu).
- UI tests:
  - `WeightGoalTests`: a gate test that the Weight header shows the trend weight, the goal, the bar and the progress and change lines with the seeded goal, and that tapping it opens My Goals (iOS sheet; Mac Settings window); a no-goal check of the trend header and Set a Goal. Evidence: the Weight header with a goal, reached, and without a goal, light, dark and larger text (one launch per seed, `setAppearance(_:in:)`).
  - `LoggingFlowTests`: the weight flow types into the form without tapping the field first (proves focus), and the Mac menu loop uses "Log Weight…".
  - `ReminderTests` (iOS only, as reminders are): the weight reminder's form is "Log Weight", with the field focused.
  - `TodayTests` (after 69's changes): the bar exists with a goal and not without; the Calories section shows Active Energy and Remaining rows with the seeded values. Evidence of Today with the bar (under, over, no goal).
  - `TrendsTests`: empty card button "Log Weight"; the goal line contains "Trend".
  - Weight rows and empty state: a gate check in `FoodsWeightInspectorTests` or `HealthUITests` (whichever already seeds weights) that a row reads "Today" and the empty state has Log Weight; evidence of the empty Weight screen and the history list.
- `.github/scripts/ui-test-selection.sh`: the `HealthTracker/Weight/` line gains `WeightGoalTests TrendsTests ReminderTests`; `--check` stays clean.
- HealthCore tests: summary fields (loss, gain, passed goal, moving away, no trend, start equals goal), the progress line with and without trend in every state and both styles, the change line, the calorie share (no goal, no activity, under, exactly at, over, zero budget), the signed energy format in kcal and kJ, the day wording (today, yesterday, this year, other year, around midnight in another time zone), month grouping, maintenance rounding, and the snapshot's new field round-trip and decoding an older snapshot.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Plan 69 changes Today's structure under this plan**: the bar and rows could target code that no longer exists.
    - **Mitigation**: Today's task depends on plan 69 being merged and starts by re-reading `TodayView` and the split summary sections; it is written against roles (figure, Calories section), not line numbers.
- **Longer progress line on the watch and in the Trends footer**: "Trend 79.6 kg · 4.6 kg to go · by Mar 12" may wrap.
    - **Mitigation**: both already wrap; evidence at larger text on iOS; the watch line is a footnote with no line limit.
- **Sectioned weight list breaks deletion or selection**: `onDelete` offsets are per section.
    - **Mitigation**: delete by entry from each section's own array; `FoodsWeightInspectorTests` (selection, read-only Health rows) and the Mac Delete command still run on PRs touching `HealthTracker/Weight/`.
- **Focusing on appear in a sheet is unreliable on macOS and on a reminder launch.**
    - **Mitigation**: set focus after the sheet appears (the pattern `RecipeEditor` and `MealForm` use) and assert it in `LoggingFlowTests` (iOS and macOS) and `ReminderTests` (iOS).
- **The header as one button hides its parts from VoiceOver.**
    - **Mitigation**: label and value carry every part in spoken form; an accessibility check in the gate test reads the label and value.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlap with plans 78, 79 and 82** in `WeightGoalResultSection`, `TrendCards.swift` and the watch files.
    - **Mitigation**: plan 77 changes only the lines named above; whichever plan lands second rebases. The PR body lists the shared files.
- **UI tests matching "New Weight Entry"** fail after the rename.
    - **Mitigation**: grep `HealthTrackerUITests` and `HealthTracker` for the old strings as part of the wording task; identifiers don't change.
- **Build warnings fail CI.**
    - **Mitigation**: run `scripts/mac-vm/run.sh build` before marking the PR ready.
</details>

## Success Criteria

### Primary Success Criteria
1. With the seeded goal, the Weight tab's header shows the trend weight, the goal, a bar at the right fraction, "4.6 kg to go · by …" and "Down … from …"; tapping it opens My Goals on iPhone and the Settings window on My Goals on the Mac. Without a goal it shows the trend weight and Set a Goal; with no weights, only the empty state with Log Weight (and Connect Apple Health on iOS when not connected).
2. The Trends goal line, the watch's goal line and My Goals' result name the trend weight next to every "to go".
3. Today (as plan 69 left it) shows a bar under Calories Remaining when a goal exists, and a Calories section reading Goal, Food, Active Energy, Remaining whose signed values add up to the figure.
4. "New Weight Entry" and "Record your weight" no longer appear in the app; the File menu has "Log Weight…".
5. A new weight's form opens with the Weight field focused, the last weight as placeholder and a "Date" row; a weight reminder lands on the same focused form.
6. Weight rows read "Today", "Yesterday" or "Mon, Dec 14" over the time, with the value in the primary colour, under month headers.
7. My Goals' footnote shows maintenance rounded to 10 kcal and the trend sentence.
8. `swift test` in `Packages/HealthCore` passes with the new tests; HealthStore and app builds are warning-free; the selected gate tests pass on CI.
9. Screenshots of every changed screen (Weight header with goal, reached, no goal; empty Weight; weight history; the weight form focused; Today with the bar under and over budget and with no goal; Trends goal line; My Goals footnote) on iOS and macOS, light, dark and larger text, are in the PR, meeting POST_EXECUTION's Demo Readiness checklist, with realistic seeded data: the existing weight-goal seeds (`UITestSeed+WeightGoal.swift`: start 82 kg, goal 75 kg, weigh-ins trending down about 3 kg over the seeded weeks; `reached` for Goal Reached), and the Trends seed's weigh-ins with no goal for the no-goal header. A short video shows logging a weight from the Weight tab with the keyboard already up.

## Self Validation

1. `cd Packages/HealthCore && swift test` on Linux; confirm the new summary, text, calorie-share, day-wording, grouping, rounding and snapshot tests run and pass.
2. `grep -rn "New Weight Entry\|Record your weight" HealthTracker HealthTrackerUITests docs/ui-text.md` returns nothing (README history and archived plans excepted).
3. `.github/scripts/ui-test-selection.sh --check` reports no warnings, and a dry run for a change in `HealthTracker/Weight/` lists `WeightGoalTests`.
4. `scripts/mac-vm/run.sh packages`, then `build`, then `ios --changed` and `macos --changed` (exit 75: push and rely on CI). Confirm no build warnings.
5. Get the evidence screenshots: CI runs evidence tests for the UI test classes the PR changes (`WeightGoalTests`, `TodayTests`, `LoggingFlowTests`, `TrendsTests`); add the `ui-evidence` label once the code is final (and re-run) for the iPad job and for changed screens whose class didn't change, and remove it after. Locally, `scripts/mac-vm/run.sh ios --evidence` runs every evidence test if needed. Download the attachments and open the screenshots: header with goal, reached, no goal; empty Weight; history rows; focused form; Today bar under, over, no goal; Trends goal line. Check each at larger text for clipping.
6. Record a screen video on the iOS Simulator (`xcrun simctl io booted recordVideo`) of opening Weight, tapping Log Weight and typing a value without tapping the field, then saving; attach it to the PR.
7. In the Mac app on the VM, open File and confirm "Log Weight…" opens the focused form; click the Weight header and confirm Settings opens on My Goals.

## Documentation

- `docs/ui-text.md`: Trend Weight glossary row; Goal Weight progress examples with the trend; Log Weight wording (button, form, File menu).
- `README.md`: the weight goal's "Where it shows" (Weight's header contents and the trend in the progress line), Today's calorie bar and sum where Today is described, and the watch's goal line example.
- CLAUDE.md: no change. The goal-maths bullet already sends this work to `Goals/` and `WeightGoalStatus.load`.

## Resource Requirements

### Development Skills
SwiftUI (lists, sheets, focus, `ViewThatFits`, linear progress views, accessibility), Swift Testing for HealthCore, XCUITest with the project's evidence rules. No Swift Charts work: the sparkline is out of scope.

### Technical Infrastructure
Linux VM for HealthCore tests; `utm-mac-1`/`utm-mac-2` through `scripts/mac-vm/run.sh` for builds and UI tests; GitHub Actions CI. No new dependency.

## Integration Strategy

Order: HealthCore first (summary, text, calorie share, day wording, rounding, snapshot field), then the Weight screen and My Goals and watch call sites, then Today once plan 69 has merged. If plan 69 is still open when the rest is ready, the Today task can follow as a separate PR under this plan rather than holding the Weight work back.

## Notes

- Follow-up issue to open: File > Log Weight… (and New Food) have no keyboard shortcut; pick ones that don't clash.
- The sparkline from C2 is deliberately left out (see Clarifications).

### Change Log
- 2026-12-16: created from findings C1, C2, C4, C12, C13, C14, C17, D9 (Weight), D10, D18, D19.
- 2026-12-16 (refinement): named the seeds for each header state, the Mac header's tap behaviour and iOS-only reminder checks; simplified the calorie share's zero-budget rule; replaced the evidence step with CI's per-class evidence and the `ui-evidence` label.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 001: HealthCore goal progress and wording] --> 003[Task 003: Weight progress header]
    001 --> 005[Task 005: My Goals and watch name the trend]
    002[Task 002: HealthCore calorie share and day wording] --> 004[Task 004: Weight screen fixes]
    002 --> 006[Task 006: Today calorie bar and sum<br/>after plan 69 merges]
    003 --> 007[Task 007: Docs and test map]
    004 --> 007
    005 --> 007
    006 --> 007
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: HealthCore Rules
**Parallel Tasks:**
- ✔️ Task 001: Goal progress fields, trend wording, maintenance rounding, watch snapshot field
- ✔️ Task 002: Calorie budget share, day wording, month grouping

### ✅ Phase 2: Screens
**Parallel Tasks:**
- ✔️ Task 003: Weight tab progress header (depends on: 001)
- ✔️ Task 004: Log Weight wording, focused form, rows, empty state (depends on: 002)
- ✔️ Task 005: My Goals result and watch goal line (depends on: 001)
- ✔️ Task 006: Today calorie bar and full sum (depends on: 002; plan 69 merged)

### ✅ Phase 3: Docs and Test Selection
**Parallel Tasks:**
- ✔️ Task 007: Glossary, README, UI test selection map (depends on: 003, 004, 005, 006)

### Post-phase Actions
Tasks 003 and 004 both edit `WeightView.swift`; run them one after the other or rebase the second. If plan 69 hasn't merged when Phase 2's other tasks are done, finish the PR without task 006 and do it as a follow-up PR under this plan (task 007's Today README line moves with it).

### Execution Summary
- Total Phases: 3
- Total Tasks: 7

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-17

### Results
All seven tasks landed in PR #334. HealthCore: `WeightGoalSummary` start/trend/fraction/change, `WeightGoalText` trend wording and change line, `MaintenanceEstimate.displayKilocaloriesPerDay`, `WatchSnapshot.trendKilograms`, `CalorieBudget`, `EnergyUnit.signedText`, `MonthSections` (weight rows reuse plan 71's `DayLabel`). App: Weight progress header (opens My Goals), month-grouped rows, empty state with Log Weight and Connect Apple Health, "Log Weight" wording (File > Log Weight…), a focused weight form with the last weight as placeholder, My Goals' trend lines and rounded footnote, the watch's trend line, and Today's calorie bar and Calories sum. No schema or backup change.

### Noteworthy Events
- Code review gate: skipped, as the shared brief records for this repository (the reviewer can't write its readiness file); `code-review.cjs` was not run. An independent general-purpose subagent reviewed `git diff origin/main...HEAD` instead.
  - Fixed: the Weight header used `.accessibilityElement(children: .ignore)` on its Button, replacing the real button; it now sets label, value and hint on the Button itself.
  - Ignored with reason: focus timing (VM runs showed the field focused on iOS and macOS, including from a reminder); `.plain` instead of borderless for the header button (the macOS test opens Settings with a click); shared selection tags between Today's figures and the new sum rows (cosmetic, inspector content is right); the calorie bar as its own VoiceOver element (decision below); three-sentence footnote and joined text fragments (the plan's wording and `WeightGoalText`'s existing pattern); the missing Log Weight… shortcut (issue #337).
- First macOS VM run: Today and Settings tests hung with "main thread busy" after a calorie change. Cause: a linear `ProgressView` inside Today's `ViewThatFits` figures made the Mac layout loop when its fill changed. Replaced both bars with a shape-drawn `ShareBar` whose size doesn't depend on its fill; the reruns passed.
- `WeightGoalTests` is over the PR selection cap, so the `HealthTracker/Weight/` map entry defers it; a PR runs it when its own file changes.
- Deviations: day wording reuses plan 71's HealthCore `DayLabel` (and the app's `LoggedDay.label()`) instead of a new `DayText`. The calorie bar is a separate VoiceOver element ("Eaten, 882 kcal of 2,616 kcal") so `today-remaining`'s value stays the figure the UI tests read. The Weight rows/empty-state gate checks live in `WeightGoalTests` (already seeding weigh-ins and now mapped to Weight). Trends' goal footer puts the spoken progress in its label, because a Mac group element exposes no value. No `weight.trendHeader` container identifier test; the no-goal header is found by `weight.trendValue` and `weight.setGoal`.

### Necessary follow-ups
- #337: shortcuts for File > Log Weight… and New Food.
- Screen recording of logging a weight with the keyboard up was not made (XCTest can't record under `xcodebuild test`); the focused-form screenshots stand in.

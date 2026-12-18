---
id: 79
summary: "Make Trends easier to read: name the Calories headline's second number and use one term per figure, keep the legend visible when a day is chosen, fit the weight chart's y-axis to the data on Week and Month, and start the charts at the first day with data"
created: 2026-12-16
---

# Plan: Trends Readability

## Original Work Order

> Write Strikethroo plan 79, "Trends readability", from findings C7, C8, C9, C10 (findings-C-progress.md) and D20 (findings-D-crosscutting.md). Coordinator: label what the Calories headline's second number is and use one term (match My Goals/ui-text.md); a tapped day's values don't hide the legend permanently; weight chart y-axis shows detail on Week/Month and the full gap to goal on 6 Months/Year; clamp ranges to the data and consider an "All" range; D20 accepted unless seen on device (note only). Aggregation stays in HealthCore TrendReport.

The findings, as written by the UX review of `origin/main` at `a40ac8c` (CI screenshots and code, nothing run on a device):

> **C7 (Med).** Trends' Calories headline "1,845 kcal of 2,254 kcal" doesn't say what the second number is, and the card uses Budget and Goal while My Goals adds Maintenance: three figures near 2,000 with no explanation of how they relate. Suggested: caption "Average eaten of average budget"; a one-line footer "Budget is your daily goal plus Active Energy."; consider the headline as a difference.
>
> **C8 (Med).** Tapping a chart day replaces the legend with the day's values, and on iPhone it stays that way until the same day is tapped again. With a goal, the Goal Weight row also sits between the legend and the chart it explains. Suggested: keep the legend always visible and show the selection on its own line; clear the selection on a tap outside the chart; move the goal row above the headline or below the chart.
>
> **C9 (Med).** With a goal set, the weight chart stretches to include the goal line, so the weigh-ins are pressed into a band at the top. With 20 kg to go a month of data would look flat. Suggested: include the goal only when it is within about twice the data's own span; otherwise fit the data and pin a "Goal 75.0 kg ↓" label to the edge.
>
> **C10 (Med).** Year (and 6 Months) on a shorter history leaves half the chart empty. There is no "All" range for longer histories. Suggested: start the x-axis at the first bucket with data in any of the three series (they stay aligned). Consider an All range later.
>
> **D20 (Low).** "In dark mode the tab bar is hard to read over the chart." Tab labels sit on orange bars as Trends scrolls beneath the glass bar. System behaviour; check on a device first.

## Plan Clarifications

The user delegated this plan's questions to the coordinator. **User** rows come from triage.md's "User decisions", **Coordinator** rows from its "Coordinator judgements" or from the coordinator's brief for this plan, and **(Coordinator)** rows were decided while writing the plan, with the reasoning given.

| Question | Answer |
| --- | --- |
| Is seeing the full gap to the Goal Weight worth losing detail on the weight chart? | **Coordinator** (triage C9): detail first on Week and Month, the full gap on 6 Months and Year. |
| What happens to D20 (dark tab bar over the calorie bars)? | **Coordinator** (triage D20): accept it unless it bothers on a real device. This plan changes nothing for it; it is recorded under Notes. |
| What does the Calories headline's second number get called, and which terms does the card use? | **Coordinator** (brief), detailed as **(Coordinator)**: the headline keeps "1,845 kcal of 2,254 kcal"; its caption names both numbers ("Daily average eaten of budget"), and a footnote says once what the budget is ("Budget is your Daily Goal plus Active Energy."). Each figure gets one name, matching My Goals and `docs/ui-text.md`: **Budget** (goal plus Active Energy, the green line), **Daily Goal** (the calorie goal, the dashed line; My Goals' field is the Daily Goal) and **Goal Weight** (the weight chart's line). The bare word "Goal" leaves Trends, where it currently names both the calorie goal and the weight goal on one screen. Reasoning: Budget is the number the user is actually judged against ("On budget 27 of 28 days"), so renaming it would break that caption; the dashed line is the My Goals field, so it takes that field's name. Maintenance doesn't appear on Trends at all (it is only in My Goals' footnote), so nothing changes for it. |
| Should the headline become a difference ("409 kcal under budget, on average")? | **(Coordinator)**: no. The brief asks to label the second number, not to replace it; the two absolute numbers also line up with the chart's y-axis. A difference can follow later without rework. |
| Where does a chosen day's readout go? | **(Coordinator)**: on its own line below the legend, which never disappears. The line appears only while a day or week is chosen. On iPhone and iPad it has a Clear button (VoiceOver: "Clear Selection"); tapping the chosen day again, tapping outside the plot, tapping elsewhere on the same card, or changing the range also clears it. On the Mac, where hovering chooses and leaving the chart clears, there is no Clear button. Applies to all three cards (Weight, Calories, Macros). |
| Where does the Goal Weight row go on the weight card? | **(Coordinator)**: below the chart, so the headline, legend and chart sit together. Above the headline would put a second large figure above the card's own headline. |
| What is the exact y-axis rule? | **(Coordinator)**, from the triage decision and the reviewer's "about twice the data's span": on 6 Months and Year the axis spans the data and the Goal Weight (as now). On Week and Month it spans the data, and includes the Goal Weight only if that at most doubles the data's span (the data's span counted as at least 1 kg, so one weigh-in near the goal still shows it). Otherwise the chart fits the data and pins a "Goal Weight 75.0 kg" label with an arrow to the top or bottom edge, on the side where the goal lies. The rule lives in HealthCore's `WeightSeries`. |
| What does "clamp ranges to the data" mean exactly? | **(Coordinator)**: when the user's history starts inside the range, the charts start at the bucket holding the first day with data, where data means a weigh-in or a day with logged food (calorie goals and Active Energy alone don't count, as they exist before anything is logged). History is all of it, not only the range: a weigh-in or meal before the range means no clamp. All three charts share the clamped start, so they stay aligned. |
| How short can a clamped range get? | **(Coordinator)**: never shorter than 7 days on Month, or 4 weeks on 6 Months and Year. Week is never clamped. Reasoning: a new user with two days of data would otherwise get two bars filling the whole width, which reads worse than empty space. The minimums are constants in HealthCore, tested on Linux. |
| Does clamping change any number? | **(Coordinator)**: no. Clamping only changes what is drawn (the x-axis and the marks in view) and the buckets the Mac and iPad inspector steps through. Every series, summary, headline and Siri answer (`SiriActions.weightTrend`, `averageCalories`, which read the same `TrendReport`) stays as it is. |
| Is an "All" range in scope? | **(Coordinator)**: no. With the clamp, Year already fits any history under a year, and All only matters past that; it also needs a fifth picker segment, a fifth View menu command (⌥⌘5) and a bucket size for multi-year spans. It is additive, so it carries no rework risk later. Recommended to the coordinator as a follow-up issue. |
| Is backwards compatibility needed? | **(Coordinator)**: nothing to keep. No schema, backup, `UserDefaults` or Siri change. The stored range (`@SceneStorage("trendRange")`) keeps its raw values. Accessibility identifiers stay, apart from one new one (the edge label). |
| Do the Mac rules (menu commands, shortcuts, undo, multiple windows) need anything new? | **(Coordinator)**: no. Nothing here edits data, so there is nothing to undo. Choosing a day is a transient readout, not a command (the Mac shows it on hover; the inspector, which already has commands, is unchanged). Selection stays per card and per window, as now. |
| Refinement: which unit does the axis rule's 1 kg minimum span use when the user shows pounds? | Auto-resolved (refinement): kilograms. `WeightSeries` works in kg throughout and the view converts the returned range with `unit.value(fromKilograms:)`, as `WeightYScale` does now. 1 kg (about 2.2 lb) is the threshold in either unit. |
| Refinement: how do hover and the inspector behave with the clamped start? | Auto-resolved (refinement), from `BucketSelection.bucket(at:)` and `TrendSteps`: a pointer maps to a date inside the clamped domain, so it can only find a visible bucket. `inspectedBucket` falls back to the latest bucket when the stored one isn't visible, so an inspected bucket before the clamp (after logging older data changes it) is never shown. Previous is disabled on the first visible bucket. |
| Refinement: where does "tap elsewhere on the card" apply? | Auto-resolved (refinement): iOS and iPadOS only, inside the same `#if os(iOS)` branch as the tap selection. The Mac clears on hover end, as now. With the inspector shown (Mac, wide iPad), a tap still also inspects the bucket, unchanged. |
| Refinement: how does the edge label show its direction without relying on an arrow glyph in text? | Assumption (refinement): an SF Symbol (`arrow.down` or `arrow.up`) next to the localised text "Goal Weight \(weight)", hidden from VoiceOver; the spoken label carries the direction in words ("below the chart" / "above the chart"). Follows `docs/ui-text.md` rules 11–13 (formatter for the number, no symbols read aloud). |
| Refinement: does the clamp change the Trends weight headline's caption ("Trend in the past year") when history is shorter? | Assumption (refinement): no. The change is already measured from the first trend point in the range when history is shorter (`WeightSeries.change`), so the caption stays true. A "since Jun 28" caption would be new wording beyond the findings. |

## Executive Summary

Trends is the screen for "how am I doing over time", and in a few places it makes the user work to read it. The Calories headline shows two numbers and says what neither is; the card calls figures Budget and Goal, and the weight card calls its line Goal too, so one screen has two different "Goals". Tapping a day replaces the legend with that day's values until the same day is tapped again. A Goal Weight several kilograms away squeezes a month of weigh-ins into a thin band, and a short history leaves half of Year empty.

This plan names each figure once, in the terms My Goals and `docs/ui-text.md` already use (Budget, Daily Goal, Goal Weight), labels the headline's numbers and adds one footnote saying what Budget is. The legend stays put, and a chosen day's values go on their own line below it with a way to clear them. The weight chart fits the data on Week and Month (pinning a Goal Weight label to the edge when the goal is off the chart) and keeps the full gap on 6 Months and Year. When the user's history starts inside a range, the charts start there too, with a minimum span so a brand-new history isn't stretched across the width.

The two rules (the weight axis and the clamped start) are decided in HealthCore's `TrendReport` and `WeightSeries` and tested on Linux, as CLAUDE.md requires for chart aggregation. The views only draw what those return. No number changes: summaries, headlines and Siri answers read the same report as before.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Calories headline "1,845 kcal of 2,254 kcal", caption "Average per day · On budget 27 of 28 days" | Same headline; caption "Daily average eaten of budget · On budget 27 of 28 days"; footnote "Budget is your Daily Goal plus Active Energy." when there's a goal | C7: the second number is unnamed and Budget is never explained |
| Calories legend, readout and inspector say "Goal" for the calorie goal; the weight chart's line says "Goal" too | "Daily Goal" for the calorie goal, "Goal Weight" for the weight line, "Budget" unchanged | C7: one name per figure, matching My Goals and the glossary |
| A chosen day replaces the legend; on iPhone it stays until the same day is tapped again | The legend never moves; the readout is a line below it, cleared by a Clear button, a tap elsewhere on the card or outside the plot, the same day again, or a range change | C8: the legend vanishes and there is no obvious way back |
| The Goal Weight row sits between the legend and the chart | The Goal Weight row sits below the chart | C8: the row splits the legend from the chart it explains |
| With a goal, the weight axis always spans the data and the goal | Week and Month fit the data unless the goal is close (at most doubles the span); otherwise an edge label "Goal Weight 75.0 kg" with an arrow. 6 Months and Year keep the full gap | C9: detail on short ranges, the gap on long ones |
| Every range's x-axis spans its full length | When history starts inside the range, the charts start at the first bucket with a weigh-in or logged food (at least 7 days on Month, 4 weeks on 6 Months and Year) | C10: half-empty charts |
| — | D20 unchanged; recorded as accepted unless seen on a device | Triage decision |

### Background

- **Where the code is.** `HealthTracker/Trends/TrendCards.swift` draws the three cards (`WeightCard`, `CaloriesCard`, `MacrosCard`), the shared `Headline`, `LegendOrSelection`, `LegendItem`, the tap and hover selection (`BucketSelection`), the x-domain (`TrendReport.chartDomain`) and the weight y-scale (`WeightYScale`). `HealthTracker/Trends/TrendsInspector.swift` is the Mac and iPad inspector; its week details label the calorie goal "Goal". `HealthTracker/Trends/TrendsView.swift` holds the range picker, loads the report and decides when to reload (`reloadKey`).
- **HealthCore.** `TrendReport.make` builds the buckets (`TrendRange.buckets`), `CalorieSeries`, `MacroSeries` and `WeightSeries`. `WeightSeries.chartRangeKilograms` is today's y-axis rule (data plus goal, with a margin; nil without a goal); `WeightGoalTextTests` tests it. `CalorieSummary` already counts days on budget. `inspectedBucket`, `bucket(before:)` and `bucket(after:)` drive the inspector.
- **Loader.** HealthStore's `TrendLoader.report` fetches the range's meals, every goal, the range's Active Energy and every weight (all history, for the trend seed). It doesn't know when food logging began; it needs one more cheap fetch (the earliest meal with entries) to pass the first logged day to `TrendReport.make`. Siri's `SiriActions.report` calls the same loader.
- **Reload.** `TrendsContent`'s queries are windowed to the range, so a meal logged before the range start doesn't change `reloadKey`. When the chart is clamped, such a meal must remove the clamp, so the view also observes the earliest meal (a query sorted by timestamp, limit 1).
- **Glossary.** `docs/ui-text.md` has Daily Calorie Goal (field: Daily Goal), Goal Weight and Maintenance, but no Budget row. "Calories" says it covers "the day's budget". Today's summary and inspector still say bare "Goal" in their Goal − Food + Active Energy sum; plan 69 is reworking Today, so Today is out of scope here (see Notes).
- **Screenshots behind the findings** (`ui-media/ios-1/`): `83E37642…` (Month, selection replacing the legend), `ADA467DA…` (goal row between legend and chart; data in the top 40 % at 4.6 kg to go), `78F3368B…` (Year with data from June only), `77A5B30A…` (D20).
- **Other plans.** Plan 77 (Weight progress at a glance, C1) may add the trend weight to the Trends weight headline's second line. That touches the headline, not the legend, goal row or axis; whichever lands second merges the other's headline. Plan 81 (larger text) may revisit these cards' layout at accessibility sizes; this plan only keeps them readable at the sizes the evidence tests already capture.

## Architectural Approach

```mermaid
flowchart LR
    Loader["HealthStore TrendLoader<br/>+ first logged day"] --> Make["HealthCore TrendReport.make"]
    Make --> Visible["visibleBuckets / chart start<br/>(clamp, minimum span)"]
    Make --> Axis["WeightSeries axis rule<br/>(range-aware, goal edge)"]
    Visible --> Cards["TrendCards: x-domain, marks in view"]
    Visible --> Inspector["TrendsInspector steps"]
    Axis --> Weight["WeightCard y-scale, goal line or edge label"]
    Cards --> Text["Labels: Budget, Daily Goal, Goal Weight<br/>legend + readout line"]
```

### HealthCore: the clamped chart start

**Objective**: decide, on Linux, where each range's charts start, without changing any number.

`TrendReport.make` takes the first logged day (optional, from the loader) and, with the earliest weigh-in it already receives, works out the first day with data. The report exposes the buckets to draw (`visibleBuckets`, a suffix of `buckets`) and the matching chart start. When the first day with data is on or before the range's first day, or there is no data at all, nothing is clamped. Otherwise the visible buckets start at the bucket holding that day, moved earlier if needed to keep the minimum span (7 days on Month, 4 weeks on 6 Months and Year; Week is never clamped). The constants sit next to `TrendRange`.

The inspector's helpers (`inspectedBucket`, `bucket(before:)`, `bucket(after:)`) step through the visible buckets, so Previous stops at the first bucket drawn. `buckets` and every series and summary stay computed over the full range, so headlines and Siri answers are unchanged. Tests cover: no clamp with history before the range; clamp to a weigh-in or a logged day, whichever is earlier; goals or Active Energy alone don't clamp; the minimum spans; weekly buckets with history starting mid-week; Week never clamped; inspector stepping stops at the visible start; summaries identical with and without the clamp.

### HealthCore: the weight chart's y-axis

**Objective**: show detail on Week and Month and the full gap on 6 Months and Year, as one tested rule.

`WeightSeries` already knows its buckets' granularity, so its axis rule becomes range-aware. It returns the y-range in kg and, when the Goal Weight is left out, which edge the goal lies beyond (above or below). Weekly ranges keep today's behaviour (data plus goal, with the existing margin). Daily ranges fit the data (with the same margin) and include the goal only when the span with the goal is at most twice the data's span, the data's span counted as at least 1 kg. Without a goal the chart fits the data, as now. The existing `WeightGoalTextTests` cases move with the rule; new cases cover a near goal on Month (included), a far goal on Month (left out, edge below or above), any goal on Year (included), one weigh-in, and no goal.

### Loader and reload

**Objective**: give HealthCore the first logged day and reload when it changes.

`TrendLoader.report` fetches the earliest meal that has entries (sorted by timestamp, so normally the first result) and passes its day to `TrendReport.make`. `TrendLoaderTests` (HealthStore, macOS job) checks the value reaches the report. `TrendsContent` adds a query for the earliest meal and folds its timestamp into `reloadKey`, so logging a meal before the range removes a clamp at once.

### Views: one term per figure, labelled headline

**Objective**: every number on the Calories card is named, once, with the glossary's words.

`CaloriesCard`: caption "Daily average eaten of budget · On budget \(n) of \(m) days" when there's a budget (the other two captions stay); a footnote below the chart, "Budget is your Daily Goal plus Active Energy.", when `hasGoal`; legend, readout and mark labels say "Daily Goal" where they say "Goal" now. `TrendsInspector` week details: "Daily Goal". `WeightCard`: the goal line's annotation and VoiceOver label say "Goal Weight". All strings are whole sentences through `String(localized:)`. `docs/ui-text.md` gains a Budget row and notes Daily Goal as the Trends line's name.

### Views: legend and chosen day

**Objective**: the legend never disappears, and a chosen day is easy to clear.

`LegendOrSelection` becomes a legend that is always shown with an optional readout line below it (same identifiers: `trends-weight-selection`, `trends-calories-selection`, `trends-macros-selection`). On iOS the readout line has a Clear button (an icon-only `xmark.circle.fill`, VoiceOver "Clear Selection"). `BucketSelection` keeps its tap and hover behaviour (a tap outside the plot or on the chosen day already clears); each card also clears its selection on a tap elsewhere on the card, without stealing taps from its buttons. On `WeightCard` the Goal Weight row (`trends.weightGoalSummary`) moves below the chart.

### Views: drawing the clamp and the axis

**Objective**: draw what HealthCore decided, nothing more.

`chartDomain` starts at the report's chart start. Each chart draws only marks in the visible buckets (the calorie budget and goal lines otherwise exist before the first logged day). `WeightYScale` uses the new axis range; when the goal is left out, the chart draws no goal rule and pins a small "Goal Weight 75.0 kg" label with an up or down arrow to that edge (identifier `trends.weightGoalEdge`, VoiceOver "Goal Weight 75.0 kg, below the chart" or "above the chart"), in the goal colour.

### UI tests and evidence

**Objective**: keep the gate tests passing and capture every changed state.

`TrendsTests.checkSampleData` keeps choosing a day on each chart and now also asserts the legend is still shown while a day is chosen, and (iOS) that Clear removes the readout. The Trends seed (`UITestSeed+Trends.swift`) has data from late May only, so its Year screenshot shows the clamp. `WeightGoalTests.testEvidenceWeightGoalScreens` expects the edge label (`trends.weightGoalEdge`) on Month, where the seeded weigh-ins run from 82 to 79 kg (a 3 kg span) and the 75.0 kg goal would more than double it, and switches to 6 Months for the goal line (`trends.weightGoalLine`); it scrolls to the moved goal row. Both classes are already in `.github/scripts/ui-test-selection.sh` (Trends files map to `TrendsTests`; `WeightGoalTests` runs when its own file changes), so the map needs no new entry; confirm with `--check`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Marks outside the clamped domain**: Swift Charts can draw marks that fall outside an explicit domain beyond the plot edge.
    - **Mitigation**: the views draw only marks in `visibleBuckets`; screenshots of Year on the seeded data confirm nothing spills left.
- **A card-wide tap gesture swallowing button taps** (Set Goal…, New Weight Entry, Clear).
    - **Mitigation**: buttons take precedence over a parent tap gesture; the gate test presses Set Goal… and Clear after a selection.
- **Layout jump when the readout line appears**: the chart moves down by a line on the first choice.
    - **Mitigation**: accepted; the line stays while choosing other days, and the legend no longer swaps with it. Revisit only if it looks jumpy on a device.
- **Stale clamp after logging a meal before the range**: the range-windowed queries don't see it.
    - **Mitigation**: the earliest-meal query in `reloadKey`.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlap with plan 77** on the weight card's headline.
    - **Mitigation**: this plan doesn't change the headline's value or caption; merge `main` before the PR and keep both changes.
- **Siri answers drifting** if a summary starts reading the visible buckets.
    - **Mitigation**: a HealthCore test asserts summaries and `weight.change` are identical with and without a clamp.
- **Build warnings fail CI** (unused `buckets` paths, deprecated APIs).
    - **Mitigation**: run the Mac VM `build` job before marking the PR ready.
</details>

## Success Criteria

### Primary Success Criteria

1. The Calories caption names both headline numbers, the Budget footnote shows whenever there is a goal, and no Trends text or VoiceOver label uses bare "Goal" for the calorie goal or the Goal Weight.
2. Choosing a day on any card leaves its legend in place; the readout appears below it and clears with Clear (iOS), a tap elsewhere on the card, a tap outside the plot, the same day again, or a range change.
3. The Goal Weight row is below the weight chart.
4. On Week and Month, the weight chart fits the data unless the goal at most doubles the span, and otherwise shows the edge label; on 6 Months and Year it spans data and goal. HealthCore tests cover each case.
5. With history starting inside a range, all three charts start at the first bucket with a weigh-in or logged food (respecting the minimum spans); with earlier history they span the full range. HealthCore tests cover the rules, and the summaries and Siri answers are unchanged.
6. `swift test` in `Packages/HealthCore` passes on Linux; HealthStore tests, the `build` job and the Trends and WeightGoal gate tests pass on a Mac VM or CI, with no build warnings.
7. Screenshots of every changed state on iOS and macOS are in the PR, per `POST_EXECUTION.md` (UI evidence below), and the Demo Readiness checklist is met.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` and confirm the new clamp and axis tests pass, including the "summaries unchanged" test.
2. Run `scripts/mac-vm/run.sh packages`, then `build`, then `ios --changed` and `macos --changed` (exit 75 means no VM: push and let CI run them). Confirm `TrendsTests` and `WeightGoalTests` ran and passed and the build had no warnings.
3. `grep -n '"Goal"' HealthTracker/Trends/*.swift` returns nothing; `grep -n 'Budget is your Daily Goal' HealthTracker/Trends/TrendCards.swift` finds the footnote.
4. Open the screenshots the tests attach and check, on iOS light and dark and on macOS:
   - Trends Month with a day chosen on the weight and calorie cards: legend and readout both shown; the Calories caption and footnote.
   - Trends Year on the seeded data: the charts start in late May, no marks left of the axis.
   - Trends weight card with the goal on Month: data fills the height, "Goal Weight 75.0 kg" edge label at the bottom, Goal Weight row below the chart.
   - The same goal on 6 Months: goal line in view.
   - Macros card with a week chosen on 6 Months.
5. Run `.github/scripts/ui-test-selection.sh --check` and confirm no unmapped-path warning.

### UI evidence

The cards change on iPhone, iPad and Mac, so screenshots are needed on iOS (Simulator) and macOS, through XCUITest attachments:

- **States per screen**: Trends with sample data (Month and Year, with a day chosen and after Clear); a short history (the Trends seed's Year view); a goal far from the data on Month (edge label) and on 6 Months (line); a goal near the data on Month (line); no calorie goal (no footnote, Set Goal… shown); the existing empty states (No Weights, No Recent Weights, No Meals Logged) unchanged.
- **Sample data**: the existing `-seed-trends` seed and the WeightGoal seed (79–82 kg weigh-ins, Goal Weight 75.0 kg). No new seed is needed for the far-goal case; the near-goal case comes from a HealthCore test rather than a screenshot, unless the existing seeds already show it.
- **Evidence tests**: new screenshot-only states go in a `testEvidence…` test that launches once per seed and switches the colour scheme with `setAppearance(_:in:)`. Asserting tests (legend shown, Clear works) stay in gate tests.
- **Video**: a short screen recording on iPhone of choosing a day, choosing another, then Clear, since a still can't show the readout clearing.
- Add the `ui-evidence` label once the code is final and re-run, for iPad screenshots, then remove it. Embed everything in the PR per "Pull Request UI Evidence" in `POST_EXECUTION.md`.

## Documentation

- `docs/ui-text.md`: add a **Budget** row ("The Daily Goal plus that day's Active Energy, on Trends: the green line, the headline's second number, 'On budget'. Explained once in the card's footnote." Don't use: "Allowance", "Target"); note in the Daily Calorie Goal row that the calorie goal's line on Trends is called "Daily Goal", and in Goal Weight that the Trends chart labels its line "Goal Weight".
- CLAUDE.md: no change. Its Trends rule (aggregation in HealthCore's `TrendReport`, views only draw) already covers the clamp and the axis rule; the plan follows it.
- README: no change (it doesn't describe the Trends cards' wording or axes).

## Resource Requirements

### Development Skills

SwiftUI and Swift Charts (domains, annotations, overlays), Swift Testing in HealthCore, XCUITest with the project's evidence-test rules.

### Technical Infrastructure

Linux for HealthCore tests; a Mac VM (`scripts/mac-vm/run.sh`) or CI for HealthStore tests, the app build and UI tests. No new dependency.

## Integration Strategy

One PR. HealthCore changes (clamp, axis rule) and their tests first, then the loader, then the views and UI tests, so each step builds. Merge `main` before marking the PR ready, in case plan 77 or 69 has touched the weight card or Today in the meantime.

## Notes

- **D20 (dark tab bar over the calorie bars)**: accepted, per the triage decision. It is the system's glass tab bar over scrolled content. If it bothers on a real device, a bottom scroll-edge effect or content margin on Trends is the reviewer's suggested fix, as its own small PR.
- **Today still says bare "Goal"** in its summary and inspector sum (Goal − Food + Active Energy). It is out of scope here because plan 69 is reworking Today; that plan, or a follow-up, should adopt "Daily Goal" to match.
- **"All" range**: deferred (see Plan Clarifications); suggested to the coordinator as a follow-up issue.
- **Change log**:
  - 2026-12-16: Plan written from findings C7, C8, C9, C10 and D20, with the coordinator's decisions.
  - 2026-12-16: Refinement: recorded the axis rule's unit, how hover and the inspector behave with the clamped start, where the card-wide tap applies, the edge label's direction in VoiceOver, and that the weight headline's caption stays.
- **Dropped or changed findings**: none dropped. All four C findings were confirmed against the code and screenshots. C7's "Maintenance" part needs no change on Trends, because Maintenance appears only in My Goals.

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 01: HealthCore clamped chart start] --> 003[Task 03: Loader first logged day]
    001 --> 005[Task 05: Draw clamp, axis and goal edge]
    002[Task 02: HealthCore weight axis rule] --> 005
    003 --> 005
    004[Task 04: Card wording and legend] --> 005
    004 --> 006[Task 06: UI tests and evidence]
    005 --> 006
```

No circular dependencies.

### ✅ Phase 1: HealthCore rules and card text
**Parallel Tasks:**
- ✔️ Task 01: HealthCore: clamp the charts' start to the first day with data
- ✔️ Task 02: HealthCore: weight chart y-axis rule by range
- ✔️ Task 04: Trends cards: one term per figure, legend always shown, goal row below the chart

### ✅ Phase 2: Loader
**Parallel Tasks:**
- ✔️ Task 03: HealthStore: pass the first logged day to the report (depends on: 01)

### ✅ Phase 3: Drawing
**Parallel Tasks:**
- ✔️ Task 05: Trends charts: draw the clamped start, the new weight axis and the goal edge label (depends on: 01, 02, 03, 04)

### ✅ Phase 4: Tests and evidence
**Parallel Tasks:**
- ✔️ Task 06: UI tests and evidence for the Trends changes (depends on: 04, 05)

### Post-phase Actions

After Phase 4: run the Self Validation steps, then open the PR with the UI evidence per `POST_EXECUTION.md`.

### Execution Summary
- Total Phases: 4
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-17

### Results
- HealthCore: `TrendReport.visibleBuckets`, `chartStart` and `isVisible`; `TrendRange.visibleBuckets(of:firstDayWithData:)` and `minimumVisibleBuckets` (7 days on Month, 4 weeks on 6 Months and Year, Week never clamped); the inspector helpers and `bucket(containing:)` use the drawn buckets. `WeightSeries.chartRangeKilograms` is range-aware and `goalEdge` (`WeightGoalEdge`) says where a left-out goal lies. New `TrendClampTests` and rewritten `WeightChartRangeTests`; 498 tests pass on Linux, including "clamping changes no number".
- HealthStore: `TrendLoader.firstLoggedDay` (earliest meal with entries) feeds `TrendReport.make`; one new `TrendLoaderTests` case.
- App: `LegendAndSelection` (legend always shown, readout line below, Clear on iOS, card-wide tap clears on iOS), Calories caption and Budget footnote, "Daily Goal" and "Goal Weight" wording, the Goal Weight row below the chart, the clamped x-domain, the edge label (`trends.weightGoalEdge`), and the earliest-meal query in `reloadKey`.
- Tests: `TrendsTests` (legend stays, Clear and card tap on iOS, footnote; two new evidence tests), `WeightGoalTests` (edge label on Month, line on 6 Months). The UI test map is unchanged (adding `WeightGoalTests` to `HealthTracker/Trends/` broke the map's own tests, so it was reverted; the class runs here because its file changed).
- Docs: `docs/ui-text.md` (Budget row, Daily Goal and Goal Weight notes).

### Noteworthy Events
- Tasks were executed directly by the plan agent, not by per-task sub-agents (the router returned `native-override`, model sonnet). The six tasks share one view file and one coordinator-assigned agent per plan is the standing rule.
- Code review gate result (verbatim): {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."} (stderr/stdout detail about the blocked readiness-file write and the missing codex/cursor/gemini/copilot/opencode executables trimmed from the detail field.)
- Independent review (fresh general-purpose agent), no certain bugs:
  - Fixed: the edge label inside `.chartOverlay` took the chart's accessibility identifier and label, so UI tests (and VoiceOver) couldn't find it. Both VM runs confirmed it; the label now draws from an `overlayPreferenceValue` outside the chart's accessibility element. The label moved to the leading corner, clear of the newest data. Legend symbols are hidden from VoiceOver. Clear has a wider tap target.
  - Accepted and noted in a comment: the view's reload key watches the earliest meal, while the loader skips empty meals (sync leftovers).
- The app has its own `PreferenceKey` type, so the new key conforms to `SwiftUI.PreferenceKey`.
- On the Mac the readout line's space (two lines) is always kept. Hovering chooses a day, so a chart that moved as the pointer entered would move out from under it.
- Merged `origin/main` once (#347, animations off in iPhone UI tests); no test here relies on an animation.

### Necessary follow-ups
- #353: an "All" range.
- D20 (dark tab bar over the calorie bars) is unchanged, as decided.
- Today still says bare "Goal" in its sum (out of scope; see Notes).

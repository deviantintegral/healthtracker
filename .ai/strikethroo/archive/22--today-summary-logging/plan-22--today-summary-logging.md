---
id: 22
summary: "Give Today a large Calories Remaining and Active Energy summary at the top, and let today's meals be logged from Today"
created: 2026-12-04
---

# Plan: Today Summary and Logging from Today

## Original Work Order

> **#88 Above Calories, Today should have a larger, "most important" info section**
>
> Show clearly "Calories Remaining" and "Active Energy" at the top. Don't actually show "Most important" - just know that's the hierarchy of information.

> **#84 Add logging today's meals from the Today screen**
>
> (no body)

Neither issue has comments or screenshots.

## Plan Clarifications

The user wasn't available while this plan was written and authorized autonomous operation. Every row says where its answer came from. Rows marked **Open — needs user** are product decisions only the user can make; the plan follows the recommended default until the user says otherwise. The approval gate was skipped. **Update 2026-12-04:** the user has since answered every open question in conversation; those rows are now marked **User**.

| Question | Answer |
| --- | --- |
| What goes in the new top section? | From #88: Calories Remaining and Active Energy, larger than the rows below, with no section header and no "Most important" text. Calories Remaining comes first, as the main figure. |
| Do Remaining and Active Energy stay in the Calories section too? | **User** (2026-12-04): chose the recommended default: no, they move. The Calories section keeps Goal and Food, so nothing is shown twice. |
| What does the top section show when there's no goal, or no activity data? | Auto-resolved from `TodayView`: the same fallbacks the rows use now, moved up. With no goal, Calories Remaining shows the Set a Goal button (`today-set-goal`). With no activity, Active Energy shows "No activity data", plus the Connect Apple Health button on iOS when Health is available and not connected (`ConnectHealthPrompt`). |
| How is going over the goal shown? | **User** (2026-12-04): chose the recommended default: when Remaining is below zero, the label reads "Calories Over" and the value shows the amount over, as a positive number. Today a large "−250 kcal" would be the only cue. The colour doesn't change, so nothing relies on colour alone. |
| How does Today log meals (#84)? | **User** (2026-12-04): chose the recommended default: a Meals section right under the top summary, with one row per meal type (Breakfast, Lunch, Dinner, Snack). Each row shows today's energy for that type, or "Nothing logged", and has an Add Food button. Add Food opens the existing `EntryForm` for today's meal of that type. Viewing, editing and deleting entries stay in the Log. |
| Which meal does Today's Add Food add to? | Auto-resolved from `EntryForm(emptyMeal:)` and `EmptyMeals.savedMeal` (plan 14): `EntryForm(emptyMeal: .slot(type, on: today))` adds to the latest saved meal of that type today, or saves a new meal with the food, timed to the current minute. That's what the Log's empty meals do, so the two screens agree and no new rule is needed. |
| Where do two meals of the same type (a second snack) go? | Assumption: the Meals row for that type adds up all of today's meals of the type. Add Food goes into the latest, as above. Extra meals at set times are still made in the Log with +. |
| Do ⌘N or File > New Meal change? | Auto-resolved from `NewItem.section`: no. New Meal still switches to the Log, which owns the Meal form. |
| Is backwards compatibility needed? | Auto-resolved: no data change. No schema, backup, Health sync or Siri change. The `today-remaining`, `today-food` and `today-set-goal` accessibility identifiers are kept, so existing UI tests keep finding them. |
| Where does the per-meal-type total live? | Auto-resolved from CLAUDE.md: summing today's meals by type (with "unknown" when no entry lists energy) is a small pure function in HealthCore with Linux tests. The view only draws it. The over/remaining wording choice is also decided there, so it's tested. |
| How does a meal type with some entries lacking energy show? (refinement) | Auto-resolved from `DailyNutrition.total(logged:)` and `NutrientTotalRow`: the same way Today's nutrients do. The total is a lower bound and shows "≥", so the Meals rows and the Nutrients section agree. |
| Which sheets does Today have to fold into one? (refinement) | Auto-resolved from `TodayView` and `RootView`: on macOS, Today has no sheet today (Set a Goal is a `SettingsLink`), so Add Food is its only one. On iOS, Set a Goal's Settings sheet moves into the same `.sheet(item:)` as Add Food. The toolbar's Settings sheet stays in `RootView`. |
| Which of today's meals count? (refinement) | Auto-resolved from `DayMealsList`: Today's `@Query` uses `Meal.candidates(for:)`, a widened window, so the per-type input is filtered to `loggedDay == day` first, as the Log does. |
| Does this overlap other plans? | Auto-resolved, see Notes: plan 29 (Today inspector, built on plan 21) also changes `TodayView`; PR #67 (plan 12) adds reminders that open Add Food from the Log; plan 23 (#86) may reshape `EntryForm`. |

## Executive Summary

Today answers one question first: how much more can I eat today? Right now the answer, Remaining, sits at the bottom of the Calories section in headline type, below Goal, Food and Active Energy. This plan moves Calories Remaining and Active Energy into a larger summary at the top of Today, with no header, so the most important numbers are the first thing you see (#88). Goal and Food stay in the Calories section below.

Today also becomes a place to log (#84). A Meals section under the summary lists Breakfast, Lunch, Dinner and Snack with today's energy for each, and an Add Food button. It opens the same Add Food form the Log uses, through the same "today's meal of this type, or a new one" rule from plan 14. So a food logged from Today lands exactly where the Log's empty meal would have put it, as one undo step. Viewing and editing entries stays in the Log.

The few calculations (per-type totals, and whether Remaining reads as remaining or over) go in HealthCore with Linux tests. The UI change is limited to `TodayView` and is verified by CI and on a Mac only.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Remaining is the last row of the Calories section, in `.headline`. | Calories Remaining is the first, largest figure on Today, in a summary with no header. | #88: show the most important information first. |
| Active Energy is a plain row in the Calories section. | Active Energy sits beside (or, at large text sizes, under) Calories Remaining in the summary. | #88. |
| The Calories section has Goal, Food, Active Energy and Remaining. | It has Goal and Food. | No number is shown twice. |
| Going over the goal shows a negative Remaining. | It reads "Calories Over" with the amount over. | A large negative number is easy to misread. |
| Today can't log anything. Logging starts in the Log. | A Meals section lists today's four meal types with their energy, each with Add Food. | #84. |

### Background

- `HealthTracker/Today/TodayView.swift` draws a `List` with a Calories section (Goal, Food, Active Energy with the iOS `ConnectHealthPrompt`, Remaining or Set a Goal) and a Nutrients section, from `DaySummary` (HealthStore). On iOS the Settings sheet is presented from Today's toolbar and from Set a Goal.
- Plan 14 added empty meals to the Log. `EntryForm(emptyMeal:undoManager:onLogged:)` takes an `EmptyMeal`. For a `.slot` empty meal it adds to the day's latest saved meal of that type (`EmptyMeals.savedMeal`) or inserts a new `Meal` with the food in one undoable edit.
- `RemainingCalories.compute` (HealthCore) returns `.noGoal` or `.kilocalories(goal − eaten + active)`.
- macOS sheets nested inside other views don't present reliably (issue #34). The Log uses one `.sheet(item:)` plus `.observes(sheet == nil)`.
- UI tests read `today-remaining`, `today-food` and `today-set-goal` (`LoggingFlowTests`, `RecipeTests`, `ReferenceFoodsTests`, `DuplicateFoodTests`, `SmokeTests`).

## Architectural Approach

```mermaid
flowchart TD
    DS["DaySummary (HealthStore)<br/>goal, food, active, nutrients"] --> Top
    RC["HealthCore: remaining or over"] --> Top["Summary (no header)<br/>Calories Remaining / Over · Active Energy"]
    MQ["Today's meals (existing @Query)"] --> MT["HealthCore: energy per meal type"]
    MT --> Meals["Meals section<br/>Breakfast · Lunch · Dinner · Snack<br/>energy + Add Food"]
    Meals -->|Add Food| EF["EntryForm(emptyMeal: .slot(type, today))<br/>one .sheet(item:) on TodayView"]
    EF -->|"saves into today's meal of the type<br/>(plan 14 rule), undoable"| MQ
    DS --> Cal["Calories: Goal, Food"]
    DS --> Nut["Nutrients (unchanged)"]
```

### HealthCore Rules

**Objective**: Keep the small calculations testable on Linux.

- **Per-type energy**: given today's meals as value types (meal type and energy, or none when no entry lists energy), return one row per `MealType` in `allCases` order, with the summed energy, "nothing logged" when the type has no meals or only empty ones, "unknown" when it has entries but none list energy, and a lower-bound flag (shown as "≥") when only some do. It reuses `DailyNutrition.total(logged:)` per type rather than adding new arithmetic. Tests cover: an empty day, two snacks summed, an empty saved meal, entries without energy, and a mix.
- **Remaining wording**: a small addition to `RemainingCalories` (or next to it) that says whether the value is remaining or over, and the amount to show, so the label and the number come from one tested place. Zero counts as remaining. Tests cover: under, exactly at, and over the goal, and no goal.

### Top Summary

**Objective**: Put Calories Remaining and Active Energy first and larger (#88).

- A first `Section` with no header in `TodayView`'s list, holding a two-figure summary: Calories Remaining (or Over) as the larger figure, Active Energy as the second. Each figure is a caption-style label above a large number in the energy unit setting, using monospaced digits so it doesn't jump as values change. The layout uses `ViewThatFits` (side by side, else stacked) so large Dynamic Type sizes and narrow iPad split views don't truncate.
- The fallbacks move with the values: Set a Goal (keeping `today-set-goal`) in place of Remaining, and "No activity data" plus the iOS Connect Apple Health prompt in place of Active Energy.
- Accessibility: each figure is one element read as label then value (for example "Calories Remaining, 1,240 kilocalories"). `today-remaining` stays on Remaining's value and a new `today-active-energy` goes on Active Energy's.
- The Calories section keeps Goal and Food (`today-food`) and loses the two moved rows.

### Meals Section and Add Food

**Objective**: Log today's meals without leaving Today (#84).

- A Meals section after the summary, before Calories. Each row shows the meal type's name, its energy today (from the HealthCore rule, in the energy unit setting), or "Nothing logged", and an Add Food button labelled for VoiceOver with the meal ("Add Food to Lunch"), with identifier `today-add-<MealType>`.
- `TodayView` gets the environment `undoManager` and one `.sheet(item:)` for its forms, with `.observes(sheet == nil)` as the Log does, so sheets present on macOS. On iOS, Set a Goal's Settings sheet moves into the same item. The toolbar's Settings button in `RootView` is unchanged. Add Food presents `EntryForm(emptyMeal: .slot(type, on: day), undoManager:)`. Cancelling saves nothing. Saving updates the summary, the Meals row and the Nutrients at once through the existing queries.
- The section is shown for today only. `TodayView` is only ever built for today (`SectionView` rebuilds it at midnight with `.id(today)`), so a form left open over midnight still uses the day it was opened for, the same as the Log.
- Today's existing `@Query` of meals provides the per-type input, filtered to meals whose `loggedDay` is the day, because `Meal.candidates(for:)` is a widened window. No new query.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **macOS sheet presentation (#34)**: a second sheet modifier on Today could stop either sheet from presenting on macOS.
    - **Mitigation**: one `.sheet(item:)` for all of Today's forms, plus `.observes(sheet == nil)`. A macOS UI test opens Add Food from Today.
- **Large type and narrow widths**: two large figures side by side could truncate on iPhone SE-size screens, at accessibility text sizes, or in a narrow Mac window.
    - **Mitigation**: `ViewThatFits` falls back to stacking. Screenshots at a large Dynamic Type size on iPhone and at the minimum Mac window width.
</details>

<details>
<summary>Implementation Risks</summary>

- **Plan 29 (Today inspector) changes the same file**: it makes Today's rows selectable and adds an inspector.
    - **Mitigation**: land this plan first if possible (plan 29's Notes ask for that). Keep the summary and Meals section as ordinary list sections so plan 29 can tag them for selection.
- **Existing UI tests read `today-remaining` from the Calories section**: moving it could break tests that scroll to it or expect "Remaining" text.
    - **Mitigation**: keep the identifiers. Update any assertion on the label text, and add assertions for "Calories Over".
</details>

## Success Criteria

### Primary Success Criteria

1. Today's first section, with no header, shows Calories Remaining and Active Energy in larger type than the rest of Today. No "Most important" text appears anywhere.
2. Over the goal, it reads "Calories Over" with the positive amount. With no goal, it offers Set a Goal. With no activity, it shows "No activity data" (and Connect Apple Health on iOS when available).
3. The Calories section shows Goal and Food only, and the Nutrients section is unchanged.
4. Today lists Breakfast, Lunch, Dinner and Snack with today's energy for each. Add Food on one logs a food into today's latest meal of that type, or a new one if there's none. The summary, the row and the Log update. Undo removes it, and the new meal if one was made, in one step.
5. Cancelling Add Food from Today saves nothing.
6. `swift test` passes in `Packages/HealthCore` with the new tests. The UI tests pass in CI on macOS and iPhone.
7. Screenshots of the states below, on iPhone, iPad and macOS, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the new tests pass on Linux.
2. Push and confirm the macOS, iPhone and iPad CI jobs pass.
3. UI tests attach screenshots (XCUITest attachments, exported to CI's `ui-media` artifact), using realistic data from the existing seeds (`-seed-empty-meals YES` has breakfast and lunch logged today; `-seed-quick-logging YES` has everyday foods):
   - Today under the goal with activity; over the goal ("Calories Over"); with no goal (Set a Goal); with no activity (and Connect Apple Health on iOS); an empty day.
   - On iPhone, also at an accessibility Dynamic Type size, and in dark mode. On macOS, also at the minimum window width. On iPad, one light-mode screenshot of each of the first two states.
   - Add Food opened from Today's Lunch.
4. Numbered screenshots record the logging flow, since XCTest can't screen-record under `xcodebuild test` (as earlier plans found): Today → Add Food on Dinner → pick a food → amount → saved, with Today's Dinner row and Calories Remaining updated → Log shows the new Dinner. Make the PR's video from them.
5. A UI test logs a food from Today's Dinner with no Dinner logged, checks a Dinner meal appears in the Log with that food, undoes (macOS), and checks it's gone. Another cancels Add Food and checks nothing was added.
6. Existing tests that read `today-remaining`, `today-food` and `today-set-goal` pass unchanged.
7. Look at each downloaded screenshot against the Demo Readiness list: no truncation, numbers in the user's energy unit, VoiceOver labels on the figures and each Add Food button. Say in the PR what only a real Mac could check.

## Documentation

- README.md: the Daily totals paragraph ("Remaining calories = goal − eaten + active energy. With no goal, Today asks you to set one in Settings.") gains a sentence saying Today shows Calories Remaining (or Over) and Active Energy at the top, and lets you log each of today's meals with Add Food, using the same meal rule as the Log's empty meals. No AGENTS.md exists. CLAUDE.md needs no change.

## Resource Requirements

### Development Skills

SwiftUI lists, `ViewThatFits` and Dynamic Type on iOS and macOS; the existing `EntryForm` and plan 14 empty-meal flow; XCUITest.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or the `utm-mac-1` VM), Swift on Linux for HealthCore. No new dependencies.

## Integration Strategy

Changes are confined to `TodayView.swift` and a small HealthCore addition with tests. `EntryForm` and the plan 14 rules are reused unchanged.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:**
  - plan 24 (UI text review), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
  - plan 29 (Today inspector), recommended. Both change `TodayView`, and plan 29 tags plan 22's new rows for selection.
- **No required order (whichever lands second rebases):**
  - plan 23 (Add Food dialog): Both use `EntryForm`; Today's Add Food inherits plan 23's layout.
  - plan 30 (Trends inspector): Both change `TodayView`; plan 30 extracts a shared day-summary view from it.
  - plan 27 (watchOS app): The watch glance shows the same numbers as Today.
- **Plan 12 (logging reminders, PR #67, in progress):** no required order; it also opens Add Food for a meal.

- **Plan 29 (today-inspector, #87, built on plan 21)** makes Today's rows selectable on Mac and iPad and explains each number in an inspector. Land this plan first if possible. Plan 29 then tags the new summary figures (Calories Remaining, Active Energy) and the Meals rows for selection.
- **PR #67 (plan 12, reminders)** opens Add Food for today's meal from a notification, through the Log. Logging from Today uses the same `EntryForm` and meal rule, so the two agree. No conflict in `TodayView`.
- **Plan 23 (add-food-dialog, #86)** may redesign the Add Food form. Today only presents it, so it picks up that redesign without changes.
- **Plan 24 (ui-text-review, #82)** may reword "Calories Remaining", "Calories Over" and "Nothing logged".
- Not in scope: editing or deleting entries from Today, adding extra meals from Today, Log Again from Today, and any change to the Nutrients section.

## Change Log

- 2026-12-04: Plan created by an autonomous subagent; the user wasn't available, so clarifications are marked Auto-resolved, Assumption or Open — needs user, and the approval gate was skipped.
- 2026-12-04: Refined autonomously (st-refine-plan): Meals rows show "≥" like Today's nutrients, the per-type sum reuses `DailyNutrition`, the candidate meals are filtered to the day, and the plan says which sheets fold into one on each platform.
- 2026-12-04: The user answered every "Open — needs user" row, choosing the recommended default each time; those rows are now marked **User**. The plan's scope is unchanged.
- 2026-12-04: Plan 21 was split into plans 21, 29, 30 and 31 (PR #126); references to plan 21 now point at the plan that holds that work.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 001: Today rules in HealthCore] --> 002[Task 002: Today summary and Meals UI]
    002 --> 003[Task 003: UI tests, screenshots and README]
```

### ✅ Phase 1: HealthCore Rules
**Parallel Tasks:**
- ✔️ Task 001: Energy per meal type and remaining-or-over wording in HealthCore, with Linux tests

### ✅ Phase 2: Today UI
**Parallel Tasks:**
- ✔️ Task 002: Today's summary and Meals section, with Add Food (depends on: 001)

### ✅ Phase 3: Verification
**Parallel Tasks:**
- ✔️ Task 003: UI tests, screenshots and README for Today (depends on: 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- HealthCore: `MealTypeEnergy.rows(for:)` (per-type energy through `DailyNutrition`, with nothing logged, unknown and "≥" lower bounds) and `RemainingCalories.display` (remaining or over; anything under half a kcal over reads as 0 remaining). `swift test` passes all 188 tests.
- `TodayView`: a headerless summary (Calories Remaining or Over, and Active Energy, in `ViewThatFits`), a Meals section with Add Food through `EntryForm(emptyMeal: .slot(type, on: day))` (plan 14's `EntryDestination.emptyMeal`), one `.sheet(item:)` with `.observes`, and a Calories section with Goal and Food only.
- UI tests: the new `TodayTests` (summary states, logging Dinner from Today with undo on macOS, cancelling, and iPhone large text and dark mode), with the `-seed-today-goal` and `-seed-today-active` seeds. The iPad CI job runs `testSummaryStates`. README updated.
- Mac VM: `TodayTests`, `LoggingFlowTests` and `SmokeTests` pass on macOS, and `TodayTests` and `LoggingFlowTests` pass on iOS. The changed files build without warnings. PR #141.

### Noteworthy Events
- Code review gate JSON line (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command because it asks for approval before a shell command creates or changes files in the workspace, even inside `/tmp/strikethroo-harness-probe-sA7um0`.\n\nThis is the command I tried:\n\n```\nprintf 'strikethroo-readiness:360fc981-b45e-4614-ab1a-3ec35efaf877\\n' > strikethroo-readiness.txt\n```\n\nTo go ahead, approve that command when Claude Code prompts for it, or allow shell writes in this workspace. Then tell me to retry. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command because it asks for approval before a shell command creates or changes files in the workspace, even inside `/tmp/strikethroo-harness-probe-sA7um0`. This is the command I tried: ``` printf 'strikethroo-readiness:360fc981-b45e-4614-ab1a-3ec35efaf877\\n' > strikethroo-readiness.txt ``` To go ahead, approve that command when Claude Code prompts for it, or allow shell writes in this workspace. Then tell me to retry. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- Independent review (a general-purpose subagent on the branch diff against main):
  - Acted on:
    - Set a Goal and Connect Apple Health now share an iOS row, so both are borderless and one tap can't fire both.
    - "0 kcal over" can no longer appear.
    - The macOS wait in the new test is longer.
  - Ignored:
    - No menu command for Add Food from Today. The plan keeps ⌘N unchanged; this is listed for the user in the PR.
    - The macOS minimum-width screenshot. It's listed as unverified.
    - `today-food` sitting lower on the screen. Existing tests still pass on iOS.
- The first Mac VM run found two test bugs, both fixed:
  - Escape only leaves the Add Food search field, so the test now presses Cancel.
  - The undo check asserted that the entry existed before waiting for it to disappear.
- The user answered the open questions mid-run, all with the recommended defaults. Main was merged in to pick up the final plan.

### Necessary follow-ups
- Plan 29 tags the summary figures and Meals rows for the Today inspector.

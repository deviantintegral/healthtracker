---
id: 69
summary: "Today shows the calorie summary, then today's full, editable log built from the Log's own meal list; the short per-meal Add Food list goes, the calorie goal opens Settings > My Goals (reordered to put Daily Calorie Goal first), and today's empty meals stop showing the live clock"
created: 2026-12-16
---

# Plan: Today Shows Today's Log

## Original Work Order

> Let's pull the log view for today into the today view. That would replace the short meal add food list. Makes it better to quickly see what today is like.

Addition from the user, the same day:

> Tapping your calories goal should let you edit it - take you to settings?

## Plan Clarifications

"User" rows are the user's answers (2026-12-16, relayed by the coordinator). "Coordinator" rows were decided by the coordinator or this plan's agent under the user's instruction to judge further questions; each gives its reasoning so the user can check it.

| Question | Answer |
| --- | --- |
| **User.** What sits above the log on Today? | **The calorie summary only**: Calories Remaining (or Over), Active Energy, and the Calories section (Goal and Food), as today. |
| **User.** What does Today's log hold, and how editable is it? | **Today's full log**: meals with their entries and the same editing as the Log (Add Food to a meal, edit an amount, move, delete, copy and paste, undo, the empty-meal rules). It reuses the Log's views rather than duplicating them, and replaces Today's short per-meal Add Food list. |
| **User.** Does the Log tab change? | **No.** It stays, unchanged, and still edits today and other days. (A10 below is the one deliberate exception, asked for by the coordinator, and it reaches both screens through the shared component.) |
| **User.** Which platforms matter? | iPhone first. Mac and iPad keep working with the Mac rules (menu commands, shortcuts, undo, multiple windows) and the Log's inspector patterns where they apply. |
| **User.** What does tapping the calorie goal do? | **It opens Settings at My Goals, where the goal is edited.** With no goal, it offers to set one. |
| **User (UX review C5).** What order does My Goals use? | **Daily Goal, Weight Goal, Profile**, so the calorie-goal tap lands on the goal. |
| **Coordinator.** Where does tapping the goal land, exactly, and where do the result and Goal History go? | **Settings > My Goals, whose first section is now Daily Calorie Goal.** On iPhone and iPad it is the existing Settings sheet (`SettingsView(initialPane: .myGoals)`, as Set a Goal and the Trends goal card already present it), not a new navigation route. On the Mac it is the Settings window on My Goals, through the existing `SettingsSelection` and `openSettings` (Settings already has ⌘,; no new shortcut). With the goal first, no scroll-to mechanism is needed. The full order is Daily Calorie Goal, Weight Goal, its result (recommendation or projection with Use This Goal), Profile, Goal History: the result belongs to the weight goal, and Goal History, which grows, goes last so it never pushes the weight goal down. The field is not focused automatically. |
| **Coordinator.** How does the goal row behave where rows are selectable (Mac, iPad in regular width)? | **Selecting it still shows the Goal inspector pane, whose Change Goal (or Set a Goal) button opens Settings; on the Mac, double-click or Return on the row opens Settings directly**, as double-click opens a Log row for editing. On iPad a tap selects (the Log's rule: "on iPad a tap selects the row"), and the inspector's button is one tap away. On iPhone, where rows aren't selectable, the whole Goal row is a button. |
| **Coordinator.** "Make sure the goal's source is clear when it comes from the weight goal planner (#269)." | **The calorie goal has one editing control, Daily Calorie Goal, whatever set it: Use This Goal writes the same daily goal.** So landing there is right in both cases, and the recommendation sits directly above it. The store doesn't record which of the two set a goal; showing "from your weight goal" on Today would need a stored source (a schema change) or a guess, so it is deferred to issue #309 rather than guessed. |
| **Coordinator.** Which current Today cards go? | **The Meals section goes** (replaced by the log). **The Weight Goal row goes**: the user said "calorie summary only", and the same progress line shows on Weight and on Trends. Its inspector pane goes with it, and so does the per-meal-type inspector pane (`TodayRow.meal`): a meal's header in the log now selects the Log's meal editor instead. |
| **Coordinator.** Does the Nutrients section go too? | **It stays, below the log, not at the top.** It is the only place on iPhone that shows a day's nutrient totals (the Trends inspector that also shows them exists only where the inspector does), and Siri answers protein questions the user can't otherwise check. Keeping it under the log respects "calorie summary only at the top". If the user wants it gone, it is one section to delete. |
| **Coordinator.** Does Today get the Log's New Meal (+) toolbar button? | **Yes.** It's part of the Log's editing for a day, adds an unsaved meal to today, and Today had no toolbar action of its own. File > New Meal (⌘N) keeps opening it in the Log, unchanged. |
| **Coordinator.** Do Today's figures and rows share one selection with the log's foods and meals? | **Yes: one list, one selection.** A selected figure or summary row shows its existing Today inspector pane; a selected food or meal shows the Log's inspector; several selected items show the count. Cut, Copy, Paste, Log Again, Save as Recipe and Favourites act only on foods and meals, so a selected figure never enables them. |
| **Coordinator.** Do ⌘[ and ⌘] (Previous and Next Day) work on Today? | **No.** Today is always today. Today publishes no `logDay`, so those items stay disabled there, as now. |
| **Coordinator.** Meal reminders and File > New Meal. | **Unchanged: they open in the Log** (`NewItem.section`). Moving them to Today would change the Log's behaviour, which the user asked to keep. |
| **Coordinator (from UX review A10).** Today's empty meals show the live clock as if it were the meal's time ("Dinner · 12:33 PM · 0 kcal"). | **An empty meal that follows the clock (today, no time set) shows only its name, with no "0 kcal".** The coordinator asked for this in the shared component, so it shows on Today and in the Log. Empty meals on other days keep their typical times, and an empty meal with a time set in Edit Meal… keeps it. VoiceOver still says "nothing logged". |
| **Coordinator (from UX review A16, D5).** Today's meal rows don't show what was eaten and aren't tappable. | Superseded: Today now shows the foods, each tappable as in the Log. |
| **Coordinator (from UX review C15).** Once a goal is set, nothing on Today leads back to it. | The goal-row tap above covers it. The Weight Goal row is removed, so it needs none. Weight's Goal Weight header is outside this plan (it isn't Today). |
| **Coordinator (auto-resolved).** Which screen tip shows on Today? | **Today's tip only** ("Your Day at a Glance", on the figures). The Log's tip on New Meal stays in the Log mode, so Today never shows two tips. |
| **Coordinator (auto-resolved).** Does the Trends goal card's Set a Goal change? | No code change: it opens My Goals, which now starts with Daily Calorie Goal. |
| **Coordinator.** Scope boundaries with other plans. | The amount screen (`EntryForm`, `AmountForm`) is plan 68's and isn't touched. Meal order (by time instead of type), a day summary on the Log, and keeping Add Food open are plans 70 and 71: not implemented here, and the shared meal list keeps its order in one place so plan 71 can change it. |
| **Coordinator (plan 79's terms).** What is the calorie goal called on Today? | **"Daily Goal"**, matching My Goals' field; bare "Goal" goes from Today's Calories section and its inspector (identifiers unchanged). |
| **Coordinator (during execution).** Does the UI test map change? | **No.** `HealthTracker/Today/` already reaches the core set, which includes `TodayTests`. Adding `TodayInspectorTests` to the Log's list reorders the capped selection and churns ten expectations in `test-ui-test-selection.sh` for little gain; this PR runs it anyway because its file changed. |
| **Coordinator.** Issue #312 (empty meals' clock time, New Meal drafts). | This plan does A10 (the clock time) only; the PR says `Refs: #312`. |
| **Coordinator.** Backwards compatibility? | Nothing stored or exported changes: no schema, backup, or HealthCore format change. |

## Executive Summary

Today becomes the one screen that shows "what today is like": the big Calories Remaining and Active Energy figures and the Goal and Food rows at the top, then today's meals with every food, editable exactly as in the Log, then the day's nutrient totals. The short Meals list, which showed each meal type's energy and a + button, goes, and so does the Weight Goal row.

The log on Today is the Log's own code, not a copy. The Log screen's view becomes a day-log view with two modes: the Log mode (day navigation, unchanged) and a Today mode that pins the day to today, puts Today's summary rows above the meals and the nutrients below, and shows Today's inspector panes for the summary. Every editing path (sheets on iPhone, the inspector on Mac and iPad, context menus, Cut/Copy/Paste, Log Again, drag on the Mac, undo, empty meals) is the same code in both, so they can't drift apart.

Tapping the calorie goal opens Settings at My Goals through the presentation Today already uses for Set a Goal, and My Goals now starts with Daily Calorie Goal (User, C5). Today's empty meals stop showing the current minute as if it were their time.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Today lists four meal-type rows (energy and a + Add Food button). Seeing what was eaten, or changing it, means switching to the Log. | Today lists today's meals with their foods, with the Log's editing. | The work order. |
| `LogView` holds the day, sheets, selection, clipboard, drag, inspector and focused values, with private row views. | The same view runs in a Log mode and a Today mode; the private row views are shared unchanged. | Reuse, not duplication (User). |
| Today shows a Weight Goal row and a Nutrients section above/below the Meals list. | Weight Goal row removed; Nutrients kept below the log. | "Calorie summary only" at the top (User); nutrients have no other iPhone home (Coordinator). |
| Goal row: plain value with a goal, Set a Goal button without. | iPhone: the whole row opens Settings > My Goals (Set a Goal stays without a goal). Mac: double-click/Return on the row opens it; the inspector's Change Goal still does. | The user's addition. |
| My Goals: Profile, Weight Goal, result, Daily Calorie Goal, Goal History. | Daily Calorie Goal, Weight Goal, result, Profile, Goal History. | Lands on the control that edits the goal (User, C5). |
| Today's empty meals read "Dinner · 12:33 PM · 0 kcal". | They read "Dinner". | UX review A10 (Coordinator). |

### Background

- Plan 22 (Today summary logging) added the per-meal Add Food rows; plan 29 added Today's inspector; plan 14 the empty meals; plans 44 and 45 copy/paste and drag; plan 21 the Log's inspector; plan 60 (settings subscreens) My Goals.
- The Log's views are private to `LogView.swift`. Today's summary rows are tagged with `TodayRow` for a single-selection list; the Log uses a `Set<LogSelection>`. One `List` needs one selection type, which drives the selection design below.
- `DaySummarySections` is shared with the Trends inspector's day details, which must keep showing the Calories and Nutrients sections.
- Known iOS limits that carry over unchanged: no drag inside a `List` on iOS 27 (issue #192), focused values must use stored bindings (#194, #244), toolbar sheets need `.observes(...)` (#34).

## Architectural Approach

```mermaid
flowchart TD
    SV[SectionView] -->|today| TV[TodayView: thin wrapper]
    SV -->|log| LV[LogView mode: .log]
    TV --> LVT[LogView mode: .today]
    LVT --> DML[DayMealsList: shared list]
    LV --> DML
    DML --> L[leading: Today summary rows]
    DML --> M[Meal sections: shared, unchanged]
    DML --> T[trailing: Today nutrients]
    LVT --> I{selection}
    I -->|summary row| TI[TodayInspector panes]
    I -->|food or meal| LI[Log inspector]
    L -->|goal tapped| S[Settings > My Goals: Daily Calorie Goal first]
```

### Day log with two modes

**Objective**: one implementation of a day's editable log, used by the Log and by Today.

`LogView` gains a mode: the Log mode is exactly today's behaviour; the Today mode fixes the day to the day it was built for (`SectionView` already rebuilds Today at midnight), shows no day bar, uses Today's title (large on iPhone), publishes no `logDay`, ignores `newItem` (File menu and reminder requests still go to the Log), and shows Log Again's "elsewhere" banner never (it only shows off today anyway). Everything else — sheets, inspector editing, context menus, Cut/Copy/Paste and their menu commands, Food menu actions, Favourites, drag on the Mac, undo through `ModelContext.edit(undoManager:_:)`, empty meals — is the same code path. `TodayView` stays as a small wrapper so `SectionView` and the folder layout read naturally. The meal order stays in `DayMealsList`'s one sort, for plan 71.

The shared meal list takes optional leading and trailing content, which only the Today mode supplies.

### One selection for summary and log

**Objective**: summary rows and log rows selectable in the same list where the inspector is available.

`LogSelection` gains a case for a Today summary row (`TodayRow`). The summary views tag their rows with it. The inspector shows Today's pane for a single selected summary row, the Log's editors for a single food or meal, the count for several, and in the Today mode an empty-state hint that covers both. Actions that act on foods or meals ignore summary rows. The figures' tap-to-select sets the selection to that one row. Where the inspector isn't available (iPhone, compact iPad) nothing is selectable, as now.

`TodayRow` loses `.meal` and `.weightGoal`, and `TodayInspector` loses their panes and its weight-goal inputs. Today no longer loads `WeightGoalStatus` or the 28-day queries that only fed the weight goal row.

### Summary sections

**Objective**: Today's top is the calorie summary; nutrients sit below the log; Trends keeps its sections.

`DaySummarySections` splits into a Calories section and a Nutrients section (each tagged through a caller-given mapping from `TodayRow`, so Today tags `LogSelection` and Trends keeps `TodayRow`). The Weight Goal section is deleted (no caller left). Trends' inspector keeps composing Calories then Nutrients. Today composes figures, Calories, the meals, then Nutrients. Accessibility identifiers stay (`today-remaining`, `today-food`, `today-row-goal`, `today-nutrient-…`) so existing tests and screenshots keep their anchors.

### Goal opens Settings

**Objective**: tapping the calorie goal edits it.

On iPhone the Goal row with a goal is a full-width button (label "Goal", value the goal, a chevron, button trait, VoiceOver hint "Opens My Goals in Settings."); without a goal the row keeps its Set a Goal button. Both open Settings on My Goals. Where rows are selectable, the row stays selectable for the inspector; on the Mac the list's primary action (double-click, Return) on the Goal row opens Settings, and the inspector's Change Goal / Set a Goal (and the Calories Remaining pane's Set a Goal) land at the same place. No new shortcut.

`MyGoalsSettingsView` reorders its sections to Daily Calorie Goal, Weight Goal, result, Profile, Goal History; Goal History moves out of `GoalSettingsSection` into its own section view so it can go last. The sections' behaviour (saving, warnings, the shared weight-goal status) is unchanged.

### Empty meals that follow the clock

**Objective**: an empty meal never shows a time it doesn't have.

In the shared empty-meal header, a meal that follows the clock shows its type name only and no energy; its VoiceOver label is "Dinner, nothing logged". Other empty meals are unchanged. The time a saved meal gets is unchanged (`EmptyMeal.time()`).

### UI tests and test selection

**Objective**: Today's tests cover the new screen; PRs touching Today run them.

- `TodayTests`: log from Today through a meal's Add Food (empty Dinner and the logged Lunch), check the foods show under their meals, edit an amount and delete on iPhone, and check the goal row opens My Goals with the Daily Goal field on screen (with and without a goal). Replace the meal-type-row helpers. Evidence tests take screenshots of the new Today (light, dark, larger text, no goal).
- `TodayInspectorTests`: summary rows still explain themselves with the log in the same list; selecting a food on Today shows the Log's amount editor.
- `WeightGoalTests`: drop the Today Weight Goal row checks (Weight and Trends still cover the progress line), and update the My Goals order assertion to the new order.
- `EmptyMealsTests`: today's empty meals show no time.
- `ui-test-selection.sh`: unchanged (see Clarifications); `--check` stays clean.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **One List with summary rows and log rows on the Mac/iPad**: the figures' `ViewThatFits` and tap-to-select inside a multi-selection list may behave differently from Today's single-selection list.
    - **Mitigation**: keep the figures' existing tap handling (it sets the selection directly) and verify with `TodayInspectorTests` on the Mac VM and iPad.
- **Focused values from two screens**: Today and Log both publish `logPasteboard` and `logSelectionActions`; only the shown section is in the hierarchy, so only one publishes per window.
    - **Mitigation**: same code path; `InspectorTests` and the Mac menu checks cover it.
- **Large refactor of `LogView.swift`** while the Log must not change.
    - **Mitigation**: the Log mode keeps every modifier in its current order; the full `$log` UI classes run on the PR.
- **My Goals reorder**: the Daily Goal warnings read the weight-goal status the Weight Goal section loads, now from a section below it.
    - **Mitigation**: the status is shared `@State` in `MyGoalsSettingsView`, independent of order; `WeightGoalTests` covers the warnings.
</details>

<details>
<summary>Implementation Risks</summary>

- **Plan 68 edits `EntryForm`/`AmountForm` at the same time.**
    - **Mitigation**: this plan doesn't touch them.
- **Tests that rely on Today's old Meals rows** (`today-add-…`, `today-meal-…`) or the Weight Goal row.
    - **Mitigation**: grep and update every reference.
</details>

## Success Criteria

### Primary Success Criteria

1. On iPhone, Today shows the calorie figures and Calories section, then today's meals with their foods (empty meals included), then Nutrients; Add Food, Edit Amount, Edit Meal, Delete, Copy/Cut/Paste and Log Again work there through the Log's code, with undo.
2. The Log tab behaves as before (its UI test classes pass unchanged apart from the empty-meal header).
3. On the Mac and iPad, Today's rows and the log's rows select into the inspector; Edit > Cut/Copy/Paste, the Food menu and undo work on Today's foods; several windows each keep their own selection.
4. Tapping the goal (or Set a Goal) opens Settings > My Goals with Daily Calorie Goal as its first section, on iPhone and the Mac.
5. Today's empty meals show their name only; CI is green, warning-free, with screenshots of the new Today on iPhone, iPad and the Mac (light, dark, larger text, no goal).

## Self Validation

1. `cd Packages/HealthCore && swift test` passes.
2. `scripts/mac-vm/run.sh packages` and `build` pass with no warnings.
3. `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass; read the Today screenshots from the run's attachments and check: summary at the top, foods under their meals, Nutrients at the bottom, no Weight Goal row, empty meals with no time.
4. Run `TodayTests` and `TodayInspectorTests` on the iPad job (or via CI with the `ui-evidence` label) and check the inspector shows Today's panes for figures and the Log's editors for foods.
5. Check the goal-tap test's screenshot shows My Goals with Daily Calorie Goal first.
6. `.github/scripts/ui-test-selection.sh --check` reports no unmapped folder.

## Documentation

- README: the Today paragraphs (sections overview and Today inspector, empty meals' "current minute", "Where it shows" for the weight goal, the Today/goal paragraph under Calories, the goal row opening My Goals, My Goals' new order).
- CLAUDE.md: one line under the empty-meals convention that Today shows today's log through `LogView`'s Today mode, so the Log's editing code isn't duplicated.
- `docs/ui-text.md`: the My Goals entry gives the new order; the Weight Goal entry no longer mentions a Today row.

## Resource Requirements

### Development Skills

SwiftUI lists with selection, focused values and inspectors on iOS and macOS; XCUITest.

### Technical Infrastructure

Mac VMs (`scripts/mac-vm/run.sh`) and GitHub Actions; no new dependencies.

## Notes

- Deferred to issue #309: recording whether the calorie goal came from the weight goal's Use This Goal, so Today could say so.
- Not in scope (plans 70, 71): meal order by time, Log day summary, Add Food staying open, one-tap logging.
- 2026-12-16 (refinement): folded in UX review C5 (User: My Goals reordered, Daily Goal first), which replaced the planned scroll-to-Daily-Goal mechanism; recorded C15 and D5 as covered; added the screen-tip and Trends goal-card decisions.

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Split summary sections] --> 002[Task 002: Today mode of the day log]
    002 --> 003[Task 003: Goal opens My Goals]
    003 --> 004[Task 004: UI tests and map]
    003 --> 005[Task 005: Docs]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Summary sections
**Parallel Tasks:**
- ✔️ Task 001: Split the day summary sections and trim Today's inspector

### ✅ Phase 2: Today mode
**Parallel Tasks:**
- ✔️ Task 002: Run the Log's day view in a Today mode (depends on: 001)

### ✅ Phase 3: Goal
**Parallel Tasks:**
- ✔️ Task 003: Goal row opens My Goals; Daily Calorie Goal first (depends on: 002)

### ✅ Phase 4: Tests and docs
**Parallel Tasks:**
- ✔️ Task 004: Update Today's UI tests and the test selection map (depends on: 003)
- ✔️ Task 005: Update README, CLAUDE.md and the UI text glossary (depends on: 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-16

### Results
Today runs `LogView` in a new Today mode: calorie summary (figures and the Calories section, with "Daily Goal"), today's meals with the Log's editing, then Nutrients. Summary rows join the Log's selection (`LogSelection.summary`) and select into Today's inspector panes. `DaySummarySections` split into `DayCaloriesSection` and `DayNutrientsSection`; the Weight Goal row, the meal-type rows and panes, HealthCore's `MealTypeEnergy` and the now-unused meal-type filter on `NutrientBreakdown` were removed. The Daily Goal row opens Settings > My Goals (iPhone row button, Mac double-click/Return, inspector's Change Goal). My Goals is reordered: Daily Calorie Goal, Weight Goal, result, Profile, Goal History (own section). Today's empty meals show only their name (A10). Tests: TodayTests, TodayInspectorTests, WeightGoalTests, SettingsTests, EmptyMealsTests updated; docs updated.

Verification: HealthCore `swift test` (440 tests) passed; Mac VM `packages`, `build` (no warnings), `ios --changed` (all passed) and `macos --changed` (two failures, fixed, then TodayTests, TodayInspectorTests and InspectorTests rerun and passed).

### Noteworthy Events
- Tasks were executed directly by the plan agent rather than by sub-agents: tasks 1 to 3 all edit `LogView.swift` and `TodayView.swift`, so parallel workers would have conflicted.
- The macOS run found a latent crash shared with the Log: selecting a just-logged food and undoing its insertion read `meal` from a model with no data (`LogView.selectedEntries`). Fixed by fetching selected entries (`FoodEntry.withID`), in both places that resolve selected entries.
- The macOS run also showed the Mac list lays out only rows near the screen, so the inspector test now goes top to bottom.
- Adding `TodayInspectorTests` to the Log's map list was tried and reverted: it reorders the capped selection and breaks ten expectations in `test-ui-test-selection.sh`.
- Code review gate (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}` (detail shortened where marked; the reviewer was blocked from writing its readiness file, as the shared brief expects).
- Independent review (fresh general-purpose agent on `git diff origin/main...HEAD`): found two My Goals hints pointing the wrong way after the reorder ("Profile above", "Daily Goal below") and a stale README sentence: fixed. Its nit (dead `mealType` parameter on `NutrientBreakdown.compute` and `DaySummary.breakdown`): fixed in cleanup. No correctness bugs found in the Log mode or `LogSelection.summary` handling.

### Necessary follow-ups
- Issue #309: show when the calorie goal came from the weight goal's Use This Goal (needs a stored source).
- Issue #312 (plan 71): New Meal draft problems; A10 is done here.

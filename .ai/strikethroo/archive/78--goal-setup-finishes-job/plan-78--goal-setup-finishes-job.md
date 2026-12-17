---
id: 78
summary: "The welcome finishes goal setup: it asks for (or reads) the current weight and logs it, takes the profile, shows the recommendation and sets the daily goal, with a step count, a trailing Skip Setup and Show Tips on the last page; goal warnings explain themselves and offer a gentler target date; birth date and target date save only once picked; the keypad's Done never covers the field"
created: 2026-12-16
---

# Plan: Goal Setup That Finishes the Job

## Original Work Order

> Write Strikethroo plan 78, "Goal setup that finishes the job", from findings C3, C6, C11, C16, C23 (findings-C-progress.md) and D12, D13 (findings-D-crosscutting.md). User decision: the welcome asks for current weight (or reads Apple Health), saves a weight entry, shows the recommendation and sets the calorie goal (record as User). Coordinator: warnings offer a gentler date (never block); birth date isn't saved as a made-up default; keyboard Done doesn't cover the field; welcome shows progress ("2 of 3"). Plan 69 (another branch) reorders My Goals to Daily Goal, Weight Goal, Profile — depend on it, don't redo it. Writes only through WeightGoal.set/clear, UserProfile.update, CalorieGoal.set, WeightEntry.log.

The findings, from the 2026-12-16 UX review (screenshots on iPhone, read against the code at `a40ac8c`):

- **C3 (High).** A new user types a goal weight in the welcome, taps Done, and gets nothing: no recommendation, no calorie goal, though the page says "Set a goal weight to get a recommended daily goal". `WelcomeView.swift:200-208` shows only `WeightGoalSettingsSection` and `ProfileSettingsSection`: no current weight, no `WeightGoalResultSection`, no Daily Goal.
- **C6 (Med) / D13 (Med).** While typing a Daily Goal, the keypad's Done button covers the number being typed (`NumberField.swift:44-52`, its `.keyboard` toolbar). Both reviewers flagged that the screenshots may be mid-animation.
- **C11 (Med).** Warnings state a fact and stop ("This is below 1,200 kcal a day."); two orange triangles read as a telling-off; the recommendation can itself be under the floor with Use This Goal still offered (`WeightGoalSettingsSection.swift:229-253`, `WeightGoalResultSection.swift:45-48`).
- **C16 (Low–Med).** Turning on Birth Date saves "30 years ago today" at once, which feeds the maintenance estimate; the row under each toggle is just "Date", twice on one screen (`ProfileSettingsSection.swift:48-51`, `:174-183`).
- **C23 (Low).** The welcome gives no sense of length, Skip Setup sits beside Back and squeezes the title, and the first choice asked is a Show Tips switch (`WelcomeView.swift:40-45`, `:87-91`).
- **D12 (Med).** The welcome's goal step says two different things (the top line and the Weight Goal footer disagree on whether a target date is needed), and Done is the only button even when nothing was entered.

## Plan Clarifications

The user delegated questions to the coordinator. **User** rows are the user's own decisions (live, 2026-12-16); **Coordinator** rows were decided by the coordinator or while writing this plan, with the reasoning given, so the user can check them.

| Question | Answer |
| --- | --- |
| **User (C3).** What does the welcome's goal step do? | **It finishes the job.** It asks for the current weight, or reads it from Apple Health, and saves it as a weight entry; it shows the recommendation; and it sets the daily calorie goal. |
| **Coordinator (C11).** What do warnings do? | **They say why and what helps, and when a later target date would clear them, they offer it.** They never block saving or Use This Goal. |
| **Coordinator (C16).** How does Birth Date behave? | **It is never saved as a made-up default.** It saves only once the user picks a date. Target Date follows the same pattern. |
| **Coordinator (C6, D13).** The keyboard Done button? | **It must not cover the field being typed.** Reproduce first (both findings may be mid-animation captures); fix only if a test shows the overlap. |
| **Coordinator (C23).** Does the welcome show progress? | **Yes: "Step 2 of 3".** Skip Setup moves to the trailing side; Show Tips moves to the last page. |
| **Coordinator.** Does this plan reorder My Goals? | **No. Plan 69 does** (Daily Calorie Goal, Weight Goal, result, Profile, Goal History, with Goal History split out of `GoalSettingsSection`). This plan depends on plan 69 and starts from its order. |
| **Coordinator.** Which store writes may the welcome and My Goals make? | Only `WeightGoal.set`/`clear`, `UserProfile.update`, `CalorieGoal.set` and `WeightEntry.log`, each inside `ModelContext.edit(undoManager:_:)`. Correcting the weight the welcome itself logged uses that entry's existing `update(kilograms:)` (the synced-record helper CLAUDE.md requires for edits), so it never adds a second entry. |
| **Coordinator.** One goal page or two? | **Two: "Profile" then "Weight Goal".** The recommendation needs a current weight and, with no logged history, a birth date and height (`MaintenanceEstimator` lists them as missing). On one page the result would sit below about twelve rows, off screen on iPhone, and would first show "Add your birth date and height in Profile above" while the user is still filling them in. Split, the Weight Goal page opens with everything the planner needs already saved, so the result appears directly under the goal fields. Steps become intro, Apple Health (iPhone and iPad, when not connected), Units, Profile, Weight Goal. Page title "Profile" follows the glossary (`docs/ui-text.md` lists "About You" as a term to avoid). |
| **Coordinator.** Where does the current weight come from, and when is a weight entry saved? | The Current Weight field is prefilled with the latest stored weigh-in, with its date and source below it ("From Apple Health, Dec 15" or "Logged Dec 15"). Connecting Apple Health on the previous page already imports weights (`HealthSyncCoordinator.connect()` runs a sync before the welcome moves on), so "reads Apple Health" needs no new HealthKit code. A weight entry is logged only when the user types a value that differs from the prefill; typing again on the same visit corrects the entry this page logged. A Health-origin weight is never edited (CLAUDE.md: read-only). The decision (nothing, log, or correct) is a small HealthCore rule, tested on Linux. |
| **Coordinator.** What if the user sets a goal weight with no target date? | The planner then needs a daily goal to project from (`.noCalorieGoal`), so the Weight Goal page also shows the Daily Goal field (`GoalSettingsSection`, without Goal History) under the result, as C3's fallback suggests. With a target date, the result shows the recommendation and Use This Goal, which writes the same daily goal. `.noCalorieGoal`'s text loses its "below", which is wrong once plan 69 puts Daily Goal above the result. |
| **Coordinator (D12).** What does the last page's button say? | **"Done" once anything was entered in the welcome's goal pages, otherwise "Skip".** The rule (entered or not) is in `OnboardingRules`. The contradictory top line goes; the page keeps one line: "Optional. You can change these later in Settings > My Goals." |
| **Coordinator (C23).** Which pages does the step count cover, and where is it shown? | The setup pages after the intro: "Step 1 of 3" to "Step 3 of 3" on the Mac and on iPhone with Health connected, "of 4" when the Apple Health page is listed. The intro has no count. It is shown under the navigation title as a subtitle on iPhone and iPad and as a caption in the page's button bar on the Mac, and is read by VoiceOver with the title. The count comes from `OnboardingRules` (frozen with the steps, as `frozenSteps` already is). |
| **Coordinator (C23).** Where do Skip Setup and Show Tips go? | Skip Setup moves to the trailing toolbar side on iPhone and iPad (Back stays leading), and keeps the Escape key on the Mac (`.cancellationAction` there). Show Tips moves from the intro to the bottom of the last page. Skipping early leaves tips on, the current default. Plan 80 (C18, D6) adds a tips control in Settings and changes tips themselves; this plan only moves the toggle and leaves its removal, if ever, to plan 80. |
| **Coordinator (C11).** What exactly is "a gentler date", and where is it offered? | The earliest target day, after the current one and within two years, whose recommendation carries no warning (`CalorieGoalWarning.warnings` returns none), worked out in HealthCore's `WeightGoalPlanner` and carried on the recommendation. The result section offers it as a button, "Change Target Date to May 30", with the line "By May 30 this would be 1,450 kcal a day." Tapping it changes only the target date (`WeightGoal.set` with the same goal weight, one undoable edit named "Set Weight Goal"); the user still chooses Use This Goal. When no date within two years clears the warning (maintenance itself is under the floor), no date is offered and the explanation stays. A typed Daily Goal's warnings (the projection case) get the reworded explanation but no date, since a daily goal has no target date to move. |
| **Coordinator (C11).** How do the warnings look? | One calm row per goal instead of one orange triangle per warning: an `info.circle` symbol in the secondary style, with every applicable warning as a sentence that says why ("Below 1,200 kcal a day is lower than usually advised without medical support.", "This would lose about 1.1 kg a week, more than 1% of your weight."), followed by what helps when it applies ("A later target date raises it."). Wording is checked against `docs/ui-text.md` and added to its glossary. The icon and text never rely on colour alone. |
| **Coordinator (C16).** What replaces the toggles? | One optional row each: "Birth Date" with an Add button, and "Target Date" with an Add button. Add opens a picker (a sheet with a wheel date picker and Cancel/Done on iPhone and iPad; a popover with a date field and Done on the Mac) that saves only on Done. A set date shows as the row's value; tapping it reopens the picker with the saved date, and the picker has a Remove Birth Date / Remove Target Date button. The picker starts at a neutral date (30 years ago for birth date, 90 days out for target date) but nothing is written until Done. Every save and removal is one undoable edit through `UserProfile.update` or `WeightGoal.set`, named as today ("Update Profile", "Set Weight Goal"). |
| **Coordinator (C6, D13).** How is the keyboard overlap checked and fixed? | First a gate assertion on iPhone: focus the last `NumberField` in My Goals and in the welcome's Weight Goal page and check that the field's frame and the keyboard Done button's frame don't intersect. If it fails, fix in one place for every form: preferred, scroll the focused row clear by giving forms that host number fields a bottom content margin while a field is focused; else move Done to the navigation bar while a field is focused. If the assertion passes on the simulator, keep it as a regression check and record C6/D13 as not reproduced. |
| **Coordinator.** Does any of this need a schema, backup or undo-coverage change? | No. No new stored property; every write goes through existing helpers. The welcome's state stays device-local in `UserDefaults`. |
| **Coordinator.** Backwards compatibility? | None needed beyond the usual rules: no stored data changes. Existing birth dates and target dates show as set; `OnboardingSettings` gains no field. |
| **Coordinator.** Mac rules? | The welcome is a sheet on one window, as now. The new pickers' Done is the default action (Return) and Cancel is Escape. All writes are undoable with names. No new menu command: these are settings fields and welcome pages, which have none today (Help > Show Welcome and Tips Again already reaches the welcome). |
| **Coordinator (refinement).** What counts as "entered anything" for Skip/Done, without threading callbacks through every section? | `WelcomeView` takes a snapshot when the goal pages are first shown (profile, latest weigh-in, weight goal, today's daily goal) and compares the live queries with it. Done when a weight goal or today's daily goal exists, or the profile or latest weigh-in differs from the snapshot; else Skip. `OnboardingRules.finishTitle` takes those booleans. A rerun (Show Welcome and Tips Again) with goals already set reads Done, which is accurate: nothing will be skipped. |
| **Coordinator (refinement).** What is the undo name for the welcome's weight? | "Log Weight", the wording triage D10 settles for the Weight screen (plan 77). If plan 77 hasn't merged when this is implemented, use "Log Weight" anyway; plan 77 aligns the rest. |
| **Auto-resolved (refinement).** Will the Health weights be there when the Profile page opens? | Yes when the user connects on the previous page: `HealthSyncCoordinator.connect()` awaits `syncNow()`, and the welcome advances only after `connect()` returns (`WelcomeView.connectHealth`). When Health was already connected, the page is skipped and weights were imported earlier. When the user declines, the field is empty and they type a weight. |
| **Auto-resolved (refinement).** Where does the date-row view live? | `HealthTracker/Settings/` (mapped to the core gate set), not `HealthTracker/Shared/`, which is a shared path that runs every gate test. |
| **Verified against code.** Are all seven findings real? | C3, C11, C16, C23 and D12 are confirmed in the code cited above. C6 and D13 are unconfirmed (screenshots only), hence the reproduce-first approach. None is dropped. |

## Executive Summary

The welcome's last step promises a recommended daily goal and never delivers one: it has no current weight, no result and no daily goal, so a new user types a goal weight, taps Done and lands on Today with nothing set. This plan makes the step finish the job, as the user decided: a Profile page asks for (or shows from Apple Health) the current weight and logs it, along with birth date, sex and height; then a Weight Goal page takes the goal weight and target date and shows the result right under them, with Use This Goal setting the daily calorie goal (or a plain Daily Goal field when there's no target date). The welcome also shows how long it is ("Step 2 of 3"), moves Skip Setup off the title, asks about tips last, and labels its last button Skip until something is entered.

Goal warnings stop scolding and start helping. Each goal gets one calm row that says why a number is a concern and what helps, and when the recommendation trips a warning, the app works out the earliest target date that wouldn't and offers it as one tap. Birth date and target date stop saving made-up defaults: each is an optional row that saves only once a date is picked. The keypad's Done button gets a regression test, and a fix if the overlap is real.

The rules stay in HealthCore (the gentler date in `WeightGoalPlanner`, step counts and button labels in `OnboardingRules`, the log-or-correct choice for the welcome's weight), tested on Linux. Every write goes through the existing HealthStore helpers inside an undoable edit, so there's no schema or backup change. The plan builds on plan 69's My Goals order and doesn't touch it.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The welcome's Weight Goal page has goal weight, target date and profile; no current weight, result or daily goal (C3). | A Profile page (Current Weight, Birth Date, Sex, Height) then a Weight Goal page (goal weight, target date, result with Use This Goal, Daily Goal). | The page promises a recommendation; this delivers it (User). |
| No way to enter a weight in the welcome. | Current Weight, prefilled from the latest weigh-in (Apple Health's after connecting); a changed value is logged with `WeightEntry.log`, and corrected in place on the same visit. | The trend weight is the number every later screen needs (User). |
| Top line and footer disagree about target dates; last button is always Done (D12). | One line: "Optional. You can change these later in Settings > My Goals."; Skip until something is entered, then Done. | One message, and a button that says what it does. |
| No sense of length; Skip Setup beside Back; Show Tips is the first question (C23). | "Step N of M" on each setup page; Skip Setup trailing; Show Tips on the last page. | Users know how much is left and start with the app, not a tips switch. |
| One orange triangle per warning, stating a fact (C11). | One calm row: why it's a concern, what helps; a gentler target date offered as one tap when it exists. | Informs and helps instead of scolding; never blocks. |
| Turning on Birth Date saves "30 years ago today" (C16); rows say "Date". | "Birth Date" and "Target Date" rows with Add; saved only on Done in the picker; Remove inside the picker. | A made-up birth date silently skews maintenance. |
| The keypad's Done may cover the typed number (C6, D13). | A gate assertion proves it doesn't; fixed in one place if it does. | Users must see what they type. |
| My Goals order (plan 69 changes it). | Unchanged by this plan. | Plan 69 owns it. |

### Background

- Plan 59 built weight goals (`WeightGoalPlanner`, `MaintenanceEstimator`, `CalorieGoalWarning`, `WeightGoalStatus`). Plan 60 split Settings into panes with My Goals. Plan 62 added the welcome and tips, reusing Settings sections on the welcome's pages. Plan 69 (in progress on another branch) reorders My Goals to Daily Calorie Goal, Weight Goal, result, Profile, Goal History and moves Goal History into its own section view; this plan reuses that split for the welcome's Daily Goal (no history on the welcome).
- `WeightGoalSettingsSection` is the only loader of `WeightGoalStatus` (debounced 300 ms after a change). The welcome's Weight Goal page already hosts it; the Profile page logs the weight before the Weight Goal page loads, so the status starts from a trend.
- `WeightGoal.set(goalKilograms:trendKilograms:targetDay:)` records the start weight from the trend; `WeightGoalStatus` has a start fallback for a goal set before any trend.
- The planner rounds recommendations to 10 kcal, so the gentler date is verified with `CalorieGoalWarning.warnings` on the rounded value, day by day, rather than solved in closed form alone.
- Related plans: 69 (My Goals order; dependency), 77 (weight progress; its D10 settles "Log Weight" wording, which this plan's undo name follows), 80 (first run and tips: C18, D6; touches the welcome's tips and Today nudges, not its goal pages), 81 (larger text pass over all screens, including these).

## Architectural Approach

```mermaid
flowchart LR
    I[Intro] --> H[Apple Health<br/>iPhone/iPad, if not connected]
    H --> U[Units]
    I --> U
    U --> P[Profile<br/>Current Weight · Birth Date · Sex · Height]
    P --> G[Weight Goal<br/>Goal Weight · Target Date<br/>Result + Use This Goal + gentler date<br/>Daily Goal · Show Tips]
    G --> T[Today]
    subgraph HealthCore
      OR[OnboardingRules<br/>steps · progress · finish label · weight action]
      WP[WeightGoalPlanner<br/>gentler target day]
    end
    subgraph HealthStore writes
      W1[WeightEntry.log / entry.update]
      W2[UserProfile.update]
      W3[WeightGoal.set / clear]
      W4[CalorieGoal.set]
    end
    P --> W1 & W2
    G --> W3 & W4
```

### HealthCore rules
**Objective**: keep every decision on Linux-tested code.

- `WelcomeStep` gains `profile` between `units` and `weightGoal`; `OnboardingRules.steps` lists it. `OnboardingRules.progress(of:in:)` returns the page's number and the count of setup pages (nil for the intro). `OnboardingRules.finishTitle(enteredAnything:)` picks Skip or Done; what counts as entered is in the Clarifications (refinement row).
- `OnboardingRules.currentWeightAction(typed:prefilled:loggedThisVisit:)` returns nothing, log, or correct: nothing when the typed value is empty, not above zero, or equal to the prefill (as displayed); correct when this visit already logged an entry; else log.
- `WeightGoalPlan.Recommendation` gains an optional gentler target (`day`, `recommendedKilocalories`), set only when the recommendation has warnings: the earliest day after the target, up to `GoalConstants.projectionCapYears`, whose rounded recommendation has no warnings. Nil when none exists. `WeightGoalText` or the app formats it; the planner only computes it.
- Tests: step lists with and without Health, progress numbers, the finish title, every weight action case, gentler dates for the floor, the pace limit, both, a male floor, gaining weight, and the "no date clears it" case.

### Welcome pages
**Objective**: the welcome ends with a weight, a goal and a daily goal set.

- Profile page: a Current Weight section (new view in `HealthTracker/Onboarding/`, a `NumberField` in the body weight unit, with the latest weigh-in's date and source under it), then `ProfileSettingsSection`. It saves on focus loss, Return and leaving the page, like the other fields, through `WeightEntry.log` or the logged entry's `update(kilograms:)` inside `edit(undoManager:)` named "Log Weight".
- Weight Goal page: the one-line note, `WeightGoalSettingsSection`, `WeightGoalResultSection`, the Daily Goal (plan 69's history-less `GoalSettingsSection`), and Show Tips with its footnote at the bottom. The result's `.noCalorieGoal` text says "below" correctly in both My Goals (plan 69 puts Daily Goal above) and the welcome; it is reworded to name the field without a direction ("Set a Daily Goal to see when you would reach this goal, or add a target date to get a recommended daily goal.").
- Chrome: step count as described in Clarifications; Skip Setup trailing on iOS, Escape on the Mac; the last button is Skip or Done from `OnboardingRules`. The intro loses the Show Tips toggle (the binding to `RootView` is unchanged, so `finishWelcome(showTips:)` still gets the final value).

### Warnings and the gentler date
**Objective**: warnings explain and help, never block.

- `CalorieGoalWarningRow` becomes one row for a list of warnings: `info.circle`, secondary style, each warning as a "why" sentence, then "A later target date raises it." / "…slows it." when a gentler date exists. Used by the result section and the Daily Goal field (which keeps no "what helps" line, since a typed goal has no date).
- `WeightGoalResultSection` shows the gentler target under the recommendation: "By May 30 this would be 1,450 kcal a day." and a Change Target Date to May 30 button that calls `WeightGoal.set` with the saved goal weight and the new day. Use This Goal stays enabled whatever the warnings.

### Optional date rows
**Objective**: no made-up dates in the store.

- A small reusable optional-date row view (`HealthTracker/Settings/OptionalDateRow.swift`), used for Birth Date (range up to today) in `ProfileSettingsSection` and Target Date (from tomorrow, keeping a past saved date selectable, as now) in `WeightGoalSettingsSection`. It holds no stored value of its own: the picker's draft date lives in view state and is written only on Done. Removing the toggles removes `defaultBirthDate` and the toggle-driven `hasDate`/save path.

### Keyboard Done
**Objective**: the typed number stays visible.

- Add the frame assertion to `SettingsTests` (My Goals, last number field) and `WelcomeTests` (Weight Goal page). If it fails, fix once (see Clarifications) so every form with a `NumberField` benefits; `NumberField`'s Done stays the only keyboard button.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Status not loaded when the goal page opens**: the weight logged on the Profile page might not be in the status yet.
    - **Mitigation**: the Profile page saves on disappear; the Weight Goal section loads the status on appear without the debounce (it already skips the sleep when `status` is nil). `WeightGoalStatus`'s start fallback covers a goal saved first.
- **Gentler date edge cases**: rounding to 10 kcal or a maintenance at or under the floor.
    - **Mitigation**: verify each candidate day with `CalorieGoalWarning.warnings` on the rounded value; return nil when maintenance itself trips the floor; Linux tests for each.
- **Keyboard fix side effects**: a bottom margin or moved Done could change other forms.
    - **Mitigation**: reproduce first; one shared change; the existing number-field tests (`AmountTests`, `RecipeTests`, `WeightGoalTests`) and gate runs cover the other forms.
</details>

<details>
<summary>Implementation Risks</summary>

- **Conflicts with plan 69**: both touch `MyGoalsSettingsView`, `GoalSettingsSection` and `WeightGoalTests`.
    - **Mitigation**: start after plan 69 merges and rebase on it; this plan doesn't change section order.
- **Conflicts with plan 80**: both touch the welcome's tips.
    - **Mitigation**: this plan only moves the toggle; plan 80 owns tips behaviour and the Settings control. Whichever lands second rebases.
- **Welcome length**: one more page.
    - **Mitigation**: the step count shows the length; Skip Setup and Skip leave at any point; each page fits an iPhone screen at default text size.
</details>

<details>
<summary>Quality Risks</summary>

- **Wording drifts from the glossary**.
    - **Mitigation**: add the warning sentences, "Change Target Date to …", "Step N of M", "Remove Birth Date/Target Date" and the welcome's Profile page to `docs/ui-text.md` in the same PR.
</details>

## Success Criteria

### Primary Success Criteria
1. A new user on iPhone who enters a current weight, birth date, height, goal weight and target date in the welcome sees the recommendation on the Weight Goal page, taps Use This Goal, and finishes with one weight entry, that weight goal, that profile and that daily goal stored (gate test, iPhone and Mac).
2. With Apple Health weights already imported, the Current Weight field shows the latest one with its source and date, and leaving it unchanged logs no entry; changing it twice logs exactly one app entry.
3. Each setup page shows "Step N of M" with the right total for the device; Skip Setup is on the trailing side on iPhone; the last button reads Skip until something is entered and Done after; Show Tips is on the last page and still decides tips.
4. A recommendation under the floor or over the pace limit shows one explanatory row and, when one exists, "Change Target Date to …", which changes only the target date in one undoable step, after which the warning row is gone. Use This Goal is never disabled by a warning.
5. Adding a birth date or target date writes nothing until Done; Cancel writes nothing; Remove clears it; each is undoable on the Mac with its name.
6. The keyboard Done button doesn't intersect the focused field in My Goals or the welcome (gate assertion on iPhone).
7. `swift test` in `Packages/HealthCore` passes with the new rules' tests; CI is green with no build warnings.
8. Screenshots (iPhone light, dark, larger text; Mac) of the welcome's Profile and Weight Goal pages (empty, filled with a recommendation, with a warning and gentler date, without a target date showing the Daily Goal), My Goals' new warning row and optional date rows, the date picker sheet and Mac popover, plus a video of the full welcome flow, are in the PR, and every changed screen meets the Demo Readiness checklist.

## Self Validation

1. Run `swift test` in `Packages/HealthCore`; confirm the new `OnboardingRules` and `WeightGoalPlanner` tests ran and passed.
2. Run `scripts/mac-vm/run.sh packages`, `build`, `ios --changed` and `macos --changed` (exit 75 means no VM: mark the PR ready and rely on CI).
3. In the `ui-media` artifact, open the welcome flow video and confirm, frame by frame, the step counts, the prefilled or typed current weight, the recommendation appearing under the goal fields, Use This Goal, and Today showing the daily goal afterwards.
4. Open the screenshots of the warning state and confirm one calm row with the "why" text and the Change Target Date button; open the one after tapping it and confirm the new target date and no warning row.
5. Open the date-picker screenshots and confirm the rows read "Birth Date" and "Target Date" (never "Date") and that the "before Done" screenshot shows the row still empty.
6. Open the keyboard screenshots from the new assertion and confirm the typed number is fully visible above the Done button.
7. Check every changed screen against Demo Readiness (light, dark, larger text on iPhone; Mac); list anything not checkable (iPad unless the `ui-evidence` label run happened) as unverified in the PR.
8. Read the PR's Screenshots section back (`gh pr view --json body`), confirm no `./` references remain, and fetch each attachment URL for HTTP 200.

## Documentation

- README "Welcome and tips": the new page list (Profile with Current Weight, Weight Goal with the result and Daily Goal), the step count, Show Tips on the last page, Skip/Done.
- README "Weight goals": warnings with the gentler target date; optional Birth Date and Target Date rows.
- `docs/ui-text.md`: Welcome (pages, "Step N of M", Skip/Done), Profile (now also a welcome page title; Birth Date row), Target Date (Add, Remove Target Date, Change Target Date to …), a Warnings entry with the sentences, and Current Weight.
- CLAUDE.md: no change needed. Its weight-goal rule already names `Goals/` and the HealthStore writers; the welcome uses only those. (Answer to POST_PLAN: docs yes, AGENTS/CLAUDE.md no.)

## Resource Requirements

### Development Skills
SwiftUI forms and sheets on iOS and macOS, SwiftData through the existing HealthStore helpers, XCUITest (frames, evidence tests with `setAppearance(_:in:)`), Swift Testing on Linux.

### Technical Infrastructure
Linux VM for HealthCore; Mac VMs (`scripts/mac-vm/run.sh`) and CI for app, HealthStore and UI tests. No new dependency.

## Integration Strategy

Implement after plan 69 merges (it owns My Goals' order and the Goal History split). UI tests: extend `WelcomeTests` (full flow gate test on iPhone and Mac, Health-prefilled weight with a seed, evidence update with `testEvidenceWelcomeAndTips`), `WeightGoalTests` (gentler date, optional date rows, warning row; evidence screenshots for the warning state), `SettingsTests` (keyboard assertion). Seeds extend `UITestSeed+WeightGoal.swift` with a Health-origin weigh-in and a recommendation that trips the floor. `.github/scripts/ui-test-selection.sh` already maps `HealthTracker/Onboarding/` to `WelcomeTests` and `HealthTracker/Settings/` to core; the new date row lives in `HealthTracker/Settings/` and the current weight section in `HealthTracker/Onboarding/`, so no new map entry is needed. The keyboard fix, if one is needed, touches `HealthTracker/Shared/` and so runs every gate test, which is right for a change every form shares. Add the `ui-evidence` label once the code is final for iPad screenshots, then remove it.

## Notes

- No "Open — needs user" rows: the one product choice most likely to be revisited, two goal pages instead of one, is recorded as a Coordinator row with its reason; reverting to one page would only merge two views.
- C6 and D13 may not reproduce; the plan then ships the regression assertion only and says so in the PR.
- 2026-12-16 (refinement): defined "entered anything" by a snapshot instead of per-section callbacks; set the welcome weight's undo name to "Log Weight" (D10); confirmed Health weights are imported before the Profile page; moved the date row from `Shared/` to `Settings/` to avoid running every gate test.

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: HealthCore rules] --> 003[Task 003: Calm warnings and gentler date]
    001 --> 004[Task 004: Welcome pages and chrome]
    002[Task 002: Optional date rows] --> 004
    003 --> 004
    002 --> 006[Task 006: UI tests and evidence]
    003 --> 006
    004 --> 006
    005[Task 005: Keyboard Done overlap] --> 006
    002 --> 007[Task 007: Docs]
    003 --> 007
    004 --> 007
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Rules and independent UI pieces
**Parallel Tasks:**
- ✔️ Task 001: HealthCore rules (welcome steps, progress, finish title, weight action, gentler target date)
- ✔️ Task 002: Optional Birth Date and Target Date rows
- ✔️ Task 005: Keyboard Done never covers the field

### ✅ Phase 2: Warnings
**Parallel Tasks:**
- ✔️ Task 003: Calm warning row and gentler target date offer (depends on: 001)

### ✅ Phase 3: Welcome
**Parallel Tasks:**
- ✔️ Task 004: Welcome Profile and Weight Goal pages, step count, Skip/Done (depends on: 001, 002, 003)

### ✅ Phase 4: Tests and docs
**Parallel Tasks:**
- ✔️ Task 006: UI tests and evidence (depends on: 002, 003, 004, 005)
- ✔️ Task 007: README and ui-text glossary (depends on: 002, 003, 004)

### Post-phase Actions
Open the PR as a draft, run the Mac VM checks, add the `ui-evidence` label once the code is final for iPad screenshots (then remove it), and embed the evidence per `POST_EXECUTION.md`.

### Execution Summary
- Total Phases: 4
- Total Tasks: 7

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-17

### Results
- HealthCore: `WelcomeStep.profile`, `OnboardingRules.progress(of:in:)`, `finishTitle(...)` (`WelcomeFinish`), `currentWeightAction(...)` (`WelcomeWeightAction`), and `WeightGoalPlan.Recommendation.gentlerTarget` (earliest later day, within 2 years, whose rounded recommendation has no warning). Linux tests cover each case (473 tests pass).
- App: `OptionalDateRow` (Birth Date, Target Date: saved only on Done, Remove in the picker); one calm `CalorieGoalWarningRow` per goal with "what helps"; "Change Target Date to …" in the result; the welcome's Profile page (new `WelcomeCurrentWeightSection`) and Weight Goal page (result, Use This Goal, Daily Goal, Show Tips), "Step N of M", Skip Setup trailing on iOS, Skip/Done.
- Keyboard Done (C6, D13): reproduced. On the iPhone simulator the floating Done bar covered My Goals' height field (frames overlapped). Fixed once in `NumberField.swift` (`numberFieldForm()`: bottom safe-area padding while a number field is focused), applied to every form with number fields. The new gate assertion passes.
- Tests: `WelcomeTests` (flow with steps and Skip, full goal setup, Health prefill), `WeightGoalTests` (gentler date, birth date Cancel/Done/Remove, evidence), `SettingsTests` (keyboard assertion). Seeds `steep`, `healthWeighIn`, `healthWeighInWithProfile`.
- Docs: README "Weight goal" and "Welcome and tips", `docs/ui-text.md` glossary.

### Noteworthy Events
- Tasks were executed directly by the plan agent, not by per-task sub-agents. The plan is one tightly coupled UI change, and separate agents would have kept rebuilding the same context.
- Code review gate result (verbatim): {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."} (stderr/stdout detail about the blocked readiness-file write and missing codex/cursor/gemini/copilot/opencode executables trimmed from the detail field.)
- Independent review (fresh general-purpose agent):
  - Fixed: the Health UI test looked for `weight-row-day`, which a Health row hides. The full-flow test didn't prove a correction happened (it now dismisses the keypad, checks "Logged" and the corrected value). The gentler date could show without its warning. The logged weigh-in is now tracked by `syncID`, so Undo then Redo doesn't add a second entry. The gentler button no longer records an empty edit.
  - Deferred to issue #346: the Skip label ignores a value typed but not yet saved.
  - Ignored: the correct-path undo name being set when `update` no-ops. It can't no-op, because the action only runs when the value differs. The welcome's own `@Query` reads only decide Skip or Done, following the Settings sections' existing practice.
- The iOS simulator offers Apple Health, so the iPhone welcome there has 4 steps. The tests read the count rather than assume 3.

### Necessary follow-ups
- #346 (Skip label and unsaved typing).
- `WeightInspector` (iPad and Mac inspector) doesn't use `numberFieldForm()`. Its keypad case on iPad is unverified.

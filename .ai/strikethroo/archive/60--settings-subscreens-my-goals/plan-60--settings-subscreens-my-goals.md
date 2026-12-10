---
id: 60
summary: "Reorganise Settings into subscreens (My Goals, Reminders, Units, Apple Health, Backup & Restore, About), with My Goals ordered Profile → Weight Goal → recommendation → Daily Calorie Goal so it fills in top to bottom"
created: 2026-12-09
---

# Plan: Settings Subscreens and a Top-to-Bottom My Goals

## Original Work Order

> our information hierarchy for setting goals, weights, and calories is pretty unusable.
>
> I'm referring to the settings options and actually onboarding your various goals and profile information.
>
> I'm wrestling with the order of items on settings. We probably need to move things to subscreens too.
>
> Some initial thoughts: it's awkward to have to go up and down the settings form to fill everything in.
>
> What if we had:
>
> - My Goals (profile goes here too)
> - Reminders
> - Units
> - Apple Health
> - Data (wonder if there's a better name for this)
> - About (icloud sync marker for dev builds goes there too)
>
> Let's plan this out before implementing using /st-create-plan

## Plan Clarifications

The user answered each question interactively on 2026-12-09, then approved the resolved scope.

| Question | Answer |
| --- | --- |
| Order inside My Goals? | User: follow the data. Profile (birth date, sex, height, Fill from Apple Health) → Weight Goal (goal weight, target date, Clear Weight Goal) → the recommendation or projection with Use This Goal and the maintenance footnote → Daily Goal with its warnings → Goal History. Each step feeds the one below it. |
| Settings reorganisation only, or a guided first-run flow too? | User: Settings only. No first-run flow in this plan. |
| What is Data called? | User: **Backup & Restore**. |
| Where does iCloud status go? | User: builds without CloudKit show the "iCloud Sync: Off" marker in About. CloudKit builds show no iCloud status at all. The iCloud (Sync) section and tab are removed. |
| Mac Settings tabs? | User: mirror iOS. Tabs are My Goals, Units, Apple Health, Backup & Restore and About (the Mac has no reminders). The Food Data tab goes away. Food Data Sources is reached from About and stays in the Help menu. Developer stays under Backup & Restore. |
| Where do Today's Set a Goal and Trends' Set Goal… land? | User: straight into My Goals. iOS opens Settings already pushed to My Goals. The Mac opens the Settings window on the My Goals tab. |
| Backwards compatibility? | User (scope approval): none needed. Only views change: no schema, backup, sync or data change. Existing accessibility identifiers are kept where the control survives. |
| Where does Developer go on iOS? | Auto-resolved (approved scope): inside Backup & Restore, as its last section, matching the Mac's Data tab today. |
| Refinement: what is the calorie section's header? | User (2026-12-09, refinement): **Daily Calorie Goal**. Today it's "Calorie Goal" while its field says "Daily Goal". The field keeps "Daily Goal". |
| Refinement: the floor and pace warnings can appear twice in a row (under the recommendation, then under the Daily Goal field). What happens? | User (2026-12-09, refinement): hide repeats. When the saved Daily Goal equals the recommended value, the warnings show only under the Daily Goal field. Different values keep both. A projection is always worked out from the saved Daily Goal, so its warnings always show only under the field. |
| Refinement: which UI test classes? | Assumption (2026-12-09, approved): a new `SettingsTests` class for the root, About, Backup & Restore and the Set a Goal links; My Goals' order, saving and Use This Goal in `WeightGoalTests`, which has plan 59's seed. `HealthTracker/Settings/` already maps to every class in `ui-test-selection.sh`. |
| Refinement: which Mac tab does Settings open on? | Assumption (2026-12-09, approved): My Goals when the app launches. The selected tab is kept in memory until the app quits (not persisted). This replaces the earlier, unverified claim about how `TabView` behaves now. |
| Refinement: Mac Settings window size? | Assumption (2026-12-09, approved): it stays 480 pt wide and fixed-size. The height is chosen from the My Goals evidence screenshots. |

## Executive Summary

Settings has grown one section at a time, and the goal-setting part no longer reads in a sensible order. On iOS, every option is on one long form: General (Calorie Goal, Goal History, Weight Goal, its result, Profile, Units, About), then iCloud, Apple Health, Reminders, Data and Developer. The data flows one way (Profile → maintenance → Weight Goal → recommended Daily Goal), but the form runs the other way. A new user fills in the Daily Goal, scrolls down to set a goal weight, scrolls further to add a profile, then scrolls back up to see the recommendation and press Use This Goal, which changes the Daily Goal at the top.

This plan turns the Settings root into a short list of subscreens: **My Goals, Reminders, Units, Apple Health, Backup & Restore, About**. The Mac's Settings window gets the same names as tabs. My Goals is laid out in the order the numbers flow, so the user fills it in from top to bottom and each result appears just below what it depends on. Use This Goal sits right above the Daily Goal field it fills. The calorie section is titled Daily Calorie Goal, and a warning that would repeat for the same value shows only once, under the Daily Goal field. "Data" is renamed Backup & Restore, the iCloud section folds into About as a build marker, and Set a Goal opens straight into My Goals.

Only views change. HealthCore's goal maths, HealthStore's write helpers, the schema and the backup format stay as they are. Existing screens are recomposed and moved, not rewritten.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
|---|---|---|
| iOS Settings is one long form with about twelve sections. | The iOS Settings root lists six rows, each pushing a subscreen: My Goals, Reminders, Units, Apple Health, Backup & Restore, About. | Short screens, and each one has a single purpose. |
| The goal part runs Daily Goal → Goal History → Weight Goal → result → Profile, the opposite of how the numbers depend on each other. | My Goals runs Profile → Weight Goal → result (recommendation or projection, Use This Goal, maintenance footnote) → Daily Calorie Goal (with warnings) → Goal History. | It fills in top to bottom, and no result sits above its input. |
| The calorie section's header ("Calorie Goal") and its field ("Daily Goal") use different names. | The header is "Daily Calorie Goal"; the field stays "Daily Goal". | One name next to Weight Goal (Plan Clarifications). |
| The same warning can show under the recommendation and under the Daily Goal field. | A warning repeated for the same value shows only under the Daily Goal field. | No duplicate rows once they sit next to each other (Plan Clarifications). |
| The weight goal's hints point the wrong way ("Add your birth date and height in Profile below", "Set a Daily Goal above"). | The hints match the new order (Profile above, Daily Goal below). | Hints must describe the layout. |
| Mac tabs: General, Sync, Apple Health, Data, Food Data. | Mac tabs: My Goals, Units, Apple Health, Backup & Restore, About. | Same names and grouping on both platforms. |
| "Data" names the backup screen. | "Backup & Restore". | Names what the screen does. |
| An iCloud section (iOS) and a Sync tab (Mac) show "iCloud Sync: Off", or the account status in CloudKit builds. | About shows "iCloud Sync: Off" in builds without CloudKit. CloudKit builds show no iCloud row. | The user's choice: it only marks a dev build. |
| Food Data Sources: a row in About (iOS), a Food Data tab (Mac), and Help > Food Data Sources. | A row in About on both platforms (on the Mac it opens the Help window), plus Help > Food Data Sources. | One place in Settings on both platforms. |
| Set a Goal (Today row and inspector) and Set Goal… (Trends) open Settings at its top. | They open My Goals directly. | The user came to set a goal. |
| Developer (Debug builds without iCloud) is the last section of iOS Settings and of the Mac's Data tab. | It's the last section of Backup & Restore on both platforms. | It replaces data, so it belongs with restore and Fresh Start. |

### Background

- Plan 52 set the Daily Goal's saving pattern: a field saves on losing focus, on Return and when Settings closes (`onDisappear`), with no Save button. Plan 59 copied it for the weight goal and the profile height. With subscreens, "closes" also means popping the subscreen (iOS) or switching tabs (Mac). Both trigger `onDisappear`, so the pattern still holds, but it must be checked.
- `GeneralSettingsSection` loads one `WeightGoalStatus` in `WeightGoalSettingsSection` and passes it to `GoalSettingsSection`, which shows the pace warning from it. The new order keeps a single shared status, now owned by My Goals.
- `WeightGoalSettingsSection` today renders two sections: the input section, and the result section with the footnote. They must stay separate, because Profile now goes above the input and the Daily Goal goes below the result.
- Mac Settings is a `TabView` in the `Settings` scene, opened with `SettingsLink`. `SettingsLink` can't pick a tab, so the selected tab must be state the link's caller can set before opening the window.
- On iOS, Settings is a sheet (from Today's toolbar, Today's Set a Goal and Trends' Set Goal…). A tapped reminder closes it (`ReminderRouter.openSettingsSheets`), and that must still work from a subscreen.
- `HealthTracker/Settings/` maps to every UI test class in `.github/scripts/ui-test-selection.sh`, so every gate test runs on this PR.
- The UI text rules (`docs/ui-text.md`) use title case for titles and section headers. "Profile", "Weight Goal", "Goal Weight", "Target Date", "Use This Goal" and "Maintenance" are glossary terms and keep their names.

## Architectural Approach

```mermaid
flowchart TD
    Root[Settings root<br/>iOS: NavigationStack list · Mac: TabView]
    Root --> MG[My Goals]
    Root --> RM[Reminders · iOS only]
    Root --> UN[Units]
    Root --> AH[Apple Health]
    Root --> BR[Backup & Restore<br/>+ Developer in Debug without iCloud]
    Root --> AB[About<br/>Version · iCloud Sync Off marker · Food Data Sources]
    MG --> P[Profile] --> WG[Weight Goal] --> R[Result: recommendation or projection,<br/>Use This Goal, maintenance footnote] --> DG[Daily Goal + warnings] --> GH[Goal History]
    T[Today: Set a Goal] -.-> MG
    TR[Trends: Set Goal…] -.-> MG
```

### Settings Navigation

**Objective**: Replace the long form and the old tabs with six named subscreens, the same on both platforms.

- A single enum of Settings panes (My Goals, Reminders, Units, Apple Health, Backup & Restore, About) gives each pane its title, SF Symbol and accessibility identifier, so iOS rows and Mac tabs can't drift apart. Reminders is iOS-only.
- **iOS and iPad**: the root is a `Form` in a `NavigationStack` with one row per pane (an icon and the title), pushing that pane's screen. Each pane screen is a `Form` with its own navigation title. Done stays on the root's toolbar, as it is now. `backupFlow` and `sampleDataFlow` move with the Backup & Restore pane. The tapped-reminder dismissal keeps working while a subscreen is pushed.
- **Mac**: the `Settings` scene's `TabView` has one tab per pane (no Reminders), bound to a selection that callers can set before opening the window. The selection starts on My Goals when the app launches and is kept in memory until the app quits; it isn't persisted. Each tab is a grouped `Form`. My Goals is much longer than any current tab, so it scrolls. The window stays fixed-size and 480 pt wide, and its height is chosen from the My Goals evidence screenshots.
- The old `GeneralSettingsSection` and `SyncSettingsSection` go away. Units, Apple Health, Reminders and Backup & Restore reuse their current section views unchanged, apart from Data's header and identifiers where the visible name changes.

### My Goals

**Objective**: Lay the goal inputs out in the order the numbers flow, so the user fills them in top to bottom.

- Order: **Profile** section → **Weight Goal** input section (Goal Weight, Target Date toggle and date, Clear Weight Goal, and the empty-state footer) → **result** section (recommendation, projection, Goal Reached or what's missing; warnings; Use This Goal; maintenance footnote), shown only once a goal weight is saved → **Daily Calorie Goal** section (the Daily Goal field, warnings, the "applies from today" footer) → **Goal History**.
- **Header**: the calorie section's header changes from "Calorie Goal" to "Daily Calorie Goal". The field label stays "Daily Goal".
- **No repeated warnings**: the result section shows a recommendation's warnings only when the saved Daily Goal differs from the recommended value. It's the same comparison that disables Use This Goal. A projection's warnings are about the saved Daily Goal, so the result section never shows them; the Daily Goal field does. The field's own warnings don't change: they follow the typed value while editing, else the saved goal. This is a display choice between two numbers the screen already has. The warnings themselves still come only from HealthCore's `CalorieGoalWarning`.
- `WeightGoalSettingsSection` is split so its input and result sections can be placed separately, or My Goals composes them in that order some other way. My Goals owns the one `WeightGoalStatus`, which feeds both the result and the Daily Goal's pace warning, and is reloaded on the same change token as today.
- Hint copy is updated for the new layout: the missing-profile hint points to Profile **above**, and the no-calorie-goal hint points to the Daily Goal **below**. Other section headers and footers keep their glossary names. Any copy change follows `docs/ui-text.md`.
- Saving is unchanged: each field saves on losing focus, on Return and on `onDisappear`, which now also fires when My Goals is popped (iOS) or its tab is switched away from (Mac). Every write still goes through `CalorieGoal.set`, `WeightGoal.set`/`clear` and `UserProfile.update` inside `ModelContext.edit(undoManager:_:)`.

### About, iCloud and Food Data Sources

**Objective**: Collect app information in one pane and drop the separate iCloud section.

- About shows Version (as now), then, only when `HEALTHTRACKER_CLOUDKIT` is off, a row "iCloud Sync: Off", then Food Data Sources.
- On iOS, Food Data Sources stays a navigation row to `FoodDataSourcesView`. On the Mac it's a button that opens the existing Food Data Sources window (`FoodDataSourcesCommands.windowID`), which Help > Food Data Sources also opens.
- CloudKit builds lose the iCloud account status row. `SyncSettingsSection` and its CloudKit-only `AccountStatusRow` are deleted.

### Backup & Restore

**Objective**: Rename Data and give Developer a home on both platforms.

- The pane and tab are titled "Backup & Restore". Its rows and their identifiers stay the same. Developer (Debug builds without iCloud) is the last section of this pane on iOS, as on the Mac.
- No File menu command changes. Restore from Backup…, Restore Previous Data… and Fresh Start… keep their recorded no-shortcut exception.

### Set a Goal Deep Links

**Objective**: Open My Goals directly from the places that ask the user to set a goal.

- **iOS**: Today's Set a Goal (Goal row and inspector) and Trends' Set Goal… present Settings with My Goals already pushed, and Back returns to the Settings root.
- **Mac**: the same buttons select the My Goals tab, then open the Settings window, or bring it forward if it's already open.
- The toolbar's plain Settings button (iOS) opens at the root. ⌘, (Mac) opens on the tab selected last in this run of the app, or on My Goals after launch.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Saving on leave**: the focus-loss, Return and `onDisappear` saving (plan 52, plan 59) must still save when My Goals is popped or its tab is switched while a field is being edited.
    - **Mitigation**: UI tests type a value and leave the pane without pressing Return (Back on iOS, another tab on the Mac), then check that the value was saved.
- **Mac tab selection from `SettingsLink`**: `SettingsLink` can't choose a tab, and a stored selection can be overwritten when the window is already open.
    - **Mitigation**: keep the selection in shared state that the Settings `TabView` binds to, and set it before calling the link or `openSettings`. A macOS UI test opens My Goals from Today's Set a Goal with the Settings window already open on another tab.
- **Toolbar sheet rule (issue #34)**: views that present Settings from a toolbar or button must keep reading the presentation state in their body.
    - **Mitigation**: keep `.observes(sheet == nil)` where it is now, and keep the existing Set a Goal UI tests passing on both platforms.
- **Tapped reminder while a subscreen is pushed**: the Settings sheet must still dismiss.
    - **Mitigation**: the dismissal stays on the sheet's root view, and `ReminderTests` keeps covering it.
</details>

<details>
<summary>Implementation Risks</summary>

- **Many UI tests open Settings and scroll to a section**: they will break when sections move into subscreens.
    - **Mitigation**: one helper in `UITestSupport` opens Settings at a given pane on either platform. Every affected test uses it (`AboutVersionTests`, `WeightGoalTests`, `BackupUITests`, `HealthUITests`, `ReminderTests`, `DeveloperSettingsUITests`, `TodayTests`, `ReferenceFoodsTests`, and any other test that touches Settings). Identifiers of surviving controls are kept.
- **Long My Goals on the Mac's fixed-size window**: it scrolls.
    - **Mitigation**: keep the 480 pt width, and pick the height from the My Goals evidence screenshots.
- **Hiding a repeated warning hides a real one**: if the comparison is wrong, a warning about the saved Daily Goal could disappear.
    - **Mitigation**: the Daily Goal field always shows its own warnings; only the result section's copy is hidden. UI tests check that a recommendation's floor warning shows under the recommendation before Use This Goal, and only under the Daily Goal field after it.
- **Copy drift**: the hints and README paths name sections that move.
    - **Mitigation**: update the hint copy, README, `docs/ui-text.md` and CLAUDE.md in the same PR (see Documentation).
</details>

## Success Criteria

### Primary Success Criteria

1. On iPhone, iPad and Mac, the Settings root (or tab bar) shows exactly My Goals, Reminders (iOS only), Units, Apple Health, Backup & Restore and About, in that order, and each opens its pane.
2. My Goals shows Profile, Weight Goal, the result (once a goal weight is saved), Daily Calorie Goal and Goal History, in that order. A new user can enter a profile, set a goal weight with a target date, press Use This Goal and see the Daily Goal field update below, without scrolling up.
3. A value typed into any My Goals field is saved when the user leaves the pane without pressing Return, and Undo reverts each change as it does today.
4. About shows Version, "iCloud Sync: Off" (builds without CloudKit only) and Food Data Sources. No iCloud or Sync section or tab remains. The Mac has no Food Data tab, and Help > Food Data Sources still works.
5. No warning appears twice in My Goals for the same value: after Use This Goal, and with a projection, warnings show only under the Daily Goal field.
6. "Data" appears nowhere as a Settings title. Backup & Restore holds every former Data row and, in Debug builds without iCloud, Developer as its last section.
7. Today's Set a Goal (row and inspector) and Trends' Set Goal… open My Goals directly on iOS and macOS, including when the Mac Settings window is already open on another tab.
8. All gate UI tests pass on CI (iOS, macOS, iPad), and the build has no warnings. `swift test` in `Packages/HealthCore` passes.
9. The PR description has screenshots of the Settings root and each pane on iOS and macOS, in light and dark (plus larger text for My Goals on iOS), and a video of filling in My Goals top to bottom. Every changed screen meets the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. `cd Packages/HealthCore && swift test` passes. HealthCore isn't expected to change, so this guards against accidental edits.
2. Run `scripts/mac-vm/run.sh packages`, then `build` (no warnings on macOS and iPhone), then `ios --changed` and `macos --changed`. If `run.sh` exits 75, mark the PR ready and rely on CI.
3. Add gate UI tests on iOS and macOS. The root, About, Backup & Restore and Set a Goal tests go in a new `SettingsTests` class. `HealthTracker/Settings/` already maps to every class, so run the script's `--check` to confirm the new class is selected. The My Goals tests go in `WeightGoalTests`. The tests:
   - check the root's rows or tabs and their order, and open each pane;
   - in My Goals, check the section order by element position: Profile above Goal Weight above the result above the Daily Goal field above Goal History;
   - set a profile and a goal weight with a target date, press Use This Goal, and check that the Daily Goal field below shows the recommended value, then Undo;
   - with a recommendation that has a floor warning, check the warning shows under the recommendation before Use This Goal, and only under the Daily Goal field after it; with no target date (projection), check the warnings show only under the Daily Goal field;
   - check that the calorie section's header reads "Daily Calorie Goal";
   - type a Daily Goal and a Goal Weight, leave the pane without Return (Back on iOS, another tab on the Mac), reopen it, and check that both were saved;
   - open My Goals from Today's Set a Goal and from Trends' Set Goal…, and on the Mac do it again with Settings already open on Units;
   - check that About shows Version and "iCloud Sync: Off" and opens Food Data Sources, and that Backup & Restore shows Export… and (Debug without iCloud) Developer.
4. Add `testEvidence…` tests that seed realistic data: plan 59's weight-goal seed (about six weeks of meals and weigh-ins trending from 82 to 79 kg, a 75 kg goal with a target date, and a profile). Capture, on iOS and macOS, light and dark switched in place with `setAppearance(_:in:)` (larger text as a launch argument for My Goals on iOS):
   - the Settings root (iOS) and the tab bar (Mac);
   - My Goals empty (a new user: no profile, no goal), with a recommendation and a floor warning, with a projection (no target date), and with what's missing (no profile, little data);
   - Units, Apple Health, Backup & Restore (with Developer in Debug), About, and Reminders (iOS) with notifications denied.
5. Record a screen video on the iOS Simulator of a new user filling in My Goals from top to bottom: profile, goal weight, target date, Use This Goal, and the Daily Goal updating.
6. Read through the evidence screenshots: no clipped text, every hint matches the layout ("above"/"below"), no warning appears twice, and no "Data", "Sync", "General" or "Calorie Goal" header remains.
7. `grep -rn "Settings > Data\|Settings > Sync\|Settings > Profile\|Settings > Weight Goal\|Settings > Food Data\|Settings > Developer" README.md docs CLAUDE.md` returns nothing.

## Documentation

This plan updates documentation, but not AGENTS.md (there is none). CLAUDE.md gets a one-line path fix.

- **README.md**: update every Settings path. Settings > Data becomes Settings > Backup & Restore. Settings > Profile and Settings > Weight Goal ("below Daily Goal") become Settings > My Goals, in its new order. Settings > Sync becomes About's iCloud Sync marker in builds without CloudKit; the CloudKit account status is gone. The credits line drops the Mac's Food Data tab (Settings > About on both platforms, and Help > Food Data Sources). The sample-data line names Backup & Restore on both platforms. Also check the manual sync checklist steps that name Settings paths.
- **docs/ui-text.md**: add glossary rows for **My Goals** (the Settings pane for Profile, Weight Goal and Daily Calorie Goal; not "Goals", "Targets"), **Daily Calorie Goal** (the section header; its field is the Daily Goal; not "Calorie Goal" as a header) and **Backup & Restore** (not "Data", "Data Management"). Update the Profile row ("a section of My Goals") and the Maintenance row's location ("My Goals' weight goal footnote").
- **CLAUDE.md**: the Developer exception becomes "Settings > Backup & Restore > Developer > Sample Data".
- **docs/backup-format.md**: no change (the format doesn't change). If it names Settings > Data, update the path.

## Resource Requirements

### Development Skills

- SwiftUI navigation on iOS (`NavigationStack`, programmatic push) and the macOS `Settings` scene (`TabView` selection, `SettingsLink`/`openSettings`).
- XCUITest across iOS, iPad and macOS, including the evidence-test conventions (README "UI test selection").

### Technical Infrastructure

- The Mac VMs (`scripts/mac-vm/run.sh`) and GitHub Actions CI. No new dependencies, schema versions or backup fields.

## Notes

- Out of scope: a guided first-run onboarding flow (a later plan can reuse My Goals' pieces), any change to the goal maths, the Weight screen, Today's rows or the watch, and any new menu command. The Settings panes are reached with ⌘, as now, so the Mac-assed rule needs no new shortcut.
- App and UI code can't be built in the Linux VM. It's verified only on the Mac VMs and CI, and the PR must say so.

### Change Log

- 2026-12-09: Created from the interactive work order.
- 2026-12-09 (refinement): Renamed the calorie section's header to Daily Calorie Goal. Repeated warnings (a recommendation after Use This Goal, and every projection) now show only under the Daily Goal field. Chose the UI test classes (`SettingsTests`, `WeightGoalTests`). Set the Mac Settings tab behaviour (My Goals at launch, kept in memory) and window size (480 pt wide, height from screenshots). Updated Success Criteria, Self Validation, risks and Documentation to match.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 01: Settings panes, root list and tabs] --> 002[Task 02: My Goals order and warnings]
    001 --> 003[Task 03: Set a Goal links open My Goals]
    001 --> 004[Task 04: Settings helper and migrated UI tests]
    002 --> 004
    003 --> 004
    004 --> 005[Task 05: Settings gate and evidence tests]
    001 --> 006[Task 06: Docs for the new Settings]
    002 --> 006
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Settings Structure
**Parallel Tasks:**
- ✔️ Task 01: Settings panes: root list (iOS), tabs (Mac), About and Backup & Restore

### ✅ Phase 2: My Goals and Links
**Parallel Tasks:**
- ✔️ Task 02: My Goals data-flow order, Daily Calorie Goal header, no repeated warnings (depends on: 01)
- ✔️ Task 03: Set a Goal links open My Goals (depends on: 01)

### ✅ Phase 3: Migrate Tests and Docs
**Parallel Tasks:**
- ✔️ Task 04: Shared Settings helper and existing UI tests on the new panes (depends on: 01, 02, 03)
- ✔️ Task 06: Update README, UI text glossary and CLAUDE.md (depends on: 01, 02)

### ✅ Phase 4: New Tests and Evidence
**Parallel Tasks:**
- ✔️ Task 05: New gate and evidence tests for Settings and My Goals (depends on: 04)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-10

### Results
Settings is split into panes (My Goals, Reminders on iOS, Units, Apple Health, Backup & Restore, About): a pushed list on iPhone and iPad, and tabs in the Mac Settings window. My Goals runs Profile → Weight Goal → result → Daily Calorie Goal → Goal History, and a warning shows only once. Set a Goal opens My Goals directly, and About carries "iCloud Sync: Off" in builds without CloudKit. UI tests open panes through `openSettings(_:in:)` and `closeSettings(in:)`. New `SettingsTests` and `WeightGoalTests` cover the order, warnings and deep links. README, `docs/ui-text.md` and CLAUDE.md name the new paths. PR #281; CI run 48534741317 passed every job.

### Noteworthy Events
- Review gate result (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate",...,"action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file ... (needed permission approval) ... codex/cursor/gemini/copilot/opencode not found on PATH."}`
- An uncertified general-purpose review agent then reviewed the diff instead. Acted on: (1) user-visible "Settings > Data" text in the restore and Fresh Start messages, (2) the Trends gate map was missing `SettingsTests`, (4) a stale `WeightGoalSettingsSection` doc comment. Not acted on: (3) the order and warning tests' assertions and the Mac Set a Goal checks could be stronger. That was medium confidence, and the tests already assert identifiers and window titles that would fail on a regression.
- The Mac VM's macOS UI tests time out opening menus in tests unrelated to Settings. CI's macOS runner passed them all. A Settings-window-only press and type helper was added for focus and z-order.
- The first ready CI run failed three tests caused by this change, which were fixed:
  - Trends' Set Goal… on the Mac was covered by the open Settings window.
  - On CI's iPhone, Foods lost its search field (iPad: its inspector) when a tab was tapped while the Settings sheet was still closing.
  - A second tap on the Daily Goal field landed on the number pad.
- Task 2 left a brace unbalanced for a while, which broke task 3's parallel build. A rebuild after both finished was warning-free.

### Necessary follow-ups
- CloudKit builds (no iCloud row in About) weren't built: CI has no CloudKit configuration.
- Plan 62 (welcome flow) should build on these panes.

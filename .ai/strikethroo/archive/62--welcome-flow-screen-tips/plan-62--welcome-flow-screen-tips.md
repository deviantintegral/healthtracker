---
id: 62
summary: "Add a once-per-device welcome (what the app does, privacy, a medical disclaimer, then skippable Apple Health, units and weight goal steps) and TipKit popover tips on Today, Log, Foods, Weight and Trends, with a Turn Off Tips choice and Show Welcome and Tips Again in Settings and the Help menu"
created: 2026-12-09
---

# Plan: Welcome Flow and Screen Tips

## Original Work Order

> **#240: Add a welcome flow**
>
> It would be nice if we had one screen giving the intro. Then, when a screen is loaded for the first time, give a short tour of that screen. Users should be able to say “no more intros” to stop future ones from happing. There should be a way to reset and rerun the on-boarding from settings.
>
> The first screen probably needs medical disclaimers about not being a doctor etc.

(The issue has no comments.)

## Plan Clarifications

The user answered the main questions on 2026-12-09, before planning, and asked for the rest to be decided autonomously from those answers and CLAUDE.md. "Auto-resolved" rows were decided that way and are recorded here so the user can check them.

| Question | Answer |
| --- | --- |
| How are per-screen tours done? | User (2026-12-09): Apple TipKit. A short popover tip on a screen's key control on first visit, on iPhone, iPad and Mac. No new dependency (TipKit is an Apple framework). |
| What does "no more intros" do? | User (2026-12-09): it turns all tips off, and the welcome won't reappear. |
| How is onboarding rerun? | User (2026-12-09): Settings has a way to reset and rerun onboarding: the welcome and the tips. |
| What is on the welcome? | User (2026-12-09): an intro (what the app does; privacy: data stays on your devices and iCloud, no accounts or servers), the medical disclaimer, then optional, skippable setup steps: connect Apple Health (iPhone and iPad only, only when HealthKit is available), energy unit (kcal/kJ), and weight goal (reusing the existing goal flow, written only through `WeightGoal.set` and `UserProfile.update`). Reuse existing settings code rather than duplicating it. |
| How is the disclaimer accepted? | User (2026-12-09): "read and continue". It is shown on the welcome with Get Started, and kept in Settings > About. No checkbox, nothing recorded. Draft plain wording (not a doctor, not medical advice, talk to a health professional, especially about weight goals) and flag it in the PR for the user to check. |
| How often is the welcome shown, and where is that stored? | User (2026-12-09): once per device, stored device-locally in `UserDefaults` like the reminder settings; never synced, never in the backup format. Existing users also see it once after updating. TipKit's state is per device too. |
| Which screens get tips? | User (2026-12-09): Log and Today; Foods and scanning; Weight and Trends. Not Settings or Siri. |
| Is backwards compatibility needed? | User (2026-12-09), by the decisions above: nothing beyond the project's usual rules. No schema change, no backup change. Existing installs have no stored onboarding state, so they see the welcome once, as the user asked. |
| Which control does each tip point at? | Auto-resolved: one tip per screen, on its main control. Today: the Calories Remaining figure (how the budget works). Log: New Meal. Foods: Scan Food (which also covers scanning: barcode first, then label photos). Weight: New Weight Entry. Trends: the range picker. The scan sheet itself gets no tip: it opens on the camera, where a popover would cover the viewfinder. |
| Where is "no more intros" offered? | Auto-resolved: every tip has a Turn Off Tips action, and the welcome's first page has a Show Tips toggle (on by default). Either one turns every tip off on this device. The welcome never reappears on its own once seen, whatever the toggle says. |
| What is the reset command called, and where is it? | Auto-resolved: "Show Welcome and Tips Again", in Settings > About (iPhone, iPad, and the Mac's General tab) and in the Help menu (Mac, and iPad's menu bar). It clears "tips off", makes every tip new again, and opens the welcome. It has no keyboard shortcut: Help items conventionally have none. This is recorded in CLAUDE.md as an exception, like Help > Food Data Sources. |
| How are tips shown again after a reset, given that `Tips.resetDatastore()` only works before `Tips.configure()`? | Auto-resolved: each tip's TipKit `id` carries a tip generation number stored with the onboarding settings. The reset bumps the generation, so TipKit sees new tips that haven't been shown. TipKit is configured once at launch with its default, device-local datastore (no CloudKit option), so tip state stays on the device. |
| What do the units and weight goal steps show? | Auto-resolved: the units step shows the existing Units section (Energy and Body Weight; the weight unit matters for the goal step that follows). The weight goal step shows the existing Weight Goal and Profile sections, which already write only through `WeightGoal.set` and `UserProfile.update` inside `ModelContext.edit(undoManager:_:)`. Leaving the fields empty skips the step. |
| How does the Apple Health step connect? | Auto-resolved: through `HealthSyncCoordinator.connect()`, as Settings > Apple Health and Today's Connect Apple Health prompt already do. The step is left out when Health isn't available or is already connected. |
| What if the user closes the welcome part-way? | Auto-resolved: closing it at any point (Skip Setup, swipe down, Escape) counts as seen. Whatever the user already set stays set. |
| Which window shows the welcome? | Auto-resolved: one window only, the frontmost main window, claimed through a shared request the way Siri's New Food request is claimed (`RootView.claimSiriRequest`). Other windows ignore it. On iPhone and iPad, a Settings sheet that asks for it closes first. |
| How do UI tests avoid the welcome and tips? | Auto-resolved: under `-ui-testing` the app clears the stored onboarding state, treats the welcome as seen and doesn't configure TipKit, unless the test passes `-show-welcome YES` or `-show-tips YES`. Every UI test already launches with `-ui-testing` through `launchApp`, so no existing test changes. |
| Does the Apple Watch get a welcome? | Auto-resolved: no. Out of scope; the issue is about the app's screens. |
| Refinement: when may a window present the welcome, given SwiftUI can't present a sheet over another? | Auto-resolved (refinement, from `RootView` and `ReminderRouter`): a window claims the welcome only when it is frontmost, has no opened backup, recipe or Siri New Food waiting, and (iOS) no tapped reminder pending and no Settings sheet open (`ReminderRouter.openSettingsSheets == 0`). Until then the request waits, and it is claimed on the next change of any of those. |
| Refinement: what if connecting Apple Health fails or is denied in the welcome? | Assumption (refinement): the welcome moves on to the next step either way. Settings > Apple Health and Today's prompt already show the state and offer Connect again, so the welcome shows no error of its own. |
| Refinement: how does the tips test reach a tip, when Today's tip shows first at launch? | Auto-resolved (refinement): the test uses Today's tip. With `-show-tips YES`, Today's tip appears at launch; Turn Off Tips closes it, and Log then shows no tip. |

## Executive Summary

New users open HealthTracker straight onto Today, with no word about what the app does, that their data stays private, or that its calorie and weight goal numbers are estimates rather than medical advice. This plan adds a short welcome that appears once on each device: a first page with what the app does, where the data lives, and a plain medical disclaimer with Get Started, then three optional setup steps (connect Apple Health on iPhone and iPad, pick units, set a weight goal). Each step reuses the Settings code that already does the job, so the welcome writes nothing Settings couldn't.

After the welcome, each main screen (Today, Log, Foods, Weight, Trends) shows one short TipKit popover on its key control the first time it's visited. Every tip offers Turn Off Tips, and the welcome has a Show Tips toggle. Show Welcome and Tips Again, in Settings > About and the Help menu, reruns both. TipKit is Apple's framework for exactly this, so there's no new dependency, and it keeps its own per-device record of which tips were seen.

The rules (whether to show the welcome, which steps it has and in what order, what a reset or Turn Off Tips changes, and the UI test overrides) live in HealthCore and are tested on Linux. The app stores one small JSON value in `UserDefaults`, like the reminder settings: never synced, never in a backup. UI tests launch with the welcome marked seen and TipKit off, so no existing test is blocked, and a new `WelcomeTests` gate class covers the flow.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The app opens straight onto Today, with no introduction | A welcome sheet opens once per device: intro, privacy, disclaimer, Get Started | The issue's "one screen giving the intro" |
| No medical disclaimer anywhere | The disclaimer is on the welcome's first page and stays in Settings > About | The issue asks for one; goal recommendations are estimates |
| First-time setup means finding Settings | Optional welcome steps: Apple Health (iPhone and iPad), Units, Weight Goal, each reusing the Settings sections | Faster start, no duplicated settings code |
| Screens have no guidance | One TipKit popover per screen (Today, Log, Foods, Weight, Trends) on first visit | The issue's "short tour of that screen" |
| — | Turn Off Tips on every tip, and a Show Tips toggle on the welcome | The issue's "no more intros" |
| — | Show Welcome and Tips Again in Settings > About and the Help menu | The issue's "reset and rerun the on-boarding from settings" |
| UI tests launch onto Today | Still onto Today: `-ui-testing` marks the welcome seen and leaves TipKit off unless a test asks | No existing UI test may be blocked |

### Background

- **Device-local preferences.** `PreferenceKey` (`HealthTracker/Shared/Units.swift`) holds the `UserDefaults` keys. The two units sync through iCloud key-value storage (`PreferenceMirror`, rules in HealthCore's `PreferenceSyncRule`); `reminderSettings` (`ReminderSettings` as JSON) stays on the device. `PreferenceKey.resetForUITesting()` runs at launch under `-ui-testing`. The onboarding key follows the reminder settings' pattern: JSON of a HealthCore `Codable` value, not mirrored, not in `HealthBackup`.
- **UI test launch.** Every UI test launches through `launchApp` (`HealthTrackerUITests/UITestSupport.swift`) with `-ui-testing YES`; `AppStore.uiTestingArgument` is `-ui-testing`. On macOS, `UserDefaults` survive between test launches, so the app must reset onboarding state under UI testing rather than rely on a clean install.
- **Settings.** `SettingsView` (`HealthTracker/Settings/SettingsView.swift`) is a sheet from Today on iOS and the Settings window on macOS. `GeneralSettingsSection` holds Daily Goal, Weight Goal, Profile, Units and About (Version, and Food Data Sources on iOS). `UnitsSettingsSection`, `WeightGoalSettingsSection(status:)` and `ProfileSettingsSection` are `Section`s that can sit in any `Form`. The Weight Goal section saves when its field loses focus, on Return and when it disappears.
- **Apple Health.** `HealthSyncCoordinator` (iOS only) has `isAvailable`, `isConnected` and `connect()`. Today's `ConnectHealthPrompt` and Settings' `HealthConnectionSection` call `connect()`.
- **Window claims.** `RootView.claimSiriRequest` shows Siri's New Food in the frontmost window only, from a shared request. `SettingsView` on iOS closes itself for a tapped reminder (`closeForTappedReminder`). The welcome reuses both patterns.
- **Help menu.** `FoodDataSourcesCommands` (`HealthTracker/Foods/ReferenceFoods.swift`) adds Help > Food Data Sources with no shortcut, a recorded CLAUDE.md exception.
- **Concurrent work.** Another plan reworks Settings into subscreens ("My Goals"). If it lands first, the About items and the reused sections move with it; merge `main` and follow its structure.

## Architectural Approach

```mermaid
flowchart LR
    subgraph HealthCore["HealthCore (Linux-tested)"]
        OS[OnboardingSettings<br/>welcomeSeen, tipsOff, tipGeneration]
        OR[OnboardingRules<br/>showWelcome, steps, next,<br/>reset, turnOffTips, finish,<br/>UI test overrides]
    end
    subgraph App["App (HealthTracker/Onboarding)"]
        OC[Onboarding observable<br/>UserDefaults JSON, requests]
        WV[WelcomeView<br/>intro + disclaimer, steps]
        TIPS[ScreenTips<br/>TipKit tips + .screenTip modifier]
        CMD[Help > Show Welcome and Tips Again]
    end
    OS --> OR --> OC
    OC --> WV
    OC --> TIPS
    CMD --> OC
    SET[Settings > About<br/>disclaimer + button] --> OC
    WV -->|reuses| SEC[UnitsSettingsSection<br/>WeightGoalSettingsSection<br/>ProfileSettingsSection<br/>HealthSyncCoordinator.connect]
    RV[RootView] -->|claims request, presents sheet| WV
    SCREENS[Today, Log, Foods,<br/>Weight, Trends] -->|.screenTip| TIPS
```

### HealthCore Onboarding Rules
**Objective**: keep every onboarding decision pure and tested on Linux.

A new `Sources/HealthCore/Onboarding/` folder holds:

- `OnboardingSettings`: `Codable`, `Equatable`, `Sendable`, with `welcomeSeen` (Bool), `tipsOff` (Bool) and `tipGeneration` (Int). Decoding tolerates missing keys (each defaults), so a later field never makes the stored value unreadable. A missing stored value means a fresh state: welcome not seen, tips on, generation 0. That is also what an existing user has after updating.
- `WelcomeStep`: `intro`, `appleHealth`, `units`, `weightGoal`.
- `OnboardingRules`:
  - whether to show the welcome at launch (`!welcomeSeen`);
  - whether tips are on (`!tipsOff`);
  - the steps for a device (`appleHealth` only when Health is available and not yet connected) and the step after a given one (`nil` after the last, which finishes);
  - the settings after finishing or closing the welcome (seen; tips off if the Show Tips toggle was off), after Turn Off Tips (tips off), and after Show Welcome and Tips Again (not seen, tips on, generation + 1);
  - the launch state under UI testing: stored state ignored; welcome seen and tips off by default; `-show-welcome` makes the welcome unseen; `-show-tips` turns tips on. The arguments are passed in as values, so the rule has no `ProcessInfo` dependency.

Tests in `Tests/HealthCoreTests/` cover each rule, decoding an empty or partial JSON object, and a round trip.

### Onboarding State in the App
**Objective**: one shared, observable source of the device's onboarding state and of welcome requests.

A new `HealthTracker/Onboarding/` folder holds an `@Observable` `Onboarding` object created once in `HealthTrackerApp.init` and put in the environment of every window (and the macOS Settings scene), like `ReminderRouter`. It loads and saves `OnboardingSettings` as JSON under a new `PreferenceKey.onboarding` key (added to `resetForUITesting`), never mirrored by `PreferenceMirror` and never in `HealthBackup`. It applies the UI test overrides at launch. It exposes:

- whether tips are on and the current tip generation;
- a pending welcome request, set at launch when the welcome hasn't been seen and by Show Welcome and Tips Again, and claimed by one window (`claimWelcome()` returns true once per request);
- `finishWelcome(showTips:)`, `turnOffTips()` and `showWelcomeAndTipsAgain()`, each applying the HealthCore rule and saving.

`HealthTrackerApp.init` calls `Tips.configure([.displayFrequency(.immediate)])` with the default datastore (device-local, no CloudKit option), except under UI testing without `-show-tips`. Under `-show-tips` it also calls `Tips.showAllTipsForTesting()` so a test sees each tip at once.

### Welcome Sheet
**Objective**: the intro, privacy and disclaimer page, then the optional setup steps.

`RootView` presents `WelcomeView` as a sheet when it claims the welcome request: when the window is frontmost and nothing else is waiting to present (no opened backup or recipe, no Siri New Food, and on iOS no tapped reminder and no open Settings sheet, `ReminderRouter.openSettingsSheets == 0`). On iOS the Settings sheet closes itself first when it made the request, as it does for a tapped reminder. RootView re-checks the claim whenever any of those conditions changes. Dismissing the sheet any way calls `finishWelcome`. The sheet's pages, in a `NavigationStack`:

1. **Welcome to HealthTracker.** What the app does (log food and weight, see trends, set goals), the privacy point (data stays on your devices, and in your own iCloud account when iCloud sync is on; no accounts and no servers of its own, worded per build with `#if HEALTHTRACKER_CLOUDKIT` as Settings > Apple Health does), the medical disclaimer, a Show Tips toggle (on), and Get Started.
2. **Apple Health** (iPhone and iPad, only when the step is in the list): what HealthTracker reads and writes (the existing Settings footer's facts, shortened), Connect Apple Health (`connect()`, then the next step, whether or not access was granted) and Not Now.
3. **Units**: the existing `UnitsSettingsSection` in a `Form`, and Continue.
4. **Weight Goal**: the existing `WeightGoalSettingsSection` and `ProfileSettingsSection` in a `Form`, and Done. Empty fields save nothing.

Steps 2 to 4 have Skip Setup in the toolbar's cancellation slot, which closes the welcome. All text follows `docs/ui-text.md` (title case buttons, sentence case descriptions, glossary terms: Apple Health, Weight Goal, Goal Weight, Calories/Energy). Draft wording for the disclaimer, used on the welcome and in Settings:

> HealthTracker isn’t a doctor and doesn’t give medical advice. Its numbers, including calorie and weight goal recommendations, are estimates. Talk to a health professional before you change how you eat, especially before you set a weight goal.

The PR lists this, the privacy sentence and every tip's text under "Please check".

Accessibility identifiers: `welcome-sheet`, `welcome-get-started`, `welcome-show-tips`, `welcome-disclaimer`, `welcome-connect-health`, `welcome-not-now`, `welcome-continue`, `welcome-done`, `welcome-skip-setup`.

### Screen Tips
**Objective**: one TipKit popover per screen on first visit, with Turn Off Tips.

`ScreenTips.swift` in `HealthTracker/Onboarding/` defines one `Tip` per screen (Today, Log, Foods, Weight, Trends). Each tip's `id` includes the tip generation, and each has a Turn Off Tips action. A `.screenTip(_:)` view modifier attaches `.popoverTip(_:arrowEdge:)` only while tips are on, and its action handler calls `turnOffTips()` and invalidates the tip. Anchors:

| Screen | Control | Draft title | Draft message |
| --- | --- | --- | --- |
| Today | Calories Remaining figure | Your Day at a Glance | Calories Remaining is your daily goal, minus what you’ve eaten, plus any Active Energy from Apple Health. |
| Log | New Meal | Log a Meal | Add a meal, then add foods to it. Your recent foods and favourites are at the top of Add Food. |
| Foods | Scan Food | Scan a Food | Scan a barcode, or take photos of a nutrition label, to add a food without typing. |
| Weight | New Weight Entry | Log Your Weight | Weigh in regularly. Trends smooths the ups and downs into your weight trend. |
| Trends | Range picker | Choose a Range | See your calories and weight over a week, a month or longer. |

Tips appear on iPhone, iPad and Mac. A toolbar button that iPad moves into its More menu shows no popover; that tip waits until the button is visible again. Settings and Siri get no tips.

### Settings and Help Menu
**Objective**: keep the disclaimer reachable and let the user rerun onboarding.

`GeneralSettingsSection`'s About section gains the disclaimer as its footer and a Show Welcome and Tips Again button (`settings-show-welcome`), on iPhone, iPad and the Mac's General tab. A new `WelcomeCommands` adds Help > Show Welcome and Tips Again (no shortcut) on macOS and iPadOS. Both call `showWelcomeAndTipsAgain()`. On iOS the Settings sheet then closes so the welcome can present; on the Mac, the welcome opens in the main window when it is frontmost (it already is for the Help command; from Settings, it opens when the user returns to the main window).

CLAUDE.md records the exception: Help > Show Welcome and Tips Again has no shortcut, because Help items conventionally have none. It needs no undo: it changes no data, only device-local onboarding state.

### UI Tests and CI
**Objective**: test the flow without slowing or blocking any existing test.

- No existing test changes: `-ui-testing` already makes every launch skip the welcome and tips (the HealthCore override).
- New `HealthTrackerUITests/WelcomeTests.swift` (gate class, iOS and macOS):
  - launch with `-show-welcome YES`: the welcome appears, shows the disclaimer, Get Started leads through the steps (Apple Health is absent in the simulator without Health, and on the Mac), choosing Kilojoules on Units then Done closes the welcome, and Today shows kJ;
  - launch normally: Settings > About shows the disclaimer, and Show Welcome and Tips Again opens the welcome;
  - launch with `-show-tips YES`: Today's tip appears; Turn Off Tips closes it, and Log then shows no tip on New Meal;
  - `testEvidenceWelcomeAndTips`: screenshots of each welcome page and of one tip, launched once with `-show-welcome YES -show-tips YES`, switching the colour scheme in place with `setAppearance(_:in:)`.
- `.github/scripts/ui-test-selection.sh` maps `HealthTracker/Onboarding/` to `WelcomeTests`; `--check` must pass. The iPad list gains `WelcomeTests/testEvidenceWelcomeAndTips`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The welcome or a tip blocks every UI test**: a sheet or popover over Today would fail hundreds of tests and cost hours of CI.
    - **Mitigation**: the UI test override defaults to "seen, tips off" and is tested in HealthCore; `PreferenceKey.resetForUITesting` clears the key; TipKit isn't configured under UI testing. Before marking the PR ready, run `ios --changed` and `macos --changed` on a Mac VM, which include SmokeTests and other classes outside onboarding.
- **TipKit can't reset after `Tips.configure()`**: `Tips.resetDatastore()` throws once configured.
    - **Mitigation**: tip ids carry the stored generation; a reset bumps it, so the tips are new to TipKit.
- **Popover tips on toolbar items**: a tip on an item in iPad's overflow menu, or a Mac toolbar customised by the user, may not show.
    - **Mitigation**: accepted; the tip shows when the control is visible. Tests check the Log tip on iPhone and Mac only.
- **Sheet conflicts**: the welcome could compete with an opened backup's confirmation, a tapped reminder's form, or Siri's New Food at launch.
    - **Mitigation**: the welcome is claimed only when the window has nothing else waiting (see Plan Clarifications); a pending welcome waits for the next chance rather than replacing another sheet. A sheet a screen presents itself (a food form, say) while the user opens Help > Show Welcome and Tips Again on iPad or Mac can still block it; then the request stays pending and the welcome opens once the window is frontmost again. Accepted: the command is rare and nothing is lost.
- **Weight Goal section in a sheet**: it saves on disappear and uses the window's undo manager.
    - **Mitigation**: the same behaviour as in the Settings sheet on iOS; its edits stay undoable.
</details>

<details>
<summary>Implementation Risks</summary>

- **Concurrent Settings rework**: another plan moves Settings into subscreens.
    - **Mitigation**: merge `main` when it lands and place the About items where that plan puts About.
- **Wording**: the disclaimer and tips are drafts.
    - **Mitigation**: the PR's "Please check" list names every string the user should read.
- **Build warnings**: CI fails on any warning, and app code can't be built on Linux.
    - **Mitigation**: run `scripts/mac-vm/run.sh build` before marking ready; otherwise rely on CI and say so.
</details>

## Success Criteria

### Primary Success Criteria
1. On a device with no stored onboarding state, the welcome opens once in one window: intro, privacy, disclaimer and Get Started, then Apple Health (iPhone and iPad, when available and not connected), Units and Weight Goal, each skippable; it doesn't open again on the next launch.
2. The welcome writes units, weight goal and profile only through the existing Settings sections and helpers (`WeightGoal.set`, `UserProfile.update`), and connects Apple Health only through `HealthSyncCoordinator.connect()`.
3. Today, Log, Foods, Weight and Trends each show their tip on first visit on iPhone, iPad and Mac; Turn Off Tips, or the welcome's Show Tips toggle turned off, stops every tip on that device.
4. Settings > About shows the disclaimer and Show Welcome and Tips Again, which (like Help > Show Welcome and Tips Again) reopens the welcome and shows every tip again.
5. The onboarding state is in `UserDefaults` only: not mirrored to iCloud and not in the backup format.
6. `swift test` passes in `Packages/HealthCore` with new onboarding rule tests; `WelcomeTests` passes on iOS and macOS; every existing UI test passes unchanged; the build is warning-free.
7. Screenshots of every welcome page and one tip, on iOS and macOS, in light and dark, are in the PR, meeting POST_EXECUTION's Demo Readiness checklist.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` on Linux and confirm the onboarding tests run and pass.
2. Run `.github/scripts/ui-test-selection.sh --check` and confirm it passes; run `.github/scripts/ui-test-selection.sh ios HealthTracker/Onboarding/WelcomeView.swift` and confirm it selects `WelcomeTests`.
3. `grep -rn "onboarding" Packages/HealthCore/Sources/HealthCore/Backup HealthTracker/Shared/PreferenceMirror.swift` finds nothing (not backed up, not mirrored).
4. On a Mac VM: `scripts/mac-vm/run.sh packages`, `build`, `ios --changed` and `macos --changed`, and confirm they pass (exit 75: no VM, rely on CI and say so).
5. From the CI or VM run's xcresult, export `WelcomeTests` and `testEvidenceWelcomeAndTips` attachments and check each welcome page and the Log tip, in light and dark, on iOS and macOS; embed them in the PR.
6. Read every new string against `docs/ui-text.md` (case, ellipsis, glossary, device-neutral wording in shared code).

## Documentation

- README: a "Welcome and tips" section under the features (what the welcome shows, once per device, tips and Turn Off Tips, Show Welcome and Tips Again, kept on the device and out of backups).
- CLAUDE.md: a convention line (onboarding rules in HealthCore's `Onboarding/`; state device-local in `UserDefaults`, never synced or backed up; UI tests skip it unless `-show-welcome` / `-show-tips`; tips through `.screenTip`) and the recorded Help menu shortcut exception.
- `docs/ui-text.md`: glossary rows for "Tips" ("Turn Off Tips", "Show Welcome and Tips Again"; not "tour", "intro", "onboarding" in the UI) and "Welcome".
- README "UI test selection" needs no change; the map entry is in the script.

## Resource Requirements

### Development Skills
SwiftUI (sheets, `NavigationStack`, `Commands`), TipKit (`Tip`, `popoverTip`, `Tips.configure`, tip actions), Swift `Codable`, XCUITest.

### Technical Infrastructure
TipKit (Apple framework, iOS 17 / macOS 14 and later; deployment targets are 27.0). No new package or dependency. Mac VMs or CI for app builds and UI tests.

## Integration Strategy

The welcome is additive: one new folder, a sheet on `RootView`, a modifier on five screens' controls, two items in Settings > About and one Help command. Nothing in the data model, backups, Health sync, Siri or the watch changes.

## Notes

- Out of scope: a welcome on the Apple Watch, tips in Settings or for Siri, recording disclaimer acceptance, and syncing onboarding state between devices.

### Change Log

- 2026-12-09: Created from #240 with the user's decisions (autonomous run).
- 2026-12-09: Refined autonomously: when a window may claim the welcome (waits for other presentations), Apple Health step moves on after a failed connect, and the tips test uses Today's tip rather than Log's.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 1: HealthCore onboarding rules] --> 002[Task 2: App onboarding state and TipKit]
    002 --> 003[Task 3: Welcome sheet]
    002 --> 005[Task 5: Screen tips]
    003 --> 004[Task 4: Settings About and Help command]
    003 --> 006[Task 6: WelcomeTests]
    004 --> 006
    005 --> 006
    003 --> 007[Task 7: Docs]
    004 --> 007
    005 --> 007
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: HealthCore Rules
**Parallel Tasks:**
- ✔️ Task 1: HealthCore onboarding rules and Linux tests

### ✅ Phase 2: App State
**Parallel Tasks:**
- ✔️ Task 2: App onboarding state, TipKit setup and UI test overrides (depends on: 1)

### ✅ Phase 3: Welcome and Tips
**Parallel Tasks:**
- ✔️ Task 3: Welcome sheet and its presentation from RootView (depends on: 2)
- ✔️ Task 5: TipKit screen tips on Today, Log, Foods, Weight and Trends (depends on: 2)

### ✅ Phase 4: Settings and Help
**Parallel Tasks:**
- ✔️ Task 4: Settings > About disclaimer and Show Welcome and Tips Again command (depends on: 3)

### ✅ Phase 5: Tests and Docs
**Parallel Tasks:**
- ✔️ Task 6: WelcomeTests gate and evidence tests (depends on: 3, 4, 5)
- ✔️ Task 7: README, CLAUDE.md and UI text glossary (depends on: 3, 4, 5)

### Post-phase Actions

Run the CODE_REVIEW hook on the cumulative diff, then POST_EXECUTION (Mac VM runs, screenshots in the PR).

### Execution Summary
- Total Phases: 5
- Total Tasks: 7

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-10

### Results
All seven tasks are done: HealthCore's `OnboardingRules` (Linux-tested), the app's `Onboarding` state and TipKit setup with UI test overrides, the welcome sheet, five screen tips, Settings > About and Help > Show Welcome and Tips Again, `WelcomeTests`, and the README, CLAUDE.md and UI text glossary. HealthCore's `swift test` passes (426 tests). On the Mac VMs the iOS and macOS builds have no warnings, and `WelcomeTests` and `SmokeTests` pass on iPhone and macOS.

### Noteworthy Events
- Code review gate: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. …","action":"continue","codeReview":"Failed: no reviewer harness passed the readiness check"}` (detail shortened). A fresh-context review agent reviewed the cumulative diff instead. Acted on: tips now wait while the welcome is requested (a popover under the sheet could close it), Help during an open welcome no longer queues a second one, and the welcome no longer claims a window at the moment an opened file's or Siri's own sheet presents. Not acted on: the test checks Kilojoules in Settings rather than Today, because Today shows no energy figure without a daily goal.
- The first VM run found a real bug: on iPhone, Today's tip presenting under the welcome closed the sheet. Tips now wait while the welcome is open. The tests also had to avoid the sheet's container identifier, which macOS doesn't expose.
- The Mac welcome sheet first overflowed the default 640-point window; it is now 440 points tall plus its button bar, and the pages scroll.

### Necessary follow-ups
- The user should check the disclaimer, privacy and tip wording (listed in the PR).
- A welcome still pending when the app is cold-launched from an opened backup or recipe file can compete with that file's sheet. It is rare (first launch after updating, opened from a file) and noted in the PR.

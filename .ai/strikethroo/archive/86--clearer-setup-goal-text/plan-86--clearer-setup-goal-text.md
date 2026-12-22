---
id: 86
summary: "Make the welcome, goal, reminder and About text clearer: show progress while Apple Health connects, say what Apple Health is for, make entered and calculated values stand out, use \"calories\" in sentences, shorten the maintenance and reminder text, and show the build number"
created: 2026-12-22
---

# Plan: Clearer Setup and Goal Text

## Original Work Order

> Extract the feedback [from a hands-on pass through the app on an iPhone] and pass it through /st-full-workflow, being sure to consider existing issues that may overlap. This may be one or more pull requests. [Nothing recorded, and no wording from it, goes in the public repository, PRs or issues.]

This plan covers the setup, goals, reminders and About points. Plan 87 covers logging, navigation and scanning. A separate fix covers Trends saying nothing was logged when only today was. The requirements, in this plan's own words:

1. **Apple Health page text.** Say what reading and writing are for: reading weight and activity helps manage the daily calorie goal; writing back lets other apps show what's logged.
2. **Apple Health page progress.** After access is granted, the first sync can take tens of seconds with nothing moving, which looks like a crash. Show progress, and don't offer Back or Skip Setup meanwhile.
3. **Profile text.** Say the profile makes the initial maintenance estimate, without explaining learning.
4. **Goal result.** The goal weight, target date and daily goal in the result sentence should stand out, so it's clear they come from the fields above.
5. **Maintenance footnote.** Say it's a current estimate, make the calculated number stand out, use "calories", and drop the sentences on trend weight and on numbers being estimates.
6. **Daily Goal footer.** Not in the welcome: there are no past days during setup.
7. **Reminders footer.** Say when a reminder is sent (not when it's skipped), and that reminders stop after 7 days away until the user returns.
8. **Version.** Include the build number, so a problem report names the build.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| How far does "calories" instead of "kcal" go? | **User** (2026-12-22): sentences only. Goal result, maintenance, warnings and later-date sentences say "1,730 calories". Figures, rows, fields and charts keep "kcal". Users who chose kJ keep seeing kJ. |
| How is the feedback split? | **User** (2026-12-22): two plans (86 and 87) and one separate fix for Trends. |
| Do 4 and 5 apply in Settings > My Goals too? | **Auto-resolved (codebase)**: yes. The welcome and My Goals share `WeightGoalResultSection` and `ProfileSettingsSection`, and the text is as true in both. Only 6 is particular to the welcome. |
| Is dropping "These numbers are estimates" safe? | **Auto-resolved**: yes. The footnote itself says "estimated", and the medical disclaimer on the welcome's first page and in Settings > About says every number is an estimate. |
| Which build number, given Debug builds show a commit hash? | **Auto-resolved (codebase)**: TestFlight and release builds show `CFBundleVersion`, which the TestFlight workflow sets to a UTC timestamp. Debug builds always have build 1, so they keep the commit hash, which identifies them better. |
| Should connecting stop waiting for the first sync? | **Auto-resolved (codebase)**: no. The Profile page is prefilled with the weight that sync imports. |
| Overlapping issues? | #346 (the welcome's last button ignores a typed, unsaved goal) is on the same page but a different problem, and stays open. Plan 81 (larger text) is unaffected. No other open issue overlaps. |
| Backwards compatibility? | None needed: text and presentation only. |

## Executive Summary

The welcome is where people decide whether to trust the app. On a phone with years of Health data it appears to hang after access is granted, and its goal page explains itself in long grey footnotes in which the numbers that matter look like the rest of the text. This plan shows that the app is working, shortens the text, and makes the values the user entered, and those the app calculated, stand out.

The changes are in the shared sections, so Settings > My Goals gains the same clarity. One small HealthCore rule writes energy as it's said in a sentence ("1,730 calories"), and another adds the build number to the version. Nothing changes in the data model, backups, Health sync or any calculation.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| While Apple Health connects, the page's buttons are disabled and nothing else shows. Back and Skip Setup still work. | A labelled progress indicator; Back is hidden and Skip Setup disabled until it finishes. | It looks like a crash. |
| The Apple Health page lists what's read and written. | It says what each is for. | People can decide whether to connect. |
| The Profile footer says the estimate holds until there's enough logged to learn it. | "Used to initially estimate your maintenance calories." | Shorter, and the detail isn't needed here. |
| Result sentences are plain text. | Goal weight, dates and daily goals in them are bold. | They're visibly the fields above and the app's answer. |
| "Maintenance is about 2,090 kcal a day, …" and two more sentences. | "Your maintenance is currently estimated to be about **2,090 calories** a day, from your profile." | One sentence, with the calculated value standing out. |
| Sentences say "kcal". | Sentences say "calories" (or kJ). | It's the word people use. |
| The welcome's Daily Goal has a footer about past days. | No footer there; My Goals keeps it. | There are no past days yet. |
| The Reminders footer starts with when a reminder is skipped. | It starts with when one is sent. | Easier to follow. |
| About shows "0.1.0" in TestFlight builds. | "0.1.0 (202612221930)". | A report names its build. |

### Background

- `HealthTracker/Onboarding/WelcomeView.swift`: `appleHealth`, `connectHealth()` and `isConnecting`, `skipSetup`, `weightGoal`.
- `HealthTracker/Settings/WeightGoalResultSection.swift` (sentences and `footnote`), `GoalSettingsSection.swift` (footer), `ProfileSettingsSection.swift` (footer), `WeightGoalSettingsSection.swift` (`CalorieGoalWarningRow`), `RemindersSettingsSection.swift` (footer), `AboutSettingsView.swift`.
- `EnergyUnit.format(kilocalories:)` in `HealthTracker/Shared/Units.swift` gives "1,730 kcal" and stays for figures. `SiriAnswers` already says "calories" in sentences.
- `BuildVersion` (HealthCore) formats the version. `AboutCommands` (Mac) compares `displayVersion` with `marketingVersion` to decide whether to use the standard panel, which already shows the build number.
- `docs/ui-text.md`: rule 11 and the Maintenance and Goal warnings entries quote the old text.

## Architectural Approach

```mermaid
graph TD
    HC[HealthCore: energy in a sentence, version with build] --> G[Goal sentences and footnote]
    HC --> V[Settings About, Mac About panel]
    W[Welcome: Apple Health text and progress] --> T[UI tests, evidence]
    G --> T
    V --> T
    T --> D[docs/ui-text.md, README]
```

### HealthCore rules
**Objective**: Put the two formatting rules where Linux tests them.

`EnergyUnit` gains a sentence form: grouped whole number and "calories" (singular for 1), or "kJ". It reuses what Siri's answers do if that can be shared without changing them. `BuildVersion.display` takes the build number as well: a valid commit wins, else a non-empty build number, else the version alone.

### Welcome: Apple Health
**Objective**: Say why to connect, and show that connecting is working.

The text becomes: "HealthTracker can read your weight and activity from Apple Health, to help manage your daily calorie goal. It can also write the weights and food you log back to Apple Health, so you can see them in other apps." While `isConnecting`, a `ProgressView` labelled "Connecting to Apple Health…", with a line saying it can take a minute, shows on the page. Back is hidden (which also stops the swipe), Skip Setup is disabled and the sheet can't be dismissed.

### Goal and profile text
**Objective**: Short sentences whose values stand out.

Result sentences keep their structure as single localisable strings and emphasise the interpolated values (goal weight, dates, daily goal) with a heavier weight, never colour alone. The maintenance footnote becomes one sentence for each source ("from your last 28 days", "from your profile") with the number emphasised, and nothing shows when there's no estimate. Result, warning and later-date sentences use the sentence form of energy. `GoalSettingsSection` takes whether to show its footer; the welcome passes no.

### Reminders and About
**Objective**: Say when reminders come, and name the build.

The Reminders footer becomes: "Reminders are sent when you haven’t logged that meal or your weight by the time you set. If you don’t open HealthTracker for 7 days, reminders stop until you come back.", with the number from `ReminderPlanner.windowDays`. Settings > About shows the version with the build number. The Mac's About panel shows it once, not twice.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Emphasis lost in localised interpolation**: Markdown around an interpolated value may show asterisks.
    - **Mitigation**: interpolate `Text` or `AttributedString` values rather than Markdown, and check the screenshots.
- **VoiceOver**: hiding Back mid-connection could strand focus.
    - **Mitigation**: announce the progress text; Back returns, or the next page opens, when it finishes.
</details>

<details>
<summary>Implementation Risks</summary>

- **UI tests match old text** ("kcal a day", "profile").
    - **Mitigation**: update them in the task that changes the text, and run `WelcomeTests`, `WeightGoalTests`, `SettingsTests`, `ReminderTests` and `AboutVersionTests` on a Mac VM.
</details>

## Success Criteria

### Primary Success Criteria
1. While Apple Health connects, the page shows labelled progress, and Back, Skip Setup and dismissal aren't available; afterwards the welcome moves on as before.
2. The Apple Health, Profile and Reminders text read as set out above.
3. Goal weight, dates, daily goal and maintenance stand out in their sentences, in the welcome and My Goals.
4. No sentence in the goal sections says "kcal" with calories chosen; with kJ chosen they say "kJ". Figures and rows still say "kcal".
5. The welcome's Daily Goal has no footer; My Goals keeps it.
6. Settings > About shows the build number in Release builds and the commit in Debug builds.

## Self Validation

1. `swift test` in `Packages/HealthCore` passes, including the new cases for the sentence form and `BuildVersion`.
2. `grep -rn "These numbers are estimates\|Progress is measured" HealthTracker/Settings` finds nothing. (Narrowed from `HealthTracker` during execution: the Weight screen’s tip, which this plan doesn’t change, explains trend weight in the same words.)
3. `scripts/mac-vm/run.sh build` passes without warnings; `ios --changed` and `macos --changed` pass.
4. Look at screenshots, on iPhone and Mac where the screen exists on both, light and dark: Apple Health while connecting, Profile, Weight Goal with a recommendation, My Goals, Reminders, About. States: connecting, recommendation, projection, and a warning. Sample data: the existing weight goal seeds.
5. Add the `ui-evidence` label once the code is final for iPad screenshots, re-run CI, and remove it after.

## Documentation

- `docs/ui-text.md`: rule 11 (energy in sentences), Maintenance and Goal warnings.
- `README.md`: the version line, and any goal text it quotes.
- `CLAUDE.md`: no change needed.

## Resource Requirements

### Development Skills
SwiftUI, Swift Testing, XCUITest.

### Technical Infrastructure
Linux for HealthCore; the Mac VMs or CI for the app.

## Notes

Not in scope: #346, changes to how maintenance or goals are calculated, and "kcal" in figures.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 001: HealthCore rules] --> 003[Task 003: Goal and profile text]
    001 --> 004[Task 004: Reminders and build number]
    002[Task 002: Apple Health page] --> 005[Task 005: Docs]
    003 --> 005
    004 --> 005
```

### ✅ Phase 1: Rules and the Apple Health Page
**Parallel Tasks:**
- ✔️ Task 001: Energy in sentences and the build number
- ✔️ Task 002: Apple Health page: purpose and progress

### ✅ Phase 2: Settings Text
**Parallel Tasks:**
- ✔️ Task 003: Goal and profile text (depends on: 001)
- ✔️ Task 004: Reminders text and build number (depends on: 001)

### ✅ Phase 3: Documentation
**Parallel Tasks:**
- ✔️ Task 005: Documentation (depends on: 002, 003, 004)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-22

### Results

- The welcome's Apple Health page says why it connects and shows progress until the first sync finishes. Back, Skip Setup and swiping the welcome away wait for it.
- Goal, maintenance and warning sentences say "calories" and stand their values out in bold. Figures, rows and fields keep "kcal".
- The Profile and Reminders footers are shorter, and the welcome's Daily Goal has no footer about past days.
- About shows the build number in TestFlight and Release builds, and the commit in Debug builds.
- Checks: 602 HealthCore tests on Linux; warning-free macOS and iPhone builds; 30 Mac UI tests; the iPhone UI tests of the changed classes, on the Mac VMs.

### Code Review

Failed: no certified review ran (`no-reviewer-candidate`). See Noteworthy Events.

### Noteworthy Events

- **Review gate.** Result: `kind` skipped, `action` continue. The reviewer session the gate starts had no permission to write its readiness file, and no other reviewer is installed. (The full JSON line isn't copied: it holds local account details.) A separate agent then reviewed the whole diff read-only and found no defects. It doesn't replace the gate. Its one note: the system permission sheet may cut off VoiceOver's "Connecting to Apple Health…" on a device, which the simulator can't show.
- Two iPhone tests in `WeightGoalTests` failed at first on the Mac VM: the helper's first drag closed the Settings sheet. They fail there without this change too, though `main` passes in CI. They now scroll down only.
- Self-validation step 2 was narrowed to `HealthTracker/Settings`: the Weight screen's tip uses the same words and isn't part of this plan.

### Necessary follow-ups

- On a device: connect Apple Health in the welcome with VoiceOver on.
- In a TestFlight build: check the build number in Settings > About and the Mac's About panel.

---
id: 59
summary: "Set a goal weight with an optional target date: recommend a daily calorie goal from an estimated maintenance (Mifflin-St Jeor until enough data, then learned from logged food, Active Energy and the weight trend), or project the date from today's calorie goal, with low-calorie and fast-pace warnings, shown in Settings, Trends, Weight, Today and the Apple Watch"
created: 2026-12-08
---

# Plan: Weight Goal and Calorie Recommendation

## Original Work Order

> **#239: Support setting a weight goal**
>
> Then, using the goal and date, recommend a number of calories per day to reach that. Or, set calories and then project the date.
>
> I don't know if age plays much of a factor, or learning from previous days to get better accuracy.
>
> We probably need minimum calorie warnings too.

(The issue has no comments.)

## Plan Clarifications

The user answered each question interactively on 2026-12-08. "Auto-resolved" rows were confirmed in the code, CLAUDE.md or README, or were proposed as defaults in the scope summary the user approved.

| Question | Answer |
| --- | --- |
| Goal weight + date → calories, calories → date, or both? | User (2026-12-08): both. A goal weight with an optional target date. With a date, the app recommends a daily calorie goal. Without one, it projects the date from today's calorie goal. |
| How is maintenance estimated? | User (2026-12-08): a formula to start, then learned from data. Mifflin-St Jeor (age, sex, height, weight) until there's enough logged data, then an estimate learned from logged food, Active Energy and the weight trend. |
| Where do age, sex and height come from? | User (2026-12-08): entered in Settings on any device, pre-filled from Health on iOS when Health is connected (date of birth, biological sex, height; new read permissions). |
| Does the recommendation change the daily calorie goal? | User (2026-12-08): no, it's a suggestion. Use This Goal sets today's calorie goal through `CalorieGoal.set`, undoably. Nothing changes until the user taps it. |
| What calories does "calories → date" use? | User (2026-12-08): today's daily calorie goal, plus typical Active Energy. Auto-resolved: Active Energy is added to the day's budget and is also subtracted in the learned maintenance, so it cancels. The daily change is the calorie goal minus base maintenance. |
| What triggers a warning? | User (2026-12-08): a calorie floor and a maximum pace. Below 1,200 kcal (female or sex not set) or 1,500 kcal (male), or a pace faster than 1% of body weight per week (losing or gaining). Warnings never block saving. They show on the recommendation, on the projection, and on Settings' Daily Goal field. |
| Where does the goal appear besides Settings? | User (2026-12-08): the Trends weight chart (goal line, projected date), the Weight screen (goal, amount to go, projected date), Today (a goal row), and the Apple Watch's weight screen. |
| Lose only, or gain too? | User (2026-12-08): both. A goal below the trend weight means a deficit; above it, a surplus. |
| What happens when the goal is reached or the date passes? | User (2026-12-08): status plus a maintenance offer. "Goal reached" suggests a maintenance calorie goal (Use This Goal). "Target date passed" shows a fresh projection from today's calorie goal. The goal stays until the user changes or clears it. |
| Keep a history of weight goals? | User (2026-12-08): no, only the current goal. Changing or clearing it replaces it, undoably. The chart draws the current goal as a flat line. |
| Formula details? | Auto-resolved (approved scope): Mifflin-St Jeor resting energy × 1.2 (sedentary). The day's Active Energy is already added back to Today's budget (`RemainingCalories.compute`), so a higher activity factor would count exercise twice. Sex "not set" uses the midpoint of the male (+5) and female (−161) constants (−78). Weight is the current trend weight. |
| Learned estimate details? | Auto-resolved (approved scope): over the last 28 complete days, base maintenance = mean daily (logged food − Active Energy) − (trend weight change in kg × 7,700 kcal/kg) ÷ days. It's used only when at least 21 of those days have food logged and weigh-ins span at least 14 days. Otherwise the formula is used. Settings says which estimate is in use. |
| What if neither estimate is available (no profile, not enough data)? | Auto-resolved: no recommendation or projection. Settings says what's missing ("Add your birth date, sex and height, or keep logging food and weight for a few weeks"). The goal weight itself can still be saved and shown. |
| Is a Mac menu command needed? | Auto-resolved: no. The daily calorie goal has no menu command today and is set in Settings (⌘,). The weight goal and profile live in the same Settings tab, and every change is undoable through `ModelContext.edit(undoManager:_:)`. |
| Out of scope? | User approved the scope (2026-12-08): Siri and Shortcuts, reminders, changing the calorie goal automatically, goal history, and macro targets. |
| Refinement: how is the goal's direction known once the trend passes the goal? | User (2026-12-08, refinement): store the start weight. `WeightGoal` keeps `startKilograms` (the trend weight when the goal is set or changed). The direction is goal vs start. Reaching or passing the goal in that direction (or coming within 0.5 kg) is Goal reached, so the planner never flips to the opposite direction. Screens can show progress from the start. |
| Refinement: which unit does the profile's height use? | User (2026-12-08, refinement): it follows the body weight unit. cm when weight is kg, ft + in when it's lb. Stored in cm. No new preference. |
| Refinement: does the Trends weight chart's y-axis always include the goal? | User (2026-12-08, refinement): yes, always. The goal line is always visible, even if a distant goal flattens the trend. |
| Refinement: which Settings tab? | Auto-resolved (refinement): there's no Goals tab. `GoalSettingsSection` is in the General tab (`SettingsView.swift`), so the Weight Goal and Profile sections go there, after it. |
| Refinement: projection with no calorie goal set? | Auto-resolved (refinement): no projection. Settings says to set a daily goal, or to add a target date for a recommendation. |
| Refinement: Health's biological sex "other" or not set? | Auto-resolved (refinement): Fill from Health maps it to Not Set. |
| Is backwards compatibility needed? | User approved the scope (2026-12-08): nothing beyond the project's usual rules. The schema change is additive (new `SchemaV13`), the backup gains optional fields without a format version bump, older backups keep restoring, and the new `WatchSnapshot` fields are optional, so an older snapshot still decodes. |

## Executive Summary

HealthTracker tracks calories against a daily goal and shows a smoothed weight trend, but the user can't say where their weight should go or by when. This plan adds a single **weight goal** (a goal weight and an optional target date) and connects it to the existing calorie goal. With a date, the app recommends a daily calorie goal, and the user applies it with one undoable Use This Goal. Without one, the app projects the date the goal is reached by eating to today's calorie goal.

Both directions need an estimate of the user's **base maintenance**: the calories that hold their weight, not counting exercise, because the app already adds each day's Active Energy back to the budget. Until there's enough data, the estimate comes from Mifflin-St Jeor, using a birth date, sex and height entered in Settings (pre-filled from Apple Health on iOS). Once the user has a few weeks of logged food and weigh-ins, the estimate is learned from their own data instead. It compares what they ate (minus Active Energy) with how their weight trend moved. This answers the issue's question about age (it matters for the formula) and learning (it takes over as soon as the data supports it).

Warnings flag a daily goal below a safe floor or a pace above 1% of body weight per week, without blocking anything. The goal and its projection appear on the Trends weight chart, the Weight screen, Today and the Apple Watch. All the maths lives in HealthCore and is tested on Linux. Storage adds two small synced models in a new schema version, with matching backup fields.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Only a daily calorie goal, typed by hand | A goal weight with an optional target date, plus a recommended daily goal applied with Use This Goal | The user wants the app to work out the calories |
| No projection of when a weight is reached | Projected date from today's calorie goal, when there's no target date | The issue's "set calories and then project the date" |
| No age, sex or height anywhere | A profile in Settings (birth date, sex, height), synced and backed up, pre-filled from Health on iOS | The formula needs them, and the Mac has no HealthKit |
| `WeightSeries` smooths the trend but nothing estimates maintenance or rate | HealthCore estimates base maintenance (formula, else learned) and the daily energy change | The core of the recommendation, testable on Linux |
| No warnings about low goals | Floor (1,200 / 1,500 kcal) and pace (1% of body weight per week) warnings on the recommendation, the projection and the Daily Goal field | The issue's minimum calorie warnings |
| Trends' weight chart, Weight, Today and the watch know nothing of a goal | Goal line and projected date on the chart; goal, amount to go and date on Weight, Today and the watch | Show progress where weight is already shown |
| Latest schema is `SchemaV12` | `SchemaV13` adds `WeightGoal` (with its start weight) and `UserProfile`, with a lightweight migration stage | Persist the goal and profile through iCloud |

### Background

- **Calorie goal.** `CalorieGoal` (`SchemaV12.swift`) records "this goal applies from this day on". Write it only through `CalorieGoal.set(kilocalories:from:timeZone:in:)` inside `ModelContext.edit(undoManager:_:)` ("Set Goal"). `GoalSettingsSection` (`HealthTracker/Settings/GoalSettingsSection.swift`) has the Daily Goal field (saved when the field loses focus, on Return, and when Settings closes, plan 52) and Goal History.
- **Budget.** `RemainingCalories.compute(goal:eaten:active:)` = goal − eaten + Active Energy (`Daily/DailyCalculations.swift`). Its comment says the goal already assumes resting energy. So a recommended goal is base maintenance ± the daily change, and exercise is earned back on top.
- **Weight trend.** `WeightSeries` (`Trends/WeightTrend.swift`) is a time-weighted EMA (`smoothing = 0.1`, daily averages, `1 − 0.9^d`). Its per-day `smoothed` values and `trend(on:)` are private today. `TrendReport.make` builds `.weight`. Nothing estimates a rate of change.
- **Weights and units.** `WeightEntry.kilograms` is always in kg. `BodyWeightUnit` and `EnergyUnit` are display preferences (`HealthTracker/Shared/Units.swift`), mirrored through `PreferenceMirror` and never in the backup.
- **Active Energy.** `DailyActivity` stores `activeKilocalories` per day, written by `DailyActivityStore.upsert`. There's no resting energy. `DailyActivityStore.activity(from:through:in:)` reads a range.
- **HealthKit.** Only `HealthKitGateway` imports HealthKit. It reads body mass, food and Active Energy. `requestAuthorization` maps everything through quantity types, so date of birth and biological sex (characteristic types) and height need a new read path.
- **Watch.** `WatchSnapshot` (`HealthCore/Watch/`) already carries `goalKilocalories`, `weightUnit` and `latestWeight`. The watch keeps no store, and `HealthTrackerWatch/WeightLogView.swift` is its weight screen.
- **Storage rules.** CloudKit-compatible models (no unique attributes, everything optional or defaulted). Every schema change adds a `VersionedSchema` listed in `HealthStoreMigrationPlan`, extends `HealthBackup` with optional fields mapped in `BackupExporter` and `BackupRestorer`, and is listed in `BackupTests.theBackupCoversEveryStoredProperty`. User-edited models get their stored properties in `UndoableModels.swift` (`ModelUndoTests.undoCoversEveryStoredProperty`).

## Architectural Approach

```mermaid
flowchart TD
    P[UserProfile: birth date, sex, height] --> M
    W[Weigh-ins → WeightSeries trend] --> M
    F[Logged food per day] --> M
    A[Active Energy per day] --> M
    M[MaintenanceEstimator: learned if enough data, else Mifflin-St Jeor × 1.2] --> G
    WG[WeightGoal: goal kg, optional date] --> G
    CG[Today's CalorieGoal] --> G
    G[WeightGoalPlanner] -->|date set| R[Recommended daily goal + warnings]
    G -->|no date| J[Projected date + warnings]
    G -->|reached| X[Goal reached + maintenance suggestion]
    R --> UI[Settings · Trends · Weight · Today · Watch]
    J --> UI
    X --> UI
    R -->|Use This Goal| CS[CalorieGoal.set, undoable]
```

### HealthCore: maintenance, planning and warnings

**Objective**: Put every calculation in HealthCore so it's tested on Linux, and so every screen shows the same numbers.

- A new `Goals/` folder in HealthCore holds the pure types. `WeightGoalRecord` is the goal and start weights in kg with an optional target day. `BodyProfile` holds an optional birth date, sex (female, male, not set) and height in cm.
- `MaintenanceEstimator` returns a base maintenance in kcal/day and its source (`.learned` or `.formula`), or nil with the reason (missing profile fields, too little data).
  - **Learned.** Over the 28 complete days before today: the mean of (logged food − Active Energy) over days with food logged, minus the trend's change over the window × 7,700 kcal/kg ÷ the days it spans. It applies only with at least 21 logged days and weigh-ins spanning at least 14 days of the window. A day with no Active Energy record counts as 0.
  - **Formula.** Mifflin-St Jeor resting energy (10 × kg + 6.25 × cm − 5 × age + s, where s is +5 male, −161 female, −78 not set) × 1.2, using the current trend weight and age on today's date.
  - The learned estimate is preferred whenever it applies.
- `WeightSeries` exposes the trend weight on a day (it already computes it privately), so the estimator and the planner use the chart's own smoothing instead of a second one.
- `WeightGoalPlanner` takes the goal, the current trend weight, the maintenance estimate, today's calorie goal and today. It returns one of these:
  - **Recommendation** (target date set and in the future): daily change = (goal − trend) × 7,700 ÷ days left; recommended goal = maintenance + daily change, rounded to the nearest 10 kcal.
  - **Projection** (no target date, or the date has passed; needs today's calorie goal, otherwise Unavailable with "set a daily goal"): daily change = calorie goal − maintenance. If the sign moves away from the goal, or it's zero, the result says "not moving towards the goal" with no date. Otherwise the date is today + (goal − trend) × 7,700 ÷ daily change.
  - **Reached**: the trend is within 0.5 kg of the goal, or has passed it in the goal's direction. The direction comes from the stored start weight (goal below start = losing), so passing the goal never turns it into the opposite goal. The result carries maintenance as the suggested goal.
  - **Unavailable**: no trend weight or no maintenance estimate, with the reason.
  - It also reports whether the target date has passed and the weight still to go.
- `CalorieGoalWarning` rules return zero or more warnings for a daily goal: **below floor** (1,200 kcal, or 1,500 when sex is male) and **fast pace** (the implied weekly change exceeds 1% of trend weight, losing or gaining; implied change = (goal − maintenance) × 7 ÷ 7,700). They apply to the recommendation, the projection's calorie goal, and the Daily Goal field. The floor needs no maintenance; the pace needs one.
- The constants (7,700 kcal/kg, 28/21/14 days, 1.2, floors, 1%, 0.5 kg) are named in one place, and each has a comment saying where it comes from.

### HealthStore: models, helpers, migration and backup

**Objective**: Persist the goal and profile through iCloud and backups, following the project's storage rules.

- `SchemaV13` copies `SchemaV12` and adds two models. All properties are optional or defaulted, with no unique attributes.
  - `WeightGoal`: `goalKilograms`, `startKilograms` (the trend weight when the goal was set or last changed; see Plan Clarifications), optional `targetDay` with `timeZoneIdentifier`, `createdAt`, `updatedAt`.
  - `UserProfile`: optional `birthDate`, `sexRaw`, `heightCentimetres`, plus `updatedAt`.
  - A `.lightweight` stage from V12 to V13 goes in `HealthStoreMigrationPlan`, and the typealiases move to V13.
- Single-record helpers, following `DailyActivityStore.upsert`. Reads pick one record consistently when sync makes duplicates (latest `updatedAt`, then oldest `createdAt`). Writes update that record and delete the duplicates.
  - `WeightGoal.current(in:)`, `WeightGoal.set(goalKilograms:targetDay:timeZone:in:)` and `WeightGoal.clear(in:)`.
  - `UserProfile.current(in:)` and `UserProfile.update(...)`.
  - Use This Goal calls `CalorieGoal.set` for today.
  - All are called inside `ModelContext.edit(undoManager:_:)` with names from `docs/ui-text.md` ("Set Weight Goal", "Clear Weight Goal", "Update Profile", "Set Goal").
- Both models' stored properties go in `UndoableModels.swift`.
- A store-side loader assembles the planner's inputs (trend from weigh-ins, the last 28 days' food totals and Active Energy, profile, goal, today's calorie goal) and returns the planner's result. Settings, Weight, Today, Trends and the watch snapshot all call it, so the numbers match everywhere. Daily food totals stay computed, never stored.
- Backup: `HealthBackup` gains optional `weightGoal` and `userProfile`, mapped in `BackupExporter` and `BackupRestorer` and listed in `BackupTests.theBackupCoversEveryStoredProperty`. `currentFormatVersion` stays 2. Restore replaces them like other app records, a backup without them restores as no goal and no profile, and Fresh Start empties them. `docs/backup-format.md` gets both fields. They aren't recipe data, so `SharedRecipe` is unaffected.

### Health pre-fill (iOS only)

**Objective**: Save iPhone users typing what Health already knows, without breaking the HealthKit boundaries.

- `HealthKitGateway` adds read access to date of birth, biological sex and the latest height. These need a characteristic-type read path next to the quantity-type mapping. HealthSync exposes them as a plain profile value, with no HealthKit types outside the gateway.
- Settings' profile section shows **Fill from Health** on iOS when Health is connected. It reads the values and fills only empty fields. Biological sex "other" or unset maps to Not Set. It never overwrites values the user typed, and it never writes the profile to Health.
- The new read permissions go in the authorization request and the usage description, worded per `docs/ui-text.md`. The macOS build is unaffected (HealthSync stays iOS-only, `#if os(iOS)`).

### Settings: Weight Goal and Profile

**Objective**: Set the goal and profile, and see the recommendation or projection, next to the existing Daily Goal.

- A **Weight Goal** section in the General Settings tab, after `GoalSettingsSection`. It shows the goal weight in the user's `BodyWeightUnit`, an optional target date (a toggle plus a date picker, from tomorrow on), and **Clear Weight Goal**. Setting or changing the goal weight records the current trend weight as `startKilograms`; changing only the date keeps it. It saves the way the Daily Goal field does since plan 52: when a field loses focus, on Return on the Mac, and when Settings closes.
- Below the fields, the planner's result:
  - the recommended goal, with **Use This Goal** and any warnings;
  - or the projected date (or "not moving towards your goal at your current goal"), with warnings on today's goal;
  - or "Goal reached" with the suggested maintenance and Use This Goal;
  - or what's missing.
  - A footnote says which maintenance estimate is in use ("From your last 28 days" or "Estimated from your profile") and its value.
- A **Profile** section has birth date, sex (Female, Male, Not Set) and height in cm, or ft + in when the body weight unit is lb (stored in cm). On iOS it adds Fill from Health.
- The Daily Goal field shows the floor warning, and the pace warning when maintenance is known, below the field.
- On iOS a toolbar or button that presents a sheet follows the `.observes(sheet == nil)` rule. No new sheets are expected.

### Goal display: Trends, Weight, Today, Apple Watch

**Objective**: Show progress where weight and calories are already shown, drawing only what the planner returns.

- **Trends.** `TrendReport`'s weight section gains an optional goal (kg). Trends' weight chart draws it as a dashed horizontal rule labelled "Goal". `TrendsInspector` and the weight card summary show the projected or target date and the weight to go. The y-axis domain always includes the goal (Plan Clarifications), replacing today's `.automatic(includesZero: false)` with a domain over the data and the goal.
- **Weight.** A header row at the top of `WeightView` shows the goal, the weight to go (trend − goal, in the user's unit) and the date (target or projected), or "Goal reached". It's hidden when there's no goal.
- **Today.** A "Weight Goal" row in `DaySummarySections`, on Today only, shows the weight to go and the date, or "Goal reached". It's hidden when there's no goal. It isn't shown on Trends' read-only day summaries. The Today inspector shows the same text.
- **Apple Watch.** `WatchSnapshot` gains optional `goalKilograms`, `weightToGoKilograms` and `goalDate` (target or projected) plus a reached flag, built on the iPhone by the same loader in `WatchLogging.swift`. The watch's weight screen (`WeightLogView`, next to `LatestWeightLine`) shows a line such as "2.4 kg to go · Mar 12". Older snapshots decode with the fields nil. The watch never computes or writes the goal.
- Wording, units and date formats follow `docs/ui-text.md`. New glossary terms (Weight Goal, Goal Weight, Target Date, Projected Date, Maintenance, Use This Goal, Goal Reached) are added there.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Learned estimate swings with noisy data** (unlogged meals, water weight): partial logging inflates maintenance.
    - **Mitigation**: Use the EMA trend (not raw weigh-ins) and require 21 of 28 days logged and 14 days of weigh-ins. Average only logged days. Show which estimate is in use. HealthCore tests cover sparse, gappy and noisy fixtures.
- **Projection to infinity or the past**: a calorie goal at or past maintenance in the wrong direction gives no finite date.
    - **Mitigation**: The planner returns an explicit "not moving towards the goal" case, never a date. Very distant dates (over 2 years) show as "more than 2 years". Tests cover zero, wrong-sign and tiny daily changes.
- **Sync duplicates of single-record models**: two devices set a goal offline.
    - **Mitigation**: Consistent read rule and duplicate-deleting writes, as `DailyActivityStore` does. HealthStore tests insert duplicates.
- **HealthKit characteristic reads throw** when unauthorised or unset.
    - **Mitigation**: The gateway maps errors to nil fields. Fill from Health fills what it can and says nothing more. HealthSync tests use the fake gateway.
</details>

<details>
<summary>Implementation Risks</summary>

- **Medical overreach**: recommendations can look like advice.
    - **Mitigation**: Warnings, never blocks. Wording stays factual ("This is below 1,200 kcal a day"). A short footnote says the numbers are estimates. Nothing auto-applies.
- **Scope across many screens**: Settings, Trends, Weight, Today and the watch.
    - **Mitigation**: One HealthStore loader and one HealthCore planner. Screens only draw the result.
- **Mac Settings saving**: plan 52's focus-loss saving and the `.observes` sheet rule (issue #34).
    - **Mitigation**: Reuse `GoalSettingsSection`'s saving pattern. UI tests on both platforms set, change and clear the goal.
- **Build warnings fail CI.**
    - **Mitigation**: Warning-free code, checked with `scripts/mac-vm/run.sh build`.
</details>

<details>
<summary>Integration Risks</summary>

- **Backup or restore regressions.**
    - **Mitigation**: Optional fields, a coverage test, and the existing version-1 and version-2 fixtures kept passing. A new fixture or round-trip test includes a goal and profile.
- **Watch and iPhone out of step.**
    - **Mitigation**: The fields are optional, and both decoding directions are tested in HealthCore.
</details>

## Success Criteria

### Primary Success Criteria

1. In Settings on iOS and macOS, a user can set a goal weight with a target date and see a recommended daily goal. Use This Goal sets today's calorie goal, and Undo reverts it.
2. With no target date, Settings, Weight, Today, Trends and the watch show the same projected date from today's calorie goal. Changing the calorie goal updates it.
3. Maintenance comes from the learned estimate when 21 of the last 28 days have food logged and weigh-ins span 14 days, and from Mifflin-St Jeor × 1.2 otherwise. Settings says which. With neither available, it says what's missing.
4. Below-floor and fast-pace warnings appear on the recommendation, the projection and the Daily Goal field, and never block saving.
5. Reaching the goal shows "Goal reached" with a maintenance suggestion. A passed target date shows a fresh projection.
6. Profile fields save on any device, sync, back up and restore. On iOS with Health connected, Fill from Health fills empty fields from date of birth, biological sex and height.
7. The goal and profile survive a backup round trip, older backups restore with no goal, and every existing backup fixture passes.
8. HealthCore tests on Linux cover the estimator, planner, warnings and snapshot decoding. HealthStore, HealthSync and backup tests pass on a Mac. CI passes with no build warnings.
9. Screenshots of every new or changed screen (Settings' Weight Goal and Profile, Trends' weight chart, Weight, Today, the watch's weight screen where it can be captured) on iOS and macOS meet the Demo Readiness checklist in `POST_EXECUTION.md`, in the PR description.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` on Linux and confirm the new suites pass. Expected suites: maintenance estimator, goal planner, warnings, `WeightSeries` trend-on-day, snapshot encoding and decoding.
2. In HealthCore tests, check fixed fixtures against hand-checked expectations. Write a small script to compute the numbers rather than doing the arithmetic by hand.
   - A 35-year-old woman, 165 cm, 70 kg trend → formula maintenance ≈ 1,674 kcal/day ((700 + 1,031.25 − 175 − 161) × 1.2 = 1,674.3).
   - A 28-day fixture eating 2,000 kcal with 300 kcal Active Energy whose trend falls 1 kg → learned maintenance ≈ 1,975 kcal/day.
   - A projection where the calorie goal is above maintenance while losing → "not moving towards the goal".
3. Run `scripts/mac-vm/run.sh packages` (HealthStore, HealthSync and HealthIntents tests), then `scripts/mac-vm/run.sh build`. Confirm no warnings. If it exits 75, push and rely on CI.
4. Run `scripts/mac-vm/run.sh ios --changed` and `macos --changed`. Confirm the new or changed gate tests pass:
   - setting a goal with a date and pressing Use This Goal, which changes Today's Goal row and Undo reverts;
   - clearing the goal;
   - entering a profile;
   - the floor warning appearing for a low Daily Goal.
5. Add `testEvidence…` UI tests that seed realistic sample data and capture screenshots on iOS and macOS. Switch light and dark in place with `setAppearance(_:in:)`; keep larger text as a launch argument. The seed is about six weeks of meals and weigh-ins trending from 82 to 79 kg, a goal of 75 kg, and a profile. Capture:
   - Settings' Weight Goal with the recommendation, and with a floor warning;
   - Settings' Weight Goal with no target date (projection), and with nothing available (missing profile, little data);
   - Settings' Weight Goal at "Goal reached";
   - the Profile section;
   - Trends' weight chart with the goal line;
   - the Weight header;
   - Today's Weight Goal row.
6. Record a short video of setting a goal with a date, pressing Use This Goal, seeing Today update, and undoing, on iOS and on macOS.
7. Check the watch snapshot fields in the macOS HealthStore job's `WatchLogging` tests. CI runs no watch simulator, so watch UI screenshots are not required; say so in the PR.
8. Back up a store with a goal and profile, restore it into an empty store, and confirm both come back (HealthStore backup tests). Confirm the version-1 and version-2 fixtures still pass.
9. Fill from Health: test it against the HealthSync fake gateway. Note in the PR that real Health reads are unverified until tried on a device.
10. Add the PR's screenshots and video per `POST_EXECUTION.md`. If a changed screen's test class didn't change, add the `ui-evidence` label and re-run.

## Documentation

Yes, this plan updates documentation:

- **README.md**: a "Weight goal" feature section (goal, recommendation, projection, how maintenance is estimated, warnings, where it appears). "Data model" gains `WeightGoal` and `UserProfile`. "Health integration" covers the new read-only characteristic and height permissions. "Backup and export" covers the two new fields. "Apple Watch" covers the goal line.
- **docs/backup-format.md**: `weightGoal` and `userProfile`.
- **docs/ui-text.md**: glossary entries for the new terms and the warning wording.
- **CLAUDE.md**: one convention line. "Weight goal maths (maintenance estimate, recommendation, projection, warnings) lives in HealthCore's goal planner; write the goal and profile only through their HealthStore helpers; screens only draw the planner's result."
- **`.github/scripts/ui-test-selection.sh`**: map any new UI test class or feature folder.

## Resource Requirements

### Development Skills

- Swift, SwiftUI (iOS and macOS Settings, Swift Charts rule marks), SwiftData with CloudKit constraints and versioned schemas.
- HealthKit characteristic and quantity reads within the gateway pattern.
- Basic energy-balance maths (Mifflin-St Jeor, energy density of weight change) and EMA trends.

### Technical Infrastructure

- Linux VM for HealthCore tests. Mac VMs (`scripts/mac-vm/run.sh`) and GitHub Actions for HealthStore, HealthSync, app builds and UI tests.
- No new dependencies and no new bundled data.

## Integration Strategy

- Builds on plan 52's Daily Goal section (General Settings tab) and saving pattern, plan 9's `TrendReport` and `WeightSeries`, plan 27/46/47's watch snapshot, and plan 4's HealthKit gateway.
- The one HealthStore loader is the only way screens get goal results, so later features (such as Siri answers) can reuse it.

## Notes

- Out of scope: Siri and Shortcuts answers about the goal, reminders, changing the calorie goal automatically over time, goal history, macro targets, and writing the profile to Health.
- 7,700 kcal/kg is the common approximation for body weight change. It's a named constant with a comment, not a setting.
- The numbers are estimates. The UI says so once in Settings and avoids advice-like wording.

### Change Log

- 2026-12-08: Plan created with interactive clarifications.
- 2026-12-08 (refinement): Added `startKilograms` so a goal keeps its direction and Goal reached is detected after passing the goal. Height follows the body weight unit. The Trends y-axis always includes the goal. Corrected the Settings tab (General, not Goals). Named the watch's `LatestWeightLine` as the goal line's place. Added the "no calorie goal" projection case and the Health sex mapping.

## Execution Blueprint

### Dependency Diagram

```mermaid
graph TD
    001[Task 1: Maintenance estimator] --> 002[Task 2: Planner, warnings, carriers]
    001 --> 003[Task 3: SchemaV13 and helpers]
    001 --> 006[Task 6: Health profile reads]
    003 --> 004[Task 4: Backup fields]
    002 --> 005[Task 5: Goal loader]
    003 --> 005
    005 --> 007[Task 7: Settings Weight Goal]
    005 --> 009[Task 9: Trends and Weight]
    003 --> 008[Task 8: Settings Profile]
    006 --> 008
    007 --> 008
    005 --> 010[Task 10: Today and watch]
    009 --> 010
    007 --> 011[Task 11: UI tests]
    008 --> 011
    009 --> 011
    010 --> 011
    007 --> 012[Task 12: Documentation]
    008 --> 012
    009 --> 012
    010 --> 012
```

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: HealthCore maintenance
**Parallel Tasks:**
- ✔️ Task 001: Goal types, trend-on-day and MaintenanceEstimator

### ✅ Phase 2: Planner, storage and Health reads
**Parallel Tasks:**
- ✔️ Task 002: WeightGoalPlanner, warnings and display carriers (depends on: 001)
- ✔️ Task 003: SchemaV13 with WeightGoal and UserProfile (depends on: 001)
- ✔️ Task 006: HealthSync profile reads (depends on: 001)

### ✅ Phase 3: Backup and loader
**Parallel Tasks:**
- ✔️ Task 004: Backup weightGoal and userProfile (depends on: 003)
- ✔️ Task 005: Goal loader, Trends goal and watch snapshot (depends on: 002, 003)

### ✅ Phase 4: Settings goal and Trends/Weight
**Parallel Tasks:**
- ✔️ Task 007: Settings Weight Goal and Daily Goal warnings (depends on: 005)
- ✔️ Task 009: Trends goal line and Weight header (depends on: 005)

### ✅ Phase 5: Profile, Today and watch
**Parallel Tasks:**
- ✔️ Task 008: Settings Profile with Fill from Health (depends on: 003, 006, 007)
- ✔️ Task 010: Today row and watch line (depends on: 005, 009)

### ✅ Phase 6: Tests and docs
**Parallel Tasks:**
- ✔️ Task 011: Weight goal UI tests (depends on: 007, 008, 009, 010)
- ✔️ Task 012: Documentation (depends on: 007, 008, 009, 010)

### Post-phase Actions

### Execution Summary
- Total Phases: 6
- Total Tasks: 12

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-09

### Results
All 12 tasks in 6 phases are complete. HealthCore has the goal maths (`MaintenanceEstimator`, `WeightGoalPlanner`, `CalorieGoalWarning`, `WeightGoalText`, height conversion), with 409 Linux tests passing. HealthStore adds `SchemaV13` (`WeightGoal`, `UserProfile`), their helpers and undo, the backup fields, and the `WeightGoalStatus` loader. HealthSync reads date of birth, sex and height. The app shows the goal in Settings (Weight Goal, Profile, Daily Goal warnings), Trends, Weight, Today and the Apple Watch. `WeightGoalTests` adds 4 gate and 5 evidence UI tests. The README, CLAUDE.md and docs/ui-text.md are updated.

Verified on a Mac VM: `build` (iOS and macOS, no warnings), `packages` (HealthStore 176, HealthSync 39, others pass), and iOS UI tests for WeightGoalTests, TodayTests and TrendsTests (20 tests, 0 failures).

### Noteworthy Events
- Code review gate result (verbatim):
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. The command was blocked before it ran: Claude Code asks for approval before a shell command creates or changes files in this workspace, and that approval wasn't given here.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:3d78a704-a7b7-49df-a1d4-a1c10cb6cde6\\n' > strikethroo-readiness.txt\n```\n\n`printf` writes exactly `strikethroo-readiness:3d78a704-a7b7-49df-a1d4-a1c10cb6cde6` and one trailing newline, with no extra bytes.\n\nI didn't try a workaround like `tee`, because that would get around the same approval check. If you approve the write, or allow file writes in this workspace through `/permissions`, I'll run the command again and check the exact bytes with `od -c`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. The command was blocked before it ran: Claude Code asks for approval before a shell command creates or changes files in this workspace, and that approval wasn't given here. This is the command I tried: ```bash printf 'strikethroo-readiness:3d78a704-a7b7-49df-a1d4-a1c10cb6cde6\\n' > strikethroo-readiness.txt ``` `printf` writes exactly `strikethroo-readiness:3d78a704-a7b7-49df-a1d4-a1c10cb6cde6` and one trailing newline, with no extra bytes. I didn't try a workaround like `tee`, because that would get around the same approval check. If you approve the write, or allow file writes in this workspace through `/permissions`, I'll run the command again and check the exact bytes with `od -c`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- The gate couldn't start a clean reviewer session, so no certified review exists. In its place, an independent reviewer agent read the cumulative diff. It found four issues, all fixed in commit "fix(goals): keep the learned estimate and goal direction stable":
  - **High:** a gap in weigh-ins before the window inflated the learned maintenance (one old weigh-in gave 4,950 kcal instead of 2,200). Fixed with `GoalConstants.learningStartWeighInLookbackDays` and a test.
  - **Medium:** a goal saved before any weigh-in used today's trend as its start, so passing the goal turned it into a reverse goal. Fixed with `WeightGoalStatus.startFallback` and a HealthStore test.
  - **Low/medium:** Settings read all food history. It now reads only the learning window.
  - **Low:** Today and Trends didn't refresh after profile or past-day changes. Their refresh keys now cover the profile, and Today's covers the window.
- macOS UI tests that open Settings are unreliable on the Mac VMs ("Unable to find hit point for ScrollView"). The same failures happen on main there (`DeveloperSettingsUITests.testSampleDataScreensInDarkMode`, `TodayTests.testGoalSavesOnlyChanges`), while main's CI passes them. Four WeightGoalTests failed on macOS on the VM for this reason. They are left to CI.
- The warning copy was made factual (no "usually advised"), and "Fill from Health" became "Fill from Apple Health", per docs/ui-text.md.

### Necessary follow-ups
- Confirm the macOS UI tests (WeightGoalTests, DeveloperSettingsUITests, TodayTests) on CI.
- Add the PR's screenshots from CI's `ui-media` artifact (POST_EXECUTION).
- Real Apple Health reads (date of birth, sex, height, and the permission sheet) need checking on a device.

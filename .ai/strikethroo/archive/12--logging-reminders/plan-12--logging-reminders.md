---
id: 12
summary: "Optional iOS notifications that remind the user to log Breakfast, Lunch, Dinner and their weight, skipped when that day's meal or weight is already logged"
created: 2026-12-04
---

# Plan: Logging Reminders

## Original Work Order

> Add optional logging reminders that send a notification

## Plan Clarifications

| Question | Answer |
| --- | --- |
| What do the reminders cover? | User: meals and weight. Separate reminders for Breakfast, Lunch and Dinner, plus a daily weigh-in reminder. Snack has none. |
| When does a reminder fire? | User: only if not yet logged. At its time, unless that meal or that day's weight is already logged. |
| Which devices get reminders, and are settings shared? | User: iPhone only, local. The iOS app (iPhone and iPad) has the settings and sends the notifications. The Mac has no reminder settings, so the user isn't notified twice. |
| What does tapping a reminder do? | User: a meal reminder opens Add Food for today's meal of that type. The weight reminder opens the new weight form. Notifications have no action buttons. |
| What are the defaults? | User: every reminder starts off. Times are pre-filled and editable (Breakfast 9:00, Lunch 13:00, Dinner 19:00, Weight 8:00), and each reminder fires every day once it's on. There's no choice of weekdays. Permission is asked when the first reminder is turned on. |
| Where are the settings stored, and is backwards compatibility needed? | User: in the device's `UserDefaults`, like the units preferences. No SwiftData schema change, no iCloud sync and no backup change, so no compatibility work is needed. A restore or a new phone starts with reminders off. |
| Approved scope (approval gate) | User approved: iOS only; four optional daily reminders with the times above; permission asked on first use, with a denied state that links to iOS Settings; skipped when already logged, with one-off notifications for the next 7 days re-planned at launch, on foreground and on data changes (including iCloud and Health imports); if the app isn't opened for 7 days, reminders stop until it is; tapping opens Add Food or the weight form; rules in HealthCore, `UNUserNotificationCenter` in the app; `UserDefaults` storage. |
| If the user turns notifications off in iOS Settings while reminders are on, what happens? (refinement) | User: keep the switches and times as set and schedule nothing. The section says notifications are off, with an Open Settings button. Reminders resume when permission returns. |
| Does a reminder that fires while the app is on screen show? (refinement) | User: yes, as the same banner, and tapping it works the same way. |
| Which meal does a meal reminder's Add Food use? (refinement) | Auto-resolved from `LogAgainRule.target` in HealthCore's `QuickLogging`: the latest of today's meals of that type, else a new meal of that type timestamped when the food is saved. `EntryForm` currently needs an existing `Meal`, so it gains a "new meal of this type on save" mode. |
| Which window handles a reminder tap on an iPad with several windows? (refinement) | Assumption: the window iOS brings forward for the notification response (the active scene). Only that window opens the form. Rationale: it's the one the user sees after tapping. |
| Should a UI test check that the Mac has no Reminders tab? (refinement) | Auto-resolved: no. That's guarded by keeping reminder code iOS-only (Self Validation step 3), so a Mac UI test was extra scope and was removed. |

## Executive Summary

HealthTracker only works if the user remembers to log. This plan adds optional reminders on iOS: a notification at a chosen time for Breakfast, Lunch, Dinner and a daily weigh-in, each turned on separately in a new Settings > Reminders section. A reminder is only useful when something is missing, so it's skipped when that meal already has a food in it or the day already has a weight. Tapping a reminder goes straight to where the user logs: Add Food for today's meal, or the new weight form.

Local notifications can't check the app's data when they fire, so the app plans them ahead. It schedules one-off notifications for the next 7 days, leaves out the ones already satisfied, and re-plans whenever the data or the settings change, when the app starts and when it comes to the foreground. Planning is a pure function in HealthCore (settings, today's logged state and the clock in; a list of notifications out), so the skip rules are tested on Linux. The iOS app only hands that list to `UNUserNotificationCenter` and routes taps.

Settings stay on the device in `UserDefaults`. Reminders are about this phone, so they aren't synced or backed up, and nothing in the SwiftData schema or the backup format changes. The Mac gets no reminder UI.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The app sends no notifications. | The iOS app can send meal and weight reminders. | The user asked for optional logging reminders. |
| Settings (iOS) has General, Sync, Apple Health and Data. | Settings (iOS) adds a Reminders section with a switch and time for Breakfast, Lunch, Dinner and Weight, all off by default. | Reminders are optional and per device. |
| The app never asks for notification permission. | It asks when the first reminder is turned on and shows a denied state with an Open Settings button. | Ask in context, and only from users who want reminders. |
| Nothing reacts to "not logged yet". | A reminder is skipped for a day whose meal of that type has an entry, or that has a weight, including one imported from Apple Health. | Reminders are only useful when something is missing. |
| Add Food and the weight form are only reached from the Log and Weight screens. | Tapping a reminder opens Add Food for today's meal of that type, or the new weight form. | One tap from the notification to logging. |

### Background

- `MealType` (HealthCore, `Daily/DailyCalculations.swift`) has breakfast, lunch, dinner and snack. Reminders use the first three.
- Device preferences already live in `UserDefaults` through `@AppStorage` with keys in `PreferenceKey` (`HealthTracker/Shared/Units.swift`). `PreferenceKey.resetForUITesting()` clears them for UI tests.
- The iOS Settings sheet is `SettingsView` (`HealthTracker/Settings/SettingsView.swift`). On iOS it's one `Form` of sections, presented from Today.
- Add Food is `EntryForm(meal:)`, shown by `LogView` through `LogSheet.addEntry(Meal)`, so it needs a meal. Quick logging already finds or creates "today's meal of a type" (`Meal.logAgain`, HealthCore's `QuickLogging` target-meal rules).
- The weight form is reached through `WeightView`'s `WeightSheet.new`. The File menu reaches it through the `NewItem` request (`RootView`, `NewItemCommands.swift`), which selects the section and lets it open the sheet. Reminder taps can use the same path.
- Health-origin weights arrive through `HealthSyncCoordinator` (iOS only). iCloud changes arrive through SwiftData's CloudKit mirroring.
- iOS keeps at most 64 pending local notifications per app. Four reminders over 7 days is at most 28.

## Architectural Approach

```mermaid
flowchart LR
    S[Reminder settings<br/>UserDefaults] --> P
    D[Today's logged state<br/>HealthStore queries] --> P
    C[Clock and calendar] --> P
    P[ReminderPlanner<br/>HealthCore, pure] --> L[Planned notifications<br/>next 7 days]
    L --> N[ReminderScheduler<br/>iOS app, UNUserNotificationCenter]
    T[Launch, foreground,<br/>saves, iCloud and Health imports,<br/>settings changes] --> N
    N -->|tap| R[RootView routing]
    R --> A[Add Food for today's meal]
    R --> W[New weight form]
```

### Reminder Rules in HealthCore

**Objective**: keep every "which notifications, when" decision in one pure, Linux-tested place, as CLAUDE.md requires for logic.

- A `Reminder` kind: breakfast, lunch, dinner (each mapping to a `MealType`) and weight. Each has a default time of day: 9:00, 13:00, 19:00 and 8:00.
- `ReminderSettings`: for each kind, whether it's on and its time of day (hour and minute). Default: all off at the default times. It's `Codable` so the app can store it in `UserDefaults` as one value.
- `ReminderPlanner`: given the settings, the logged state of the days in the window (for each day, which meal types have at least one entry and whether any weight exists), the current date, the calendar and the window length (7 days, starting today), it returns the notifications to schedule. Each has a stable identifier built from the kind and the local date, a fire date, and the kind. It leaves out:
  - reminders that are off;
  - times already past;
  - any day whose meal (for a meal reminder) or weight (for the weight reminder) is already logged.
- Days are local calendar days, using the injected calendar and time zone, so daylight-saving changes and time-zone moves give the right local time.
- Notification text is also decided here, so it's tested once: for example "Log breakfast" / "You haven't logged breakfast today." and "Log your weight" / "You haven't logged your weight today." The wording is checked against the Demo Readiness list during review.

### Logged State from HealthStore

**Objective**: tell the planner, without new storage, what's already logged on each day in the window.

- A HealthStore query returns, for a range of days, the meal types with at least one entry and the days with at least one weight, of any origin (entered in the app or imported from Health). An empty meal doesn't count as logged.
- It reads only existing models. No schema, migration or backup change.

### Scheduling and Re-planning in the iOS App

**Objective**: keep the pending notifications in step with the settings and the data.

- `ReminderScheduler` (iOS only, `#if os(iOS)`) reads the settings, asks HealthStore for the logged state, runs the planner, and replaces the app's pending reminder requests: it removes pending requests the plan no longer has and adds the ones it lacks. Re-planning is idempotent and cheap.
- The notification center sits behind a small protocol so app unit tests can use a fake and check the requests.
- Re-plan:
  - at launch and whenever the app comes to the foreground;
  - after the model context saves (logging, editing or deleting food entries, meals and weights, undo and redo, restore and paste);
  - after iCloud changes are merged and after a Health import;
  - when a reminder setting changes.
- When every reminder is off, it removes all pending reminder requests.
- If the app isn't opened for 7 days, the planned notifications run out and reminders stop until the next launch. This was accepted at the approval gate.

### Permission and Settings UI

**Objective**: a clear, optional Settings section that asks for permission in context.

- iOS Settings gets a Reminders section with four rows (Breakfast, Lunch, Dinner, Weight). Each has a switch and, when on, a time picker. Times follow the locale's 12- or 24-hour format.
- The first time a switch is turned on, the app asks for alert and sound permission. If it's granted, the reminder stays on and is scheduled.
- If permission is denied when first asked, or was denied earlier, the switch doesn't stay on. The section says notifications are off for HealthTracker and offers an Open Settings button (the app's iOS Settings page), like the existing camera-permission message in `FoodForm`. When the user comes back with permission granted, the section works normally.
- If notifications are turned off in iOS Settings while reminders are on, the switches and times keep their values and nothing is scheduled. The section shows the same message and Open Settings button. The app checks the authorisation status on foreground, so reminders resume when permission returns (see Plan Clarifications).
- The section is not built on macOS. The Mac menus and Settings window don't change, so CLAUDE.md's Mac rules (menu commands, shortcuts, multiple windows) don't apply to this feature.

### Opening the App from a Reminder

**Objective**: one tap from the notification to logging.

- A `UNUserNotificationCenterDelegate` in the iOS app receives the tap and turns the notification's kind into a request that `RootView` handles, the same way File menu `NewItem` requests are handled:
  - A meal reminder selects Log, shows today, and opens Add Food for today's meal of that type. The meal is chosen by the existing `LogAgainRule` in HealthCore: the latest of today's meals of that type. If there's none, `EntryForm` opens in a new mode that creates a meal of that type (timestamped now, in the current time zone, as `Meal.logAgain` does) only when a food is saved, so cancelling leaves no empty meal.
  - The weight reminder selects Weight and opens the new weight form.
- If a sheet is already open, the request waits until it's dismissed, or replaces it, whichever the existing `NewItem` handling does. The implementation follows that behaviour, not a new one.
- While the app is in the foreground, a reminder that fires is shown as a banner, which works the same way (see Plan Clarifications).
- On an iPad with several windows, the window iOS brings forward for the notification response handles the request; other windows don't open the form.

### UI Tests and Evidence

**Objective**: show the new screen and flow on iPhone and iPad, as the POST_PLAN and POST_EXECUTION hooks require.

- UI tests run with a launch argument that replaces the notification permission with a stub (granted or denied), so tests don't depend on the system alert. Another launch argument delivers a reminder tap through the same routing code as a real tap.
- Screenshots (iPhone and iPad, light and dark, plus a larger Dynamic Type size on iPhone):
  - Settings > Reminders with every reminder off (the first-run state);
  - Settings > Reminders with Breakfast and Weight on at realistic times;
  - Settings > Reminders with permission denied, showing the Open Settings button;
  - Settings > Reminders with reminders on but permission later turned off, showing the kept choices and the warning.
- A UI test cancels Add Food opened from a Lunch reminder with no Lunch logged today and checks no empty meal was added.
- A screen recording of the tap flow: a Lunch reminder tap opens Add Food for today's Lunch. It uses the existing quick-logging sample data (`-seed-quick-logging YES`) so the Log looks realistic.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A meal logged on another device doesn't cancel a reminder that's due soon**: the phone only knows after iCloud delivers the change, and only re-plans when it's running.
    - **Mitigation**: re-plan after every iCloud merge and on foreground. The remaining gap (the phone asleep and not yet synced) is accepted; this is why it's "iPhone only".
- **Reminders stop if the app isn't opened for 7 days**: one-off notifications run out.
    - **Mitigation**: accepted at the approval gate. Documented in the README. Background refresh isn't added (scope control).
- **Time zone and daylight-saving changes**: fire dates planned in the old zone would be wrong.
    - **Mitigation**: the planner works in local calendar days and times. The app re-plans on foreground and on the system's time-zone and significant-time-change notifications. HealthCore tests cover a daylight-saving day.
- **Re-planning too often (a burst of saves during a sync)**: many back-to-back requests to the notification center.
    - **Mitigation**: coalesce re-plan triggers (run once after a short delay), and only add or remove requests that differ.

</details>

<details>
<summary>Implementation Risks</summary>

- **Tap routing conflicts with an open sheet or the Log showing another day**.
    - **Mitigation**: reuse the `NewItem` request path and its existing sheet behaviour; the Log switches to today before opening Add Food. Covered by the tap-flow UI test.
- **Creating empty meals from a cancelled reminder tap**.
    - **Mitigation**: the meal is created only when a food is saved; a UI test cancels Add Food and checks no meal was added.
- **Permission prompts break UI tests**.
    - **Mitigation**: the stubbed permission launch argument; the real system alert is checked by hand on a device.
- **App and UI code can't be built in the Linux VM**.
    - **Mitigation**: HealthCore rules are tested on Linux; app code is verified by CI and the PR says what's unverified.

</details>

## Success Criteria

### Primary Success Criteria

1. iOS Settings has a Reminders section with Breakfast (9:00), Lunch (13:00), Dinner (19:00) and Weight (8:00), all off on first launch, each with an editable time when on. macOS has no reminder UI.
2. Turning on the first reminder asks for notification permission. If it's denied, the section shows a clear message and an Open Settings button, and no reminder stays on. If permission is later turned off in iOS Settings, the choices are kept, nothing is scheduled, and the same message shows.
3. With a reminder on, a notification is pending at its time for each of the next 7 days (today included only if the time hasn't passed), except days whose meal of that type has an entry (or, for Weight, days with any weight, including one from Health). Logging, deleting or undoing changes the pending set accordingly, and turning a reminder off removes its notifications.
4. Tapping a meal reminder opens Add Food for today's meal of that type. Cancelling it leaves no empty meal. Tapping the weight reminder opens the new weight form.
5. `ReminderPlanner` and its rules have HealthCore tests that pass on Linux, covering: off reminders, past times, logged meals and weights, empty meals, the 7-day window, and a daylight-saving day.
6. No change to the SwiftData schema, the migration plan, the backup format or the sync code.
7. The PR includes the screenshots and screen recording listed under UI Tests and Evidence, from CI's `ui-media` artifact, and every new screen state meets the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the new `ReminderPlanner` tests pass with the rest.
2. Run `git diff --stat main` and confirm no file under `Packages/HealthStore/Sources/HealthStore/Schema*.swift`, `MigrationPlan.swift`, `BackupExporter.swift`, `BackupRestorer.swift` or `Packages/HealthCore/Sources/HealthCore/Backup/` changed.
3. Grep the app sources: `UserNotifications` is imported only in iOS-only code (`#if os(iOS)` or iOS-only files), and HealthCore imports no Apple-only framework.
4. Push the branch and wait for CI. Confirm the iOS app unit tests (fake notification center: pending requests after enabling, logging, deleting, undo and turning off) and the UI tests (Settings states, denied and revoked states, tap flow, cancelled Add Food leaves no empty meal) pass.
5. Download the `ui-media` artifact (`gh run download <run-id> -n ui-media`). Open each screenshot and the recording, and confirm they show the expected screens on iPhone and iPad, in light and dark mode and at a larger Dynamic Type size, against the Demo Readiness checklist.
6. Embed the media in the PR description as `POST_EXECUTION.md` describes, read it back with `gh pr view --json body`, and confirm every attachment URL returns HTTP 200.
7. List in the PR body what CI can't check: the real system permission alert, a notification arriving on a locked real device, and a meal logged on the Mac cancelling a phone reminder through iCloud. These are on-device checks for the user.

## Documentation

- README: a short "Reminders" subsection (what each reminder does, that they're skipped when already logged, that they're iPhone and iPad only and stored on the device, the 7-day limit, and that a restore doesn't bring them back). Update the CI section's list of UI-test launch arguments with the new ones.
- CLAUDE.md: one convention line: reminder rules live in HealthCore's `ReminderPlanner`, and `UserNotifications` code is iOS-only in the app.
- No change to `docs/backup-format.md`.

## Resource Requirements

### Development Skills

- Swift and SwiftUI on iOS; the `UserNotifications` framework (authorisation, calendar triggers, pending requests, the notification-centre delegate).
- Date and calendar handling across time zones and daylight saving.
- XCUITest with launch-argument stubs.

### Technical Infrastructure

- Existing CI (Linux for HealthCore, macOS runner for the app and UI tests). No new dependency, package or entitlement: local notifications need no entitlement or paid developer account.

## Notes

- Snack has no reminder, by the user's choice.
- No notification actions (such as "Log Again"), no weekday choice, no sync and no backup of settings: all were offered and declined.

### Overlap with Plans 13 and 14

- Plan 14 (empty meals in the Log) also gives `EntryForm` a pending-meal mode that saves the meal with its first food. If plan 14 lands first, the reminder tap uses that mode instead of adding its own. If this plan lands first, plan 14 builds on this one. Either way there is one pending-meal mode in `EntryForm`.
- Plan 14 treats a saved meal with no foods as that type being logged in the Log. Reminders deliberately don't: a meal needs at least one entry to skip its reminder (approved scope), because an empty meal hasn't been logged in the sense the reminder asks about.
- Plan 13 (Siri conversational logging) writes entries through the same HealthStore models, so its saves trigger a re-plan like any other.

### Decision Log

- Reminders are planned ahead as one-off notifications for 7 days, not repeating triggers, because a repeating trigger can't skip a day that's already logged.
- A meal reminder's target meal reuses `LogAgainRule.target`, so "today's meal of a type" means the same thing in quick logging and in reminders.
- Revoked permission keeps the user's choices; only a first-time denial leaves the switch off.

### Change Log

- 2026-12-04: Refined. Added revoked-permission and foreground-banner behaviour (user), the target-meal rule and `EntryForm`'s new-meal-on-save mode (from `LogAgainRule`), iPad multi-window handling (assumption), a revoked-state screenshot and a no-empty-meal UI test; removed the Mac "no Reminders tab" UI test as extra scope; made today's past times explicit in the success criteria; noted the overlap with plans 13 and 14.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Reminder rules in HealthCore] --> 002[Task 002: Logged state query]
    001 --> 003[Task 003: iOS reminder scheduler]
    002 --> 003
    001 --> 004[Task 004: Tap routing]
    003 --> 004
    003 --> 005[Task 005: Settings Reminders section]
    004 --> 006[Task 006: UI tests and docs]
    005 --> 006
```

### ✅ Phase 1: Rules
**Parallel Tasks:**
- ✔️ Task 001: Reminder rules in HealthCore

### ✅ Phase 2: Store query
**Parallel Tasks:**
- ✔️ Task 002: Logged state query in HealthStore (depends on: 001)

### ✅ Phase 3: Scheduler
**Parallel Tasks:**
- ✔️ Task 003: iOS reminder scheduler, permission state and re-plan triggers (depends on: 001, 002)

### ✅ Phase 4: UI
**Parallel Tasks:**
- ✔️ Task 004: Reminder tap routing and Add Food for a new meal (depends on: 001, 003)
- ✔️ Task 005: Settings > Reminders section (depends on: 003)

### ✅ Phase 5: Verification and docs
**Parallel Tasks:**
- ✔️ Task 006: Reminder UI tests, CI iPad step and documentation (depends on: 004, 005)

### Post-phase Actions

### Execution Summary
- Total Phases: 5
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-04

### Results
Optional iOS logging reminders for Breakfast, Lunch, Dinner and Weight.
- HealthCore: `ReminderPlanner` (7-day one-off plan, skip rules, DST-safe local times, text) and `LogAgainRule.target(forMealType:)`.
- HealthStore: `ReminderLoggedState.load` and `Meal.todaysMeal(ofType:)`. No schema, migration, backup or sync change.
- iOS app:
  - `ReminderScheduler`: settings in `UserDefaults`, permission state, and diffed `UNUserNotificationCenter` requests. It re-plans at launch, on foreground, on saves in any context, on iCloud merges, on time changes and on settings changes.
  - The Settings > Reminders section, with the denied and revoked states.
  - Tap routing through `NewItem`, and an `EntryForm` new-meal-on-save mode.
- Tests: HealthCore planner tests (130 HealthCore tests pass on Linux), a HealthStore query test, app unit tests with an in-memory notification centre, and `ReminderTests` UI tests on iPhone and iPad. README and CLAUDE.md are updated. PR #67.

### Noteworthy Events
- Code review gate result, verbatim: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}`. The readiness probe can't write its file in this environment, so the gate always skips here. As the brief requires, an independent general-purpose subagent reviewed the cumulative diff instead.
- Independent review findings acted on:
  - A tap while Settings was open was lost. A tap now closes any Settings sheet, wherever it was opened, and then opens its form.
  - Settings restored from a device backup without permission showed as on. They now show off until turned on.
  - Launch could wipe pending requests before the first permission read.
  - Delivered reminders now cleared once logged.
  - A possible duplicate meal from the new-meal mode.
  - A toggle race while permission was being asked for.
  - A possible Sendable issue from reusing the notification centre.
  - Open Settings now goes to the notification settings.
- Not acted on: the iPad multi-window choice (the first active window takes the tap, which may not be the window iOS brought forward). That is the plan's stated assumption, and it is listed as unverified in the PR.
- The plan landed on main mid-execution (#69). It was merged into the branch with its conflict resolved, keeping main's text plus this blueprint.
- The first CI run on the PR was green. One iPad UI test was retried after the known "does not have a process ID" runner flake. The screenshots cut off the end of the Reminders section, so the UI test now scrolls until the section's footer is fully visible.
- Plan 14 (#64) landed first with its own `EntryDestination`. This plan's new-meal-on-save mode was dropped: a tap with no meal of that type today opens Add Food on plan 14's unsaved empty meal for that type, so `EntryForm` has one pending-meal mode.

### Necessary follow-ups
- On-device checks: the real permission alert, delivery on a locked device, the foreground banner, a real tap (including one while Settings is open), iCloud cancelling a phone reminder, and a device-backup restore.

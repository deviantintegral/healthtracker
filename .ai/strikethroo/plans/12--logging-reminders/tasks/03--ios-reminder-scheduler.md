---
id: 3
group: "app"
dependencies: [1, 2]
status: "completed"
created: 2026-12-04
skills:
  - swift
  - usernotifications
complexity_score: 6
complexity_notes: "Scheduler, permission state and re-plan triggers share one object and lifecycle; splitting them would spread one object over several tasks."
---
# iOS reminder scheduler, permission state and re-plan triggers

## Objective
An iOS-only `ReminderScheduler` that stores `ReminderSettings` in `UserDefaults`, tracks notification permission, runs the planner and keeps the pending reminder requests in step, re-planning on launch, foreground, saves, iCloud merges, Health imports, time changes and settings changes.

## Skills Required
Swift concurrency and Observation; UserNotifications.

## Acceptance Criteria
- [x] `HealthTracker/Reminders/ReminderScheduler.swift`, iOS only, `@Observable @MainActor`. Holds `settings` (JSON in `UserDefaults` under a `PreferenceKey`, cleared by `resetForUITesting()`) and an authorization state (not determined, allowed, denied).
- [x] Turning a reminder on while not determined asks for alert and sound permission: granted → on and scheduled; denied → stays off and shows denied. Turning one on while denied leaves it off. Changing a time stores it and re-plans.
- [x] Re-planning is coalesced, loads the logged state, runs `ReminderPlanner`, removes pending reminder requests not in the plan and adds missing ones (non-repeating calendar triggers, title, body, default sound, kind in `userInfo`). Without permission it removes every reminder request and keeps the settings.
- [x] The notification centre sits behind a protocol; under `-ui-testing YES -reminder-permission granted|denied` a stub answers permission and keeps requests in memory.
- [x] Triggers: launch, foreground (also refreshes authorization), main-context saves, iCloud remote changes, Health imports, time-zone and significant time changes, settings changes.
- [x] Unit tests with a fake centre: enabling adds requests; logging today's meal removes today's request; deleting it restores it; turning off removes them; denied leaves the switch off; revoked keeps settings and schedules nothing.
- [x] `UserNotifications` imported only in iOS-only code.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
UserNotifications (Apple framework, no new dependency or entitlement). Swift 6 language mode.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
`ReminderScheduler` in the environment, used by tasks 4 and 5.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Cover the diffing and permission rules, not UNUserNotificationCenter itself.
Follow `HealthTracker/Health/HealthSyncCoordinator.swift` for the save observer, debounce and the UI-test factory.
</details>

## Execution Notes
- Added `HealthTracker/Reminders/ReminderNotificationCenter.swift` (protocol, `SystemReminderCenter`, `InMemoryReminderCenter`) and `HealthTracker/Reminders/ReminderScheduler.swift`; wired into `HealthTrackerApp` on iOS; `PreferenceKey.reminderSettings` is cleared by `resetForUITesting()`.
- Under `-ui-testing YES -seed-reminders YES` without a permission argument, the stub starts as allowed, since reminders that are on were allowed when turned on.
- Tests: `HealthTrackerTests/ReminderSchedulerTests.swift`. App code and these tests can't be built in the Linux VM; they are verified only by CI (or on a Mac). TDD's run-the-failing-test step wasn't possible here for the same reason.

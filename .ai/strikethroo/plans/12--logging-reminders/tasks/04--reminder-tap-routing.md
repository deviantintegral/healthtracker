---
id: 4
group: "app"
dependencies: [3]
status: "pending"
created: 2026-12-04
skills:
  - swiftui
  - usernotifications
complexity_score: 5
---
# Reminder tap routing and Add Food for a new meal

## Objective
Tapping a reminder (or its foreground banner) opens Add Food for today's meal of that type, creating the meal only when a food is saved, or opens the new weight form.

## Skills Required
SwiftUI state and navigation; the notification-centre delegate.

## Acceptance Criteria
- [ ] An iOS-only `UNUserNotificationCenterDelegate` set at launch shows banners in the foreground and turns a tap into a request for the active window.
- [ ] Requests reuse the `NewItem` path: `RootView` selects Log or Weight; the Log switches to today and opens Add Food for the meal chosen by `LogAgainRule.target(forMealType:…)`, or for a new meal; Weight opens the new weight form.
- [ ] `EntryForm` gains a new-meal-on-save mode: saving inserts the meal and the entry in one undoable edit; Cancel inserts nothing.
- [ ] Only one window handles a tap.
- [ ] `-ui-testing YES -open-reminder lunch|weight` delivers a tap through the same code after launch.
- [ ] macOS build unaffected.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Reminders/`, `App/NewItemCommands.swift`, `App/RootView.swift`, `App/HealthTrackerApp.swift`, `Log/LogView.swift`, `Log/EntryForm.swift`, `Weight/WeightView.swift`, and a target helper in `Packages/HealthStore/Sources/HealthStore/QuickLogging.swift`.

## Input Dependencies
Tasks 1 and 3.

## Output Artifacts
Tap routing covered by task 6's UI tests.

## Implementation Notes
<details>
No new unit tests: routing is UI glue, covered by task 6's UI tests; the target rule is tested in HealthCore.
</details>

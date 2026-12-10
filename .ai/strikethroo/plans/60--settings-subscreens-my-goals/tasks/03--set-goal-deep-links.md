---
id: 3
group: "settings-navigation"
dependencies: [1]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Set a Goal links open My Goals

## Objective
Make Today's Set a Goal (Goal row and inspector) and Trends' Set Goal… open the My Goals pane directly on iOS and macOS.

## Skills Required
SwiftUI presentation (sheets on iOS; `SettingsLink`/`openSettings` on macOS).

## Acceptance Criteria
- [x] iOS: Today's `TodaySheet.settings` and the inspector's `openSettings` present `SettingsView(initialPane: .myGoals)`. Trends' iOS sheet does the same. Today's toolbar Settings button still opens at the root (`SettingsView()`).
- [x] Mac: `today-set-goal`, `inspector-set-goal` and `trends-set-goal` set `settingsSelection.pane = .myGoals` and then open Settings. This also works when the Settings window is already open on another tab: the tab switches and the window comes forward.
- [x] Identifiers unchanged: `today-set-goal`, `inspector-set-goal`, `trends-set-goal`.
- [x] `.observes(sheet == nil)` stays where it is (issue #34).
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings.

## Technical Requirements
On macOS 27, use `@Environment(\.openSettings)` in a `Button` (set the selection first, then call `openSettings()`) instead of `SettingsLink`, which can't run code before opening.

## Input Dependencies
Task 1: `SettingsPane`, `SettingsView(initialPane:)` and the `SettingsSelection` environment object.

## Output Artifacts
Updated `HealthTracker/Today/TodayView.swift`, `TodayInspector.swift` and `HealthTracker/Trends/TrendCards.swift`.

## Implementation Notes
<details>
<summary>Details</summary>

- TodayView: `setGoalButton` (around line 276) uses `SettingsLink` on the Mac and `sheet = .settings` on iOS. The `TodaySheet.settings` case presents `SettingsView()`. Split it into: the toolbar's `open-settings` keeps the root, and Set a Goal passes `.myGoals`. For example, `case settings(SettingsPane?)` (keep its `ID` hashable), or a separate `case goals`.
- TodayInspector `setGoalLink` (around line 240): Mac `SettingsLink` becomes a Button with `openSettings`. On iOS it calls the `openSettings` closure from TodayView, which should open My Goals.
- TrendCards `setGoalButton` (around line 413): Mac `SettingsLink` becomes a Button. iOS `.sheet(isPresented:) { SettingsView(initialPane: .myGoals) }`.
- Read `SettingsSelection` with `@Environment(SettingsSelection.self)`, under `#if os(macOS)`. Make sure the main WindowGroup injects it (task 1).
- Keep the gear icon and the titles ("Set a Goal", "Change Goal", "Set Goal…").
</details>

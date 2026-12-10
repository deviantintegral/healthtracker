---
id: 1
group: "settings-navigation"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Settings panes: root list (iOS), tabs (Mac), About and Backup & Restore

## Objective
Replace the long iOS Settings form and the Mac's General/Sync/Data/Food Data tabs with six panes (My Goals, Reminders on iOS only, Units, Apple Health, Backup & Restore, About), driven by one pane enum. The Mac tab selection must be settable from outside, so task 3 can open My Goals.

## Skills Required
SwiftUI navigation on iOS (`NavigationStack`) and the macOS `Settings` scene (`TabView` with selection).

## Acceptance Criteria
- [x] One enum (for example `SettingsPane` in `HealthTracker/Settings/`) lists the panes in order (`myGoals`, `reminders` (iOS only), `units`, `health`, `backup`, `about`), with title, SF Symbol and accessibility identifier (`settings-pane-<name>`).
- [x] iOS: `SettingsView` is a `NavigationStack(path:)` whose root `Form` (identifier `settings-root`) has one `NavigationLink(value:)` row per pane, pushing that pane's `Form`. Every pane `Form` has `.accessibilityIdentifier("settings-form")` and its pane title as `navigationTitle`. Done stays on the root. The tapped-reminder dismissal still works from a pushed pane. `SettingsView` takes an optional initial pane: when given, the path starts with it pushed.
- [x] Mac: `TabView(selection:)` with tabs My Goals, Units, Apple Health, Backup & Restore, About, bound to a shared `@Observable` selection object (for example `SettingsSelection`, which starts on `.myGoals`), injected into the environment from `HealthTrackerApp` for both the Settings scene and the main windows. It's in memory only. The frame stays 480 pt wide.
- [x] The My Goals pane hosts the existing goal sections for now (task 2 reorders them): a `MyGoalsSettingsView` that owns the shared `WeightGoalStatus`.
- [x] Units pane = `UnitsSettingsSection`. Apple Health = `HealthSettingsSection`. Reminders = `RemindersSettingsSection`.
- [x] Backup & Restore pane = `DataSettingsSection` with its section header/title reading "Backup & Restore", then `DeveloperSettingsSection` (Debug, no CloudKit) on both platforms, with `backupFlow`/`sampleDataFlow` attached to that pane.
- [x] About pane: Version (`settings-version`), then `LabeledContent("iCloud Sync", value: "Off")` with identifier `settings-icloud-off`, only under `#if !HEALTHTRACKER_CLOUDKIT`, then Food Data Sources: a `NavigationLink` on iOS (`settings-food-data-sources`), and on the Mac a button that calls `openWindow(id: FoodDataSourcesCommands.windowID)` (same identifier).
- [x] `GeneralSettingsSection` and `SyncSettingsSection.swift` are deleted. No "General", "Sync", "Data" or "Food Data" tab or title remains.
- [x] Verification: on a Mac VM, `scripts/mac-vm/run.sh build` passes with no warnings (exit 75 = no VM; CI verifies).

## Technical Requirements
SwiftUI only, deployment iOS 27 / macOS 27. No HealthStore or HealthCore changes. Follow `docs/ui-text.md` for titles.

## Input Dependencies
None.

## Output Artifacts
- `SettingsPane` enum, `SettingsView(initialPane:)` (iOS), `SettingsSelection` environment object (Mac), and `MyGoalsSettingsView` (contents finalised in task 2).

## Implementation Notes
<details>
<summary>Details</summary>

- Current file: `HealthTracker/Settings/SettingsView.swift`. `GeneralSettingsSection` composes `GoalSettingsSection(status:)`, `WeightGoalSettingsSection(status:)`, `ProfileSettingsSection`, `UnitsSettingsSection` and About. Move the `@State weightGoalStatus` into `MyGoalsSettingsView` (new file `HealthTracker/Settings/MyGoalsSettingsView.swift`). For now, keep the existing order there; task 2 changes it.
- iOS root rows: `NavigationLink(value: pane) { Label(pane.title, systemImage: pane.systemImage) }.accessibilityIdentifier(pane.accessibilityIdentifier)`, plus `.navigationDestination(for: SettingsPane.self) { pane in paneView(pane) }`. `@State private var path: [SettingsPane]` is initialised from `initialPane`.
- Keep `reminderRouter?.openSettingsSheets` on/off and `closeForTappedReminder` on the `NavigationStack` (the sheet root), not on pane views.
- Mac: the `Settings` scene is in `HealthTracker/App/HealthTrackerApp.swift` (line ~141). Create `@State private var settingsSelection = SettingsSelection()` in the App and pass `.environment(settingsSelection)` to the Settings scene and the main `WindowGroup`. `SettingsSelection` is `@Observable final class` with `var pane: SettingsPane = .myGoals`, under `#if os(macOS)`. `Tab(pane.title, systemImage: pane.systemImage, value: pane) { ... }`.
- Each Mac tab is `Form { … }.formStyle(.grouped)`. Give the My Goals tab a height that fits (start at 480×600, and adjust from task 5's screenshots).
- `SyncSettingsSection.swift` has a CloudKit `AccountStatusRow`; delete the whole file (user decision: CloudKit builds show no iCloud status).
- Food Data Sources on the Mac: `@Environment(\.openWindow)` in the About pane view. `FoodDataSourcesCommands.windowID` is in `HealthTracker/Foods/ReferenceFoods.swift`.
- The Data section's header text: check `DataSettingsSection` for a `Section("Data")`-style header and rename it to "Backup & Restore". Keep the row identifiers (`data-export-backup`, …) unchanged.
- The Mac-assed rule: ⌘, still opens Settings; no new commands.
- Must build warning-free (CI fails on any warning). Linux can't build this; use `scripts/mac-vm/run.sh build`.
</details>

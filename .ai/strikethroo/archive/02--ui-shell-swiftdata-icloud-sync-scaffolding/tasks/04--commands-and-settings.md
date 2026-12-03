---
id: 4
group: "app"
dependencies: [3]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
  - cloudkit
complexity_score: 5
---
# Add menu commands, Settings and the debug probe tools

## Objective
Give the Mac app a View-menu section switcher (⌘1–⌘4) with focused-value plumbing, a `Settings` scene (⌘,) with General and Sync panes, an iOS settings sheet sharing the same view, and DEBUG-only probe tools for checking persistence and undo.

## Skills Required
swiftui (Commands, FocusedValue, Settings scene), cloudkit (`CKContainer.accountStatus`).

## Acceptance Criteria
- [ ] `SectionCommands: Commands` adds a View-menu group with one button per section, shortcuts ⌘1–⌘4, acting on the focused window through a focused scene value of the selected section. Buttons are disabled when no window is focused. `SidebarCommands()` is included.
- [ ] Standard File/Edit/Window/Help groups are not replaced.
- [ ] macOS: `Settings { SettingsView() }` with a `TabView` of General and Sync panes.
- [ ] iOS: a gear toolbar button labelled "Settings" on Today presents `SettingsView` in a sheet with a Done button.
- [ ] Sync pane: "iCloud sync is off in this build." without `HEALTHTRACKER_CLOUDKIT`; otherwise the account status from `CKContainer(identifier:).accountStatus()`.
- [ ] DEBUG-only Developer section: probe record count (`@Query`), "Add Probe Record" and "Delete All Probe Records". Changes go through the main context so Edit > Undo reverts them.
- [ ] CI's macOS job still passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files: `HealthTracker/App/SectionCommands.swift`, `HealthTracker/Settings/SettingsView.swift`, `HealthTracker/Settings/SyncSettingsView.swift`, `HealthTracker/Settings/DeveloperSettingsView.swift`.
- `CloudKit` import and `CKContainer` use only under `#if HEALTHTRACKER_CLOUDKIT`; an unsigned build must never touch CloudKit.

## Input Dependencies
Task 3: `RootView`, `AppSection`, the shared container.

## Output Artifacts
Commands and settings UI.

## Implementation Notes
<details>
- `extension FocusedValues { @Entry var selectedSection: Binding<AppSection>? }`; `RootView` sets `.focusedSceneValue(\.selectedSection, $selection)`; commands read `@FocusedValue(\.selectedSection)`.
- Register `.commands { SidebarCommands(); SectionCommands() }` on the `WindowGroup` (iPad hardware keyboards get them too).
- Probe tools under `#if DEBUG` with `@Environment(\.modelContext)` and `@Query`.
- Account status: `.available` → "Signed in to iCloud", `.noAccount` → "No iCloud account", others with plain wording, loaded in `.task {}`.
</details>

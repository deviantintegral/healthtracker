---
id: 9
group: "app"
dependencies: [4, 8]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
complexity_score: 5
---
# Settings > Apple Health, Today's connect prompt, read-only Health weights and sync-aware edits

## Objective
Expose the Health connection in Settings and Today, make Health-sourced weights read-only on the Weight screen, and route every weight and food edit or delete through task 4's helpers.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [x] Settings > Apple Health (iOS/iPadOS): Connect button, per-type status ("Connected" / "No data from Health" wording, never "denied"), last sync time, first-sync progress and Sync Now. Identifier `health-connect` on the button, `health-status` on the status.
- [x] Settings > Apple Health (macOS): explains that Health sync runs on iPhone and iPad and results arrive through iCloud.
- [x] Today's "No activity data" state offers Connect Apple Health on iOS.
- [x] Weight rows from Health show the source name, have no edit, no swipe-to-delete, no Delete menu item and no ⌫ delete on macOS, and say "Delete in the Health app". Identifier `weight-row-health` on such rows.
- [x] Every weight, food entry and meal edit or delete in the app goes through task 4's helpers (version bump, tombstone), keeping plan 3's undo registration.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Mac-assed rules from CLAUDE.md: menu and undo behaviour unchanged; Health-sourced rows are also excluded from the macOS delete command.

## Input Dependencies
Tasks 4 and 8.

## Output Artifacts
UI exercised by task 10's UI test and screenshots.

## Implementation Notes
<details>

- Settings: add a `HealthSettingsSection` next to plan 2's `SyncSettingsSection`; on macOS show it in the Settings scene as its own tab with the explanation.
- Weight screen: filter the selection used by `onDeleteCommand` and the context menu to app-origin entries; `.deleteDisabled(true)` on Health rows for swipe.
- Edit sites to update: `WeightForm` save, Weight delete paths, `EntryAmountEditor`, `MealForm` time change, Log delete paths (entry and meal).
</details>

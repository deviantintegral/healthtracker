---
id: 4
group: "app-ui"
dependencies: [2]
status: "completed"
created: 2026-12-04
skills:
  - swiftui
  - macos-commands
complexity_score: 6
complexity_notes: "Entry points on three platforms plus the sheet; one task because they all drive the same sheet and selection."
---
# Merge Foods: selection, sheet and menu command

## Objective
Let the user select 2 or more Foods and merge them into one chosen Food as a single undoable step, from the context menu (all platforms), Edit mode's bottom toolbar (iPhone, iPad) and Edit > Merge Foods… ⇧⌘M (Mac).

## Skills Required
swiftui, macos-commands.

## Acceptance Criteria
- [ ] Foods list: "Merge Foods…" in the selection context menu when 2+ Foods are selected. On iOS, an `EditButton` enables multi-selection and a bottom-bar "Merge" button acts on the selection; swipe-to-delete and row taps still work.
- [ ] Mac: Edit > "Merge Foods…" with ⇧⌘M (not used elsewhere in the app) acts on the focused window's selection through a focused value and is disabled unless the focused window shows Foods with 2+ selected.
- [ ] Merge sheet lists the selected Foods (thumbnail, name, brand, energy in the user's unit, logged count), pre-chooses the most-logged as the one to keep, explains the result in plain words (entries repointed, logged nutrition unchanged, Foods removed, fields filled), and applies `Food.merge` inside one `modelContext.edit(undoManager:)`. Cancel changes nothing.
- [ ] After a merge, deleted Foods drop out of every window's selection, and an Edit Food sheet open on a deleted Food closes.
- [ ] Accessibility identifiers for the UI test: `merge-foods` (context/bottom bar), `merge-keep-<name>`, `merge-confirm`, `merge-summary`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `List(selection:)`, `EditButton`, `contextMenu(forSelectionType:)`, `Commands` with `@FocusedValue`, following `NewItemCommands`.

## Input Dependencies
Task 2's `Food.merge`.

## Output Artifacts
`HealthTracker/Foods/MergeFoodsSheet.swift`, `HealthTracker/Foods/FoodCommands.swift` (or similar) and FoodsView changes used by task 5's UI test.

## Implementation Notes
<details>
- Keep one enum-driven sheet in `FoodsView` (`FoodSheet.merge([Food])`) and keep `.observes(sheet == nil)`.
- Prune selection: `.onChange(of: foods.map(\.persistentModelID))` intersects `selection` with the live IDs and clears `sheet` when its Food is gone (`isDeleted` or not in `foods`).
- ⇧⌘M: check existing shortcuts (`grep -rn keyboardShortcut HealthTracker`). Plan 06 (in parallel) adds `FoodCommands` for favourites; name this `MergeFoodsCommands` to avoid a clash.
- App code can't be built in the Linux VM; only CI verifies it.
</details>

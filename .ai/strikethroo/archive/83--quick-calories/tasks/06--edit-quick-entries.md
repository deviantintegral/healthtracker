---
id: 6
group: "app-ui"
dependencies: [5]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Edit quick entries on iPhone and in the Mac/iPad inspector

## Objective
A quick entry can be changed (name, energy, servings, macros) where entries are edited today, as one undoable step, and the Log row reads cleanly (plan: "Editing" bullets and Clarifications).

## Skills Required
SwiftUI (Log list, inspector).

## Acceptance Criteria
- [x] `QuickCaloriesForm` has an edit mode (`entry: FoodEntry`), prefilled from `entry.quickCalories`, confirm "Save", saving through `FoodEntry.setQuickCalories` in `edit(undoManager:)` named "Change Quick Calories".
- [x] iPhone: tapping a quick entry (`LogSheet.editEntry`) opens the edit form instead of `EntryAmountEditor`; "Edit Amount…" reads "Edit Quick Calories…" for a quick entry in the row context menu and in the selectable list's context menu (`LogView.swift` near line 868).
- [x] Mac/iPad inspector (`LogInspector.swift`): a quick entry shows the form's fields; each committed change (submit or focus loss; stepper tap at once) saves as one "Change Quick Calories" step; fields re-sync on undo and on changes from other windows, as the amount inspector does.
- [x] `EntryRow` leaves out the amount line for a quick entry of exactly 1 "serving".
- [x] `scripts/mac-vm/run.sh build` passes with no warnings (exit 75: CI).

## Technical Requirements
Never call `setQuickCalories` for non-quick entries (check `entry.isQuickCalories`). App code is verified on a Mac VM or CI only.

## Input Dependencies
Task 5 (form), task 3 (helpers).

## Output Artifacts
Edit flows for task 7's UI tests.

## Implementation Notes
<details>
- Mirror `EntryAmountInspector`'s commit and re-sync logic; plan 68 may have changed it (stepper saves at once).
</details>

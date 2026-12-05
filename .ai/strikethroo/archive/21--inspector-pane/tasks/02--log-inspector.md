---
id: 2
group: "log-inspector"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swiftui
  - swiftdata
complexity_score: 7
complexity_notes: "One coherent change to LogView: the selection type, selectable meal rows and two editors share the same selection and open-for-editing plumbing, so splitting would leave half-wired states."
---
# Log inspector: edit the selected entry or meal in place

## Objective
On Mac and regular-width iPad, the Log's selection becomes `Set<LogSelection>` (entries and meals), meal headers become selectable rows, and the inspector edits the selected entry's amount or the selected meal's time, type and note, saving per the shared rule with one undo step per commit. Double-click, Return, Edit Amount… and Edit Meal… open the inspector and focus its first field; compact width keeps the sheets.

## Skills Required
SwiftUI (List selection, focus), SwiftData edits through `ModelContext.edit(undoManager:)`.

## Acceptance Criteria
- [x] `LogSelection` (`.entry(PersistentIdentifier)`, `.meal(LogMeal.ID)`); `selectedEntries`, the context menu, ⌫, Favourites, Copy Meal and Log Meal Again act as the plan says (⌫ never deletes a meal).
- [x] Entry inspector: name, brand, meal and time, amount controls from `AmountForm` (split from its Save toolbar), nutrients as logged; commits call `FoodEntry.setAmount` with undo name "Change Amount"; an invalid amount shows an error and isn't saved.
- [x] Meal inspector: type · time, entry count and energy, Time/Meal/Note fields from `MealForm` (split from its toolbar); saved meal commits are one "Edit Meal" edit; an empty meal goes through `update(_:with:)` and the selection follows its new ID; a meal moved to another day takes the Log to that day and stays selected.
- [x] Several selected: "N Items Selected"; none: the empty state; deleted selections fall back to the empty state.
- [x] Edit > Copy Meal / Paste Meal don't take ⌘C/⌘V while an inspector text field is focused.
- [x] `EntryAmountEditor` and the Edit Meal `MealForm` sheet appear only in compact width; New Meal keeps `MealForm`.
- [x] Builds on the Mac VM for macOS and iOS.

## Technical Requirements
`HealthTracker/Log/LogView.swift`, `EntryForm.swift`, `MealForm.swift`, a new `HealthTracker/Log/LogInspector.swift`.

## Input Dependencies
Task 1's shell.

## Output Artifacts
The Log inspector and accessibility identifiers for task 3.

## Implementation Notes
<details>
Undo comes from `LogView`'s `undoManager`, passed to the inspector. In regular width the header content moves into the section's first row, tagged `.meal(id)`; keep `meal-header`, `meal-actions-<type>`, `empty-meal-<type>` identifiers on the same content.
No unit tests: SwiftUI glue over existing HealthStore methods, covered by task 3.
</details>

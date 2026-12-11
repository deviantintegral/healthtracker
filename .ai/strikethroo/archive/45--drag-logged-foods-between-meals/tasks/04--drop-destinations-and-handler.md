---
id: 4
group: "app-drag"
dependencies: [1, 3]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "Two skills and several drop targets, but one handler reusing Paste's existing write path; splitting further would separate the handler from its only callers."
execution_profile: "demanding"
---
# Drop destinations, move or copy, and the shared handler

## Objective
Let every meal in the Log (saved or empty) accept dropped foods: a plain drop moves, an Option-drop copies, in one undoable change named "Move" or "Paste", with the target highlighted while a drag is over it.

## Skills Required
SwiftUI drop destinations and drop operations; SwiftData through HealthStore helpers.

## Acceptance Criteria
- [x] `LogView.paste(into:)` is refactored so Paste and drops share one function, e.g. `transfer(_ entries: [FoodEntry], moving: Bool, into meal: LogMeal)`: it resolves an empty meal's saved meal (`EmptyMeal.savedMeal(in:)`), runs `Meal.moveIn` / `Meal.paste(_:)` / `Meal.paste(_:moving:intoNewMealAt:…)` inside `modelContext.edit(undoManager:)`, names the undo "Move" or "Paste" only when something changed, removes a stored empty meal from `addedMeals`, and moves a selection on that empty meal to the stored meal (as Add Food does). Paste's behaviour is unchanged (clipboard clearing stays in paste).
- [x] The drop handler resolves `LogEntryDrag` IDs with `modelContext.liveModel(_:as: FoodEntry.self)` (skipping deleted entries and entries without a meal), applies HealthCore's `LogDropRule` (task 1), and calls the shared function; `.nothing` records no undo.
- [x] `.dropDestination(for: LogEntryDrag.self)` (or the SDK's equivalent with drop operations) is on each saved meal's header and each of its rows (Add Food included), and on each empty meal's header and Add Food row, in both the selectable and non-selectable layouts, all calling one handler through `LogActions`. The meal's rows are highlighted while targeted (e.g. a tinted `listRowBackground`, visible in dark mode).
- [x] Option held (Mac; iPad with a hardware keyboard) copies, and the drag shows the system copy badge, via SwiftUI's drop-operation API (`dropConfiguration`/`DropOperation` or the SDK's name); otherwise it moves. No UIKit/AppKit unless SwiftUI has no way to read the modifier, in which case document why.
- [x] `scripts/mac-vm/run.sh build` passes with no warnings (75 = no VM; record unverified).

## Technical Requirements
CLAUDE.md: moves and pastes only through `Meal.moveIn` / `Meal.paste`; edits through `ModelContext.edit(undoManager:_:)`; never set `ModelContext.undoManager`; empty meals stored only with their first entry.

## Input Dependencies
Task 1 (`LogDropRule`), task 3 (`LogEntryDrag`, draggable rows).

## Output Artifacts
Working drag and drop in `HealthTracker/Log/LogView.swift` (and `EmptyMeal.swift` if needed).

## Implementation Notes
<details>
- Existing code: `LogView.paste(into:)` (~line 261), `LogActions` struct (~line 530), `MealSection` (~line 839), `EmptyMealSection` (~line 986), `DayMealsList.selectableList`, `LogView.follow(_:)` and the existing Add Food path for empty meals (`EntryForm(emptyMeal:...)` with `addedMeals.removeAll`) and how its selection follows the stored meal — grep `followingSelectedMeal` / `.meal(.empty` to mirror it.
- Check the drop-operation API names on the VM SDK first (grep the SwiftUI swiftinterface for `DropOperation`, `dropConfiguration`, `dropDestination(for:`).
- Targeting state: one `@State var targeted: Bool` per section view, set from the `isTargeted` callback of each destination in that section.
- If row-level drops inside an iOS `List` fail (plan risk), fall back to `.onInsert(of: [.logEntry])` on each meal's `ForEach`, calling the same handler.
- A bug fix for #256 (Delete Meal's undo on macOS) lands separately on the same branch and may move MealSection's Delete Meal confirmation into LogView/LogActions; don't change Delete Meal here, and expect to merge with that change.
- UI text: follow `docs/ui-text.md`; undo names are "Move" and "Paste" (already localized strings used by Paste).
</details>

## Execution Notes
- No new unit test: the decision (nothing, move or copy) is HealthCore's `LogDropRule`, tested on Linux in task 1, and the writes are `Meal.moveIn`/`Meal.paste`, tested in HealthStore (task 2). What's left is SwiftUI wiring, covered by task 5's UI tests.
- SDK (iOS 27.2 / macOS 27.2): `dropDestination(for:isEnabled:action: ([T], DropSession) -> Void)`, `dropConfiguration((DropSession) -> DropConfiguration)`, `onDropSessionUpdated((DropSession) -> Void)` (iOS 27, macOS 26), `DropSession.suggestedOperations: DropOperation.Set`. The new `dropDestination` has no `isTargeted`; the highlight follows `DropSession.phase` from `onDropSessionUpdated`.
- Deviation: the drag sources (task 3) now also set `.dragConfiguration(DragConfiguration(allowMove: true))`. By default a drag within the app allows only copy on macOS, so without it every drop would look like a copy. Copy is detected as "copy suggested, move not": Option narrows the system's suggestion to copy. On iPad with a keyboard, whether UIKit narrows the suggestion for Option is unverified (`onModifierKeysChanged` is macOS-only); without that, drops on iPad move.
- `scripts/mac-vm/run.sh build`: macOS and iPhone builds succeeded, no warnings.

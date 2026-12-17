---
id: 5
group: "moving-foods"
dependencies: [2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 6
complexity_notes: "Two editors (sheet and inspector) with different commit models plus the Log following the moved food; one task because both call the same helper and share tests."
execution_profile: "standard-implementation"
---
# Meal and Date fields in the logged-food editor

## Objective
Implement the user's request: change a logged food's meal and date while editing it, in the iPhone sheet and the Log inspector, through task 2's helper.

## Skills Required
SwiftUI forms and XCUITest.

## Acceptance Criteria
- [ ] `EntryAmountEditor` has a Meal picker (four types) and a date-only `DatePicker`, set from the entry's meal; Save applies amount and move in one `ModelContext.edit(undoManager:)` change ("Move" if it moved), and does nothing when nothing changed.
- [ ] `EntryInspector` has the same fields; each change applies at once as one undoable change ("Move"); amount-only changes keep "Change Amount".
- [ ] No time field (plan Clarifications).
- [ ] After a move to another day the Log follows the food there and keeps it selected where rows are selectable (same mechanism as `followingSelectedMeal`); on iPhone the sheet closes and the Log shows the target day.
- [ ] Gate tests: iPhone sheet changes meal and date, the Log follows, undo restores; the Mac inspector changes the meal.
- [ ] `build`, `ios --changed`, `macos --changed` pass on the Mac VM (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Writes only through task 2's helper (and `FoodEntry.setAmount`). Labels "Meal" and "Date". Keep the fields outside the amount form's own rows (plan 68 rewrites that form).

## Input Dependencies
Task 2; plan 69 merged.

## Output Artifacts
Updated `EntryForm.swift` (`EntryAmountEditor`), `LogInspector.swift` (`EntryInspector`), `LogView.swift`, gate tests.

## Implementation Notes
<details>
`LogView` sets `followingSelectedMeal = true` before changing `day` (around line 494 at `a40ac8c`) so `onChange(of: day)` keeps the selection. Give the entry inspector and the sheet a callback reporting the destination day and entry, and do the same in `LogView`.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases of core functionality and integration points. Don't test framework behaviour, trivial getters or obvious code. Combine related scenarios into a few tests.
</details>

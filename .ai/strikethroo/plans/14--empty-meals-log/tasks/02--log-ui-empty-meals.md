---
id: 2
group: "log-ui"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "One coherent screen change (LogView, MealForm, EntryForm) that can't be split without leaving the Log half-working; the doc lines ride along."
---
# Empty meals in the Log, saved with their first food

## Objective
Show an unsaved empty meal per missing type in the Log, let + and ⌘N add unsaved meals through the Meal form, and save a meal together with its first food in one undoable edit. Update README and CLAUDE.md.

## Skills Required
SwiftUI (lists, sheets, TimelineView) and SwiftData edits through `ModelContext.edit(undoManager:_:)`.

## Acceptance Criteria
- [ ] `DayMealsList` merges saved meals with default empty meals (from `EmptyMeals.missingTypes`) and unsaved meals added with +, sorted by type order then time. The "No Meals" overlay is gone.
- [ ] Today's default empty meals show the current minute through a per-minute `TimelineView`; other days show typical times.
- [ ] An empty meal's header menu has only Edit Meal…; it has Add Food; identifiers `empty-meal-<Type>` (header), `empty-meal-add-<Type>` (Add Food), `empty-meal-actions-<Type>` (menu). VoiceOver label "<Type>, nothing logged, <time>".
- [ ] `MealForm` has an unsaved mode: Save returns time, type and note to `LogView` and never inserts. + / ⌘N append an unsaved meal; Edit Meal… on an empty meal updates it or creates one with a fixed time.
- [ ] `EntryForm` takes a saved meal or a pending empty meal; the add step inserts `Meal` and `FoodEntry` in one `edit` call, then `LogView` drops the consumed unsaved meal.
- [ ] Unsaved meals are cleared when `day` changes (including `onDayChange`), and are never written to SwiftData, `@AppStorage` or scene storage (`grep -n "insert\|AppStorage\|SceneStorage" HealthTracker/Log/MealForm.swift` shows no insert in the unsaved path).
- [ ] README and CLAUDE.md updated as the plan's Documentation section says.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Log/LogView.swift`, `MealForm.swift`, `EntryForm.swift`, `README.md`, `CLAUDE.md`. No HealthStore or schema change.

## Input Dependencies
Task 1's `EmptyMeals`.

## Output Artifacts
The accessibility identifiers above, used by task 3's UI tests.

## Implementation Notes
<details>
- Keep one `.sheet(item:)` and `.observes(sheet == nil)` (issue #34). New `LogSheet` cases for Add Food and Edit Meal on an empty meal, identified by the empty meal's id.
- Default empty meals never share a type with another meal, so sorting doesn't depend on the live time; only their header text needs `TimelineView(.everyMinute)`.
- Build the entry first (`FoodEntry.make`), and insert the meal only if that succeeded.
- In the unsaved MealForm mode, limit the DatePicker to the day being logged so the meal can't move to another day.
- App code can't be built on Linux; CI verifies it.
- No new tests here: the UI behaviour is covered by task 3's XCUITests.
</details>

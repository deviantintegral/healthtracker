---
id: 7
group: "app"
dependencies: [4, 6]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "Meal and entry editing plus day navigation in one screen; kept together because they share the day state and the entry flow."
---
# Log screen: meals by day, food entries and day navigation

## Objective
Replace the Log placeholder with the selected day's meals grouped by meal type in time order, with day navigation (date picker, previous/next, ⌘[ and ⌘] on Mac), adding meals (type defaulted from the time), adding entries by picking a Food and an amount, and editing or deleting entries and meals.

## Skills Required
swiftui, swiftdata.

## Acceptance Criteria
- [x] Day header with previous/next buttons and a date picker; ⌘[ / ⌘] move by a day in the focused window (View or Go menu commands via a focused value).
- [x] Meals for the day (in their own time zone) grouped by meal type, in time order, each listing entries with name, amount and energy in the chosen unit.
- [x] New Meal sheet: time (default now on today, noon on other days), type defaulted from `MealType.default(forHour:)`, note. Saves the current time zone identifier.
- [x] Add Entry: pick a Food (searchable), choose an amount (servings of a named size, or g/ml when convertible; non-convertible options hidden), preview energy; saves a `FoodEntry` snapshot. Edit amount re-scales; delete entry; delete meal (cascade) with confirmation.
- [x] Accessibility identifiers for the smoke test: `add-meal`, `meal-save`, `add-entry`, `entry-food-<name>`, `entry-amount`, `entry-save`.
- [x] CI builds the app.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Log/LogView.swift`, `MealForm.swift`, `EntryForm.swift`, `DayNavigation.swift`.

## Input Dependencies
Tasks 04, 06.

## Output Artifacts
Log screen; `MealForm` used by the New Meal command (task 08).

## Implementation Notes
<details>
No unit tests here; scaling and grouping are already tested in HealthCore/HealthStore. The smoke test covers the log flow.
</details>

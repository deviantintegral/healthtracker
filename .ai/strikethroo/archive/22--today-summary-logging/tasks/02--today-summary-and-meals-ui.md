---
id: 2
group: "today-ui"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swiftui
complexity_score: 5
---
# Today's summary and Meals section, with Add Food

## Objective
Rework `TodayView`: a headerless top summary with Calories Remaining (or Over) and Active Energy in large type, a Meals section with per-type energy and Add Food, and a Calories section with only Goal and Food.

## Skills Required
SwiftUI on iOS and macOS.

## Acceptance Criteria
- [ ] First section (no header): Calories Remaining / Calories Over as the larger figure and Active Energy, in `ViewThatFits` (side by side, else stacked), monospaced digits, energy unit setting. Each figure is one accessibility element read as label then value. `today-remaining` stays on Remaining's value (its displayed text stays e.g. "1,850 kcal"), new `today-active-energy` on Active Energy's.
- [ ] Fallbacks: Set a Goal (`today-set-goal`) instead of Remaining when there's no goal; "No activity data" plus iOS `ConnectHealthPrompt` instead of Active Energy.
- [ ] Meals section after the summary: Breakfast, Lunch, Dinner, Snack, each with today's energy ("≥" for a lower bound) or "Nothing logged", and an Add Food button (`today-add-<MealType>`, VoiceOver label "Add Food to <Meal>").
- [ ] Add Food presents `EntryForm(emptyMeal: .slot(type, on: day), undoManager:)` (plan 14's `EntryDestination.emptyMeal`; no new destination type) from one `.sheet(item:)` with `.observes(sheet == nil)`. On iOS Set a Goal's Settings sheet moves into the same item.
- [ ] The per-type input comes from the existing `meals` query filtered to `loggedDay == day`.
- [ ] Calories section keeps Goal and Food (`today-food`) only; Nutrients unchanged.
- [ ] No build warnings. Verified on a Mac VM or CI build (it can't build on Linux).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Today/TodayView.swift`. Uses `EntryForm`, `EmptyMeal`, `SettingsView`, and the HealthCore API from task 1.

## Input Dependencies
Task 1.

## Output Artifacts
New identifiers `today-active-energy`, `today-add-<MealType>`, `today-meal-<MealType>` for task 3.

## Implementation Notes
<details>
Hide each figure's caption from accessibility and give the value Text `.accessibilityLabel(caption)` and `.accessibilityValue(value)`, so `displayedText` (value first) still returns "1,850 kcal". Read `@Environment(\.undoManager)` and pass it to `EntryForm`.
</details>

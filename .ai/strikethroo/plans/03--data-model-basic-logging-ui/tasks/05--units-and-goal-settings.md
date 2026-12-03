---
id: 5
group: "app"
dependencies: [4]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
complexity_score: 3
---
# Unit preferences, formatting and calorie goal settings

## Objective
Add the per-device body-weight (kg/lb) and energy (kcal/kJ) unit settings with locale defaults, shared formatting helpers that every screen uses, and the calorie goal field and goal history in Settings.

## Skills Required
swiftui (AppStorage, Form, Measurement formatting).

## Acceptance Criteria
- [x] `@AppStorage` keys `bodyWeightUnit` (kg/lb) and `energyUnit` (kcal/kJ); defaults from `Locale.current.measurementSystem` (US → lb, otherwise kg; energy defaults to kcal, with kJ for locales whose food labels lead with kJ: AU, NZ).
- [x] Formatting helpers format energy (kcal stored) and weight (kg stored) in the chosen unit with `Measurement`, and parse user input in the chosen unit back to canonical units.
- [x] Settings > General has a Units section with both pickers, and a Calorie Goal section with a field in the chosen energy unit that saves a new `CalorieGoal` effective today (replacing a goal already effective today rather than duplicating it) and a read-only history, newest first.
- [x] CI builds the app.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Settings/UnitsSettingsSection.swift`, `HealthTracker/Settings/GoalSettingsSection.swift`, `HealthTracker/Shared/Units.swift`.

## Input Dependencies
Task 04 (models and goal query).

## Output Artifacts
Unit preferences and formatters used by every screen.

## Implementation Notes
<details>
The unit-conversion maths is trivial and lives in Foundation's `Measurement`, so no new tests here beyond what the smoke test covers.
</details>

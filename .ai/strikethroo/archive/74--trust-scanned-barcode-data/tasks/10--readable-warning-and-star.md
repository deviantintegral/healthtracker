---
id: 10
group: "contrast"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 2
execution_profile: "standard-implementation"
---
# Readable calorie goal warning and favourite star

## Objective
D11 outside To Review: `CalorieGoalWarningRow` keeps an orange icon with primary text; the unselected favourite star is full-opacity secondary.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] `CalorieGoalWarningRow` draws an orange triangle icon and its text in primary colour (`Label { Text } icon: { Image.foregroundStyle(.orange) }`).
- [ ] `FavoriteButton`'s unselected star renders `.secondary` at full opacity (find and fix the borderless button tint making it pale blue); the filled star stays yellow.
- [ ] `WeightGoalTests.testEvidenceWeightGoalFloorWarning` and a screenshot with an unselected star (existing evidence in the Log or Foods) show the change; `build` and `ios --changed` / `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Settings/WeightGoalSettingsSection.swift` (~239), `HealthTracker/Foods/Favorites.swift` (~50). Merge `main` first: plans 75 and 78 may have touched these views.

## Input Dependencies
None.

## Output Artifacts
Readable warning and star.

## Implementation Notes
<details>
For the star, try `.tint(.secondary)` on the button or `.buttonStyle(.plain)` with the existing `foregroundStyle`; confirm in light and dark screenshots.
</details>

---
id: 3
group: "food-form"
dependencies: [1, 2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# More Nutrients, flag field names and the Energy caution

## Objective
Show only the 13 always-shown nutrients with the rest under a More Nutrients disclosure, name each scan flag's field, and caution when Energy is empty (plan 73, B2, B6, B21).

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] The Nutrition section shows the always-shown nutrients (task 1) in label order with indent, then a "More Nutrients" disclosure (identifier `food-more-nutrients`) with the collapsed ones, no indent.
- [ ] It starts open per task 1's rule (draft values and the form's `flags`), read once at init; afterwards it's view state. Flags under collapsed fields stay under their fields.
- [ ] The focus chain (task 2) includes More Nutrients fields only while it's open.
- [ ] `FlagNotes` shows each message as one localised "\(field): \(message)" string using `LabelField.displayName` (localised); its VoiceOver label keeps "Check this value:".
- [ ] Under the Energy row, when `draft.nutrients[.energy] == nil`, a secondary caption (identifier `food-energy-caution`) reads "Without energy, this food adds nothing to your calories."; not a flag icon. Save stays enabled.
- [ ] Mac VM `build` shows no warnings; `ScanFlowTests` still finds `flag-brand` (identifier unchanged).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Foods/FoodForm.swift`. `DisclosureGroup` inside a `Section`; `String(localized:)` with interpolation (ui-text rule 14).

## Input Dependencies
Task 1 (HealthCore API), task 2 (focus chain).

## Output Artifacts
Updated form used by tests in task 5.

## Implementation Notes
<details>
- `@State private var moreNutrientsShown: Bool` initialised in `init` from the HealthCore rule with `draft.nutrients` and `flags`.
- Pass `indent: false` (or similar) to `nutrientField` for More Nutrients rows.
- Localise the field name like `Nutrient.name` is today (`LocalizedStringKey`/`String(localized:)` of the English name).
- Grep `HealthTrackerUITests` for old flag text before changing it (only `flag-brand` identifier is used at time of planning).
- Energy caution shows in Edit Food too (plan clarification).
</details>

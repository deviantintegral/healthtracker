---
id: 3
group: "app-ui"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 6
complexity_notes: "Shared by four screens and the inspector's undo; follows existing patterns."
execution_profile: "standard-implementation"
---
# Amount screen: named units, ½ stepper, details

## Objective
Draw the new rules in `AmountFields`/`AmountForm`/`EntryInspector`, add A11/A12/A19/A22 details, and pass food names to the default.

## Skills Required
SwiftUI (iOS and macOS).

## Acceptance Criteria
- [ ] Picker lists `rules.units` with labels ("Serving (30 g)", "Package (500 g)", "1 cup (244 g)"); a user pick applies the switching rule via the picker's selection setter only.
- [ ] No preset row; a ½ stepper (`amount-stepper`) shows for named units; the inspector commits a stepper tap as one "Change Amount" step and compares stored vs shown amounts directly.
- [ ] Full-name row and inline title on iOS; protein/carbs/fat preview (not in the inspector); confirm "Log" in Add Food, "Save" elsewhere (`entry-save` kept); `displayText` drops "1 ×".
- [ ] `Food.suggestedAmount` passes the food name; reference AmountForm passes its name.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings (or CI).

## Technical Requirements
`HealthTracker/Log/EntryForm.swift`, `LogInspector.swift`, `HealthTracker/Foods/RecipeEditor.swift`, `HealthTracker/Shared/Units.swift`, `Packages/HealthStore/Sources/HealthStore/QuickLogging.swift`.

## Input Dependencies
Task 1.

## Output Artifacts
The updated amount screen.

## Implementation Notes
<details>
Never hand SwiftUI a fresh `Binding(get:set:)` as a focused value or inspector binding (#194); a Picker selection binding is fine. Keep choice/quantity as `@State`.
</details>

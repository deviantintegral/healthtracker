---
id: 6
group: "app"
dependencies: [3, 5]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
complexity_score: 5
---
# Editor review, Method and Source sections

## Objective
Let `RecipeEditor` start from an import (notice, resolved rows with a "matched from" caption, unresolved rows resolved through `IngredientPicker` with a starting search and pre-filled amount) and show Method and Source sections for every recipe, saved through `RecipeStore.save`.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] Unresolved rows show the original line, a warning icon and a VoiceOver label; Save is disabled with a footer while any remain.
- [ ] Method (multi-line) and Source (link with validation footer and Open Link) sections after Nutrition, identifiers `recipe-method`, `recipe-source`, `recipe-source-open`; invalid link disables Save.
- [ ] Editor changes are additive and kept in separate views where possible (plan 18 also edits the editor).
- [ ] Builds on the Mac VM for macOS and iOS.

## Technical Requirements
SwiftUI.

## Input Dependencies
Tasks 3 and 5.

## Output Artifacts
Updated `RecipeEditor`, `IngredientPicker`.

## Implementation Notes
<details>
Follow the plan's "Editor Review" and "Stored Method and Source Link" editor bullets.
</details>

---
id: 3
group: "healthstore"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - swift
  - swiftdata
complexity_score: 6
complexity_notes: "Undo, reference copies and recipe recalculation meet here; it stays one unit because planning and importing share the same matching decisions."
execution_profile: "demanding"
---
# RecipeShareImporter in HealthStore

## Objective
Plan and perform an import: decide per food (reference match, barcode match, suggestion, new), then write everything in one undoable "Import Recipe" edit through `ReferenceFoodStore` and `RecipeStore.save`.

## Skills Required
swift, swiftdata

## Acceptance Criteria
- [x] A plan gives per-food outcomes; any match requires every amount using the food to convert (`StaleIngredients`); recipes are always new, with a same-name note.
- [x] Import inserts in one `ModelContext.edit` named "Import Recipe", saving recipes innermost first via `RecipeStore.save`; reference foods only through `ReferenceFoodStore.food(for:in:)`; a reference ID missing from the catalogue becomes an ordinary food without `referenceID`. Any thrown save rolls back everything.
- [x] `RecipeIngredientDraft(snapshot:amount:)` for ingredients deleted at the sender.
- [x] Preview nutrition per serving computed from the chosen labels.
- [x] Tests: empty-store round trip (same nutrition), existing reference copy and barcoded food reused, suggestion accepted and declined, a non-converting amount gives no suggestion, undo removes everything.

## Technical Requirements
`Food.duplicateCandidates(for:in:)`, `BarcodeFoodStore.existingFood`, `ReferenceCatalogue`, `ModelContext.edit(undoManager:_:)`.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
`Packages/HealthStore/Sources/HealthStore/RecipeShareImporter.swift`, tests.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; meaningful tests only (custom logic, critical paths, edge cases), not framework or trivial code.
</details>

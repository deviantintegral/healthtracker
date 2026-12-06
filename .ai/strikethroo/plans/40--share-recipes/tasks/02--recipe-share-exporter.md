---
id: 2
group: "healthstore"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - swift
  - swiftdata
complexity_score: 4
execution_profile: "standard-implementation"
---
# RecipeShareExporter in HealthStore

## Objective
Build a `SharedRecipe` from one recipe: the recipe, every nested recipe and every ingredient food, mapped with the backup exporter's food mapping, private fields cleared. Refuse recipes that need fixing.

## Skills Required
swift, swiftdata

## Acceptance Criteria
- [ ] `RecipeShareExporter` walks ingredients depth-first, collecting each food once; ids are file-local.
- [ ] Shared: name, brand, labelBasis, servingSizes, nutrients, barcode, referenceID, recipe fields (servings, cooked weight, incomplete nutrients, ingredients, method, source URL) and a recipe's thumbnail. Private: notes, isFavorite, createdAt, modifiedAt, rating, a plain food's thumbnail, an ingredient's `createdAt`.
- [ ] A check returns why a recipe can't be shared (stale ingredient or loop, in it or a nested recipe), and the exporter throws it.
- [ ] A test lists every `HealthBackup.Food` and `HealthBackup.RecipeIngredient` field as shared or private (via `Mirror`) and fails on an unlisted field.
- [ ] HealthStore tests pass on the Mac VM (`scripts/mac-vm/run.sh packages`).

## Technical Requirements
Reuse the per-food mapping from `BackupExporter` (extract it into an internal function both use).

## Input Dependencies
Task 1.

## Output Artifacts
`Packages/HealthStore/Sources/HealthStore/RecipeShareExporter.swift`, tests.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; meaningful tests only (custom logic, critical paths, edge cases), not framework or trivial code.
</details>

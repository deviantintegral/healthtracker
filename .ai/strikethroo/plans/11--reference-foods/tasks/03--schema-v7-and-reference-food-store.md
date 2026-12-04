---
id: 3
group: "store"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swiftdata
  - unit-testing
complexity_score: 5
---
# SchemaV7 with Food.referenceID, ReferenceFoodStore, undo, backup and recipes

## Objective
Add SchemaV7 (`Food.referenceID: String?`) with a lightweight V6→V7 stage, `ReferenceFoodStore.food(for:in:)`, undo and backup coverage, and recipe drafts that copy a reference food inside the recipe save.

## Skills Required
SwiftData under CloudKit rules; Swift Testing.

## Acceptance Criteria
- [x] `SchemaV7` copies V6 and adds only `Food.referenceID`; V6 is frozen and kept; the migration plan lists V2–V7 with a lightweight V6→V7 stage.
- [x] `ReferenceFoodStore.food(for:in:)` reuses the oldest copy or creates one (published name, no brand, per 100 g, portions, nutrients).
- [x] `referenceID` is in `UndoableModels.swift`, the backup format (HealthCore record, exporter, restorer, docs) and both completeness tests.
- [x] `RecipeIngredientDraft` can hold a reference food; `RecipeStore.save` copies it in the same edit.
- [x] HealthStore tests (create, reuse, oldest wins, one-step undo with an entry, migration) pass on macOS CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Apple-only HealthStore, verified on macOS CI (`swift test --package-path Packages/HealthStore`).

## Input Dependencies
Task 1's `ReferenceFood`.

## Output Artifacts
The V7 model and store helper for task 4.

## Implementation Notes
<details>

- Keep `SchemaV6.swift` frozen (remove its typealiases); move the `SchemaV6.X` extensions to `SchemaV7.X`.
- Test philosophy: write a few tests, mostly integration. Cover migration, reuse and undo.
</details>

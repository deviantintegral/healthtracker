---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swift
  - file-formats
complexity_score: 6
complexity_notes: "One cohesive Foundation-only format (codec, validation, preview, order). Splitting would separate the validation from the decoder that must run it."
execution_profile: "demanding"
---
# SharedRecipe format, codec and validation in HealthCore

## Objective
Add the `.htrecipe` file format to HealthCore: `SharedRecipe`, `SharedRecipeCodec` (zip with `recipe.json` and `photos/`), whole-file validation, the import order and the preview calculation, with Linux tests and a committed fixture. Make the backup codec recognise a recipe file (and the recipe codec a backup) so each can name the right command.

## Skills Required
swift, file-formats

## Acceptance Criteria
- [x] `SharedRecipe` (`format` "healthtracker-recipe", `formatVersion` 1, `exportedAt`, `appVersion`, `recipeID`, `foods: [HealthBackup.Food]`) and `SharedRecipeCodec.encode/decode`.
- [x] `recipe.json` uses the backup's JSON conventions; photos are stored `photos/food-<id>.jpg` entries through the same photo-path code as `HealthBackupCodec` (shared, not copied).
- [x] Decode errors: not a recipe, a backup (zip holds `backup.json`), damaged, newer version, too large. `HealthBackupCodec.decode` throws a distinct error for a zip holding `recipe.json`.
- [x] Validation refuses: root missing or not a recipe, a recipe without a name or valid servings, a food without name, basis or nutrients, a dangling `foodID`, an amount <= 0 or not convertible against its food in the file, a loop (`RecipeGraph`), oversized input.
- [x] Import order (innermost first, root last; only foods the root reaches) and a preview of per-serving nutrition via `RecipeCalculator`.
- [x] Fixture `Tests/HealthCoreTests/Fixtures/shared-recipe-v1.htrecipe` (codec output; re-encoding reproduces the bytes) with a recipe photo, a nested recipe, a reference food, a barcoded food and a deleted ingredient.
- [x] `cd Packages/HealthCore && swift test` passes with no warnings; `unzip -t` on the fixture is OK.

## Technical Requirements
Foundation only. Reuse `ZipArchive` (its `write` throws), `HealthBackupCodec`'s date and data strategies and `PhotoFiles`, `RecipeGraph`, `RecipeCalculator`, `ServingScaler`.

## Input Dependencies
Plan 36's `Archive/ZipArchive.swift` and `Backup/HealthBackupCodec.swift`.

## Output Artifacts
`Sources/HealthCore/Backup/SharedRecipe.swift`, `SharedRecipeCodec.swift`, tests and fixture. Consumed by tasks 2, 3 and 5.

## Implementation Notes
<details>
- Generalise `HealthBackupCodec.PhotoFiles` to take `foods` and optional pending scans, and factor the encoder and decoder construction into internal helpers both codecs use.
- Size cap: refuse input over 50 MB before reading.
- Foods not reached from the root are ignored (not validated, not imported).
- Test philosophy: write a few tests, mostly integration; test custom logic (validation, order, preview), not framework code.
</details>

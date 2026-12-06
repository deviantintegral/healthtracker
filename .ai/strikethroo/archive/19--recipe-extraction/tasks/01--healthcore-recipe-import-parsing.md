---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift
  - text-parsing
complexity_score: 6
complexity_notes: "Several small deterministic parsers; kept together because they share one draft type and one fixture set, and each is Linux-tested."
---
# HealthCore recipe import parsing

## Objective
Add the Foundation-only pieces that turn a web page or OCR text into an `ImportedRecipe` draft: the schema.org Recipe JSON-LD reader, page text cleanup, the method splitter, the link helper, the yield parser and the ingredient line parser.

## Skills Required
Swift (Foundation only), text parsing.

## Acceptance Criteria
- [ ] `ImportedRecipe` value type (name, servings, yield text, ingredient lines with an "uncertain" flag, method, source link) in `Packages/HealthCore/Sources/HealthCore/RecipeImport/`.
- [ ] Recipe block reader handles a plain object, a list, `@graph`, `@type` as a list, entity-encoded strings, malformed blocks, and `recipeInstructions` as a string, strings, `HowToStep`s and `HowToSection`s.
- [ ] Page text cleanup, method splitter (heading found, next heading, cap, no heading), link helper (no scheme, http upgrade, non-web schemes refused, blank), yield parser, ingredient line parser (fractions, unicode fractions, ranges, decimal commas, metric-in-parentheses, notes, section headers) are tested.
- [ ] HTML fixtures are hand-written under `Tests/HealthCoreTests/Fixtures`.
- [ ] `cd Packages/HealthCore && swift test` exits 0 on Linux.

## Technical Requirements
Foundation `JSONSerialization`, regular expressions. Reuse `SpokenText` (number words, fractions, unit synonyms, `measures`) where it fits.

## Input Dependencies
None.

## Output Artifacts
`ImportedRecipe`, `RecipeBlockReader`, `RecipePageText`, `RecipeMethodSplitter`, `RecipeLink`, `RecipeYield`, `IngredientLineParser`, `ParsedIngredientLine`.

## Implementation Notes
<details>
Follow the plan's "Imported Recipe Draft (HealthCore)" section and its clarifications on method flattening, the link helper and yields. Test philosophy: write a few tests, mostly integration; test custom parsing logic and edge cases, not Foundation itself.
</details>

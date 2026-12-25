---
id: 5
group: "healthcore-cross-check"
dependencies: [4]
status: "completed"
created: 2026-12-22
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Read clear nutrient rows from OCR text

## Objective
HealthCore reads the nutrient rows a panel's OCR text states clearly, as the raw rows the normaliser already understands, so the cross-check (task 6) can compare them with the model's rows.

## Skills Required
swift (text parsing in HealthCore), swift-testing.

## Acceptance Criteria
- [ ] A HealthCore function takes a panel's `RecognizedPage` and returns raw nutrient rows (`ScannedLabel.NutrientRow`: name, amount, unit as printed). It uses the lines of the table's cells when Vision found a table, otherwise `prominentLines` (one entry per recognised line, in any order), otherwise the transcript's lines.
- [ ] A row is returned only when it is clear: one nutrient name (`NutrientNameMatcher`) directly followed by one amount (`LabelNumber`) in a unit that fits the nutrient (`LabelUnit`; none is allowed for Calories). Percentages are ignored.
- [ ] A line naming two nutrients gives two rows only when each name is directly followed by its own amount ("Saturated 1 g + Trans 0 g").
- [ ] A name followed by two amounts (a two-column label) gives no row. Two lines that state different amounts for one nutrient give no row for it.
- [ ] Rows `NutrientNameMatcher` ignores ("Calories from Fat", omega-3) and unknown rows give nothing.
- [ ] Damaged first letter (the user's decision after the first run): when a row's name matches no nutrient, its first word is tried with one letter added in front ("odium", "alcium") and with its first letter replaced ("botassium"). It counts when exactly one nutrient name of 6 or more letters fits. Tests cover all three rows, a short name that must not match ("con" is not iron), and a word that fits no nutrient.
- [ ] The evaluation's attribution (`Attribution.nutrient` in `Packages/HealthCore/Sources/LabelScanEvaluation/Attribution.swift`) takes its OCR line from this reader's clear rows first, so it no longer picks ingredient lines ("salt", "Calcium hydroxide"). A test covers the Doritos lines below.
- [ ] Tests cover, on hand-written OCR text: a bilingual Canadian panel ("Fat / Lipides 8 g", "11 %" in the next cell), "Calories 140" with and without a "% Daily Value" cell, kJ and kcal rows, decimal commas, "<1 g", per 100 g panels, salt, the two-nutrient line, the two-column line, disagreeing lines, and a transcript-only page.
- [ ] `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` passes on Linux.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/LabelScanning/`: `NutrientNameMatcher.swift`, `LabelText.swift` (`LabelNumber`, `LabelUnit`, `foldedWords`), `LabelNormalizer.swift`. Foundation only.

## Input Dependencies
Task 4: the committed recordings (real OCR text to check the rules against) and whether the clipped-name rule is needed. Task 1: `RecognizedPage` in HealthCore.

## Output Artifacts
The OCR row reader, used by task 6.

## Implementation Notes
<details>

- Put it in a new file beside the normaliser, for example `OCRNutrientRows.swift`. Return raw rows, not values: task 6 passes them through `LabelNormalizer.normalize` so kJ to kcal, salt to sodium and canonical units keep one implementation.
- First-run findings (PR #395): only Dole's panel has table rows. A cell can hold several lines (`"Carbohydrate / Glucides 35 g\nSugars / Sucres 33 g\n33 %"`), so split cells on newlines and scan each line. The other four panels have no table: use `prominentLines`, which keeps each recognised line apart. The transcript joins some (`Colesterol / Cholestérol 0 mg odium 170 mg`); use it only when there are no lines.
- Real lines to handle, from the Doritos recording: `Colesterol / Cholestérol 0 mg`, `odium 170 mg`, `botassium 100 mg`, `alcium 50 mg`, `con / Fer 0.3 mg`, `Prein / Protéines 2 g`, `Carbohyoate / Glucides 17 g`, `Saturated saturés 1 g`, `+ Trans / trans 0 g`. Ingredient lines must give nothing: `cheese, potassium chloride, onion`, `and artificial flavour), Calcium`, `cheddar che se, salt,`. Dole has `Calorie s 150`, which gives no row (don't join split words).
- Scanning a line: split it into tokens; find each run of words `NutrientNameMatcher.match` maps to a nutrient (or salt); the amount must be the next token or tokens ("8 g", "8g", "0,5 g", "<1 g", "140" for Calories). `LabelNormalizer.splitAmount` shows how "4g" is split; reuse that logic rather than copying it (make it internal if needed).
- "Fits the nutrient": grams, milligrams or micrograms for a mass nutrient; kcal, cal or kJ, or no unit, for energy. A bare number after a mass nutrient's name is not clear.
- A bilingual name ("Fat / Lipides", "Iron / Fer") is one nutrient: both halves match the same nutrient. "Saturated / saturés 1 g" is saturated fat, and "+ Trans / trans 0 g" is trans fat.
- kJ and kcal for energy are two rows with different units, not a disagreement; return both.
- Check the rules against the recordings' real OCR text in `LabelScanningEvaluation/Fixtures/*/recording.json` while developing (task 8 turns that into a test). If real rows fail a rule above for a reason the plan didn't foresee, report it rather than loosening the rule silently.
- No UI text is added here.
- Test philosophy ("write a few tests, mostly integration"). Write tests for: custom business logic and algorithms; critical user workflows and data transformations; edge cases and error conditions in core functionality; integration points between components; complex validation or calculation logic. Do not write tests for: third-party library and framework functionality; simple CRUD without custom logic; trivial getters/setters and static configuration; obvious functionality that would break immediately if incorrect. Combine related scenarios into one test where it reads well.

</details>

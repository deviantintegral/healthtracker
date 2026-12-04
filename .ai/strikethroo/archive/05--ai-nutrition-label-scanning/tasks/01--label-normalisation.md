---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swift
  - swift-testing
complexity_score: 5
---
# Normalise scanned label values in HealthCore

## Objective
Turn a model's raw label reading (names, number strings, units, basis phrase) into plan 3's value types: `LabelBasis`, `ServingSize`s and `NutrientValues` in canonical units, with English and French nutrient names, decimal commas and kJ/kcal handled deterministically on Linux.

## Skills Required
swift, swift-testing.

## Acceptance Criteria
- [x] `ScannedLabel` (Foundation-only, Codable, Sendable): name, brand, net quantity, basis text, extra serving texts, nutrient rows (name, amount text, unit text) and the model's uncertain field names. This is the contract the LabelScanning package fills.
- [x] `LabelNumber.parse` handles `"2,5"`, `"2.5"`, `"1 234"`, `"<1"`, `"0"`, and fractions such as `"2/3"` and `"1 1/2"`.
- [x] Nutrient name matching maps English and French label names and synonyms (for example "Lipides", "saturés", "Glucides", "Fibres", "Sucres", "Protéines", "of which sugars", "Calories", "Énergie") to `Nutrient` cases; unknown names are returned as unmapped.
- [x] Unit conversion to `Nutrient.unit`: g/mg/µg/mcg; kJ to kcal when only kJ is present; kcal kept when both are present.
- [x] Basis phrases parse: "Per 2/3 cup (55 g)", "per 1 cup (250 mL) / pour 1 tasse (250 mL)", "pour 100 g", "per 100 ml", "Amount per serving 1/2 cup (125 mL)".
- [x] `LabelNormalizer.normalize(_:)` returns name, brand, basis, serving sizes, nutrients and unmapped row names.
- [x] `NutritionPanelDetector.isLikelyPanel(text:)` returns true for OCR text with nutrition keywords (used by the Mac front/panel guess).
- [x] `cd Packages/HealthCore && swift test` exits 0 with tests covering an English Canadian panel, a French/bilingual panel, a per-100 g EU panel, kJ-only and kJ+kcal panels, decimal commas and each basis phrase.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only, under `Packages/HealthCore/Sources/HealthCore/LabelScanning/`. No model or Apple-only imports.

## Input Dependencies
Plan 3's `Nutrient`, `NutrientValues`, `LabelBasis`, `ServingSize`, `EnergyUnit`.

## Output Artifacts
`ScannedLabel`, `NormalizedLabel`, `LabelNormalizer`, `NutritionPanelDetector` for tasks 2, 4 and 8.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- Match names case- and diacritic-insensitively and strip punctuation. Check longer, more specific phrases first ("saturated", "trans", "added sugars", "of which sugars") so "Fat" doesn't swallow "Saturated fat".
- Bilingual rows look like "Fat / Lipides": try each side of "/".
- "Calories" with no unit means kcal. Canadian labels write "Calories 150".
- A serving name is the text before the parenthesised weight ("2/3 cup"); grams or ml from the parentheses become `ServingSize.grams`/`milliliters`.
- `<1` parses as 1 (the label's upper bound); keep it simple.
</details>

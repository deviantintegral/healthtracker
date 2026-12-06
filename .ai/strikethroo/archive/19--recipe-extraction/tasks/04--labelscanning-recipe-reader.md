---
id: 4
group: "labelscanning"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - foundation-models
  - swift
complexity_score: 5
---
# Recipe reader and import pipeline in LabelScanning

## Objective
Read a recipe's title, yield and ingredient lines from photos or page text with the on-device model, behind the same model selection as label scanning, returning the OCR or page text in every outcome.

## Skills Required
Foundation Models, Swift.

## Acceptance Criteria
- [ ] `@Generable` recipe output and a Foundation Models recipe reader using the guided-first, transcribe-then-generate fallback and a text-only path, within `PromptBudget`.
- [ ] `ScanModel` gains an optional recipe reader; `ScanModel.onDevice()` provides one.
- [ ] `RecipeScanner` returns a draft, unavailable with reason, or failed, always with the OCR/page text.
- [ ] Stub-model tests cover draft, unavailable and failure. `grep -rnE 'URLSession|import Network' Packages/LabelScanning` has no matches.

## Technical Requirements
FoundationModels, Vision via `DocumentReader`.

## Input Dependencies
Task 1's `ImportedRecipe`.

## Output Artifacts
`RecipeReader`, `FoundationModelRecipeReader`, `RecipeScanner`, `RecipeScanOutcome`.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration; stub the model and test the pipeline's outcomes only.
</details>

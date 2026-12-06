---
id: 2
group: "label-scanning"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swift
  - foundation-models
complexity_score: 4
execution_profile: "standard-implementation"
---
# Greedy sampling and the app's language in the scanner

## Objective
Every label-reading model request uses greedy sampling, the instructions name the scan language, OCR lists it first, and the app passes its bundle's preferred localization.

## Skills Required
swift, foundation-models

## Acceptance Criteria
- [ ] Every `respond(` in `FoundationModelLabelReader.swift` passes `GenerationOptions(sampling: .greedy)`.
- [ ] `LabelReaderInput` carries a `ScanLanguage`; `FoundationModelLabelReader.instructions(for:)` names it for the product name, a bilingual brand and the basis; nutrient rows keep the English name. The `name` guide no longer says "English if the label is bilingual".
- [ ] `LabelScanner(models:pageReader:language:)` and `DocumentReader(language:)` take the language (default English); OCR uses `language.recognitionLanguages`.
- [ ] `LabelScanService` passes `Bundle.main.preferredLocalizations.first`.
- [ ] A stubbed test checks the reader gets the language and the instructions for "en" and "fr" name English and French.
- [ ] LabelScanning tests pass on the Mac VM or CI, warning-free.

## Technical Requirements
Foundation Models `GenerationOptions`; Vision recognition languages.

## Input Dependencies
Task 1.

## Output Artifacts
Changed `LabelScanner.swift`, `FoundationModelLabelReader.swift`, `DocumentReader.swift`, `LabelScanService.swift`.

## Implementation Notes
<details>
The transcribe-first fallback stays; both of its requests use greedy options. Tests: meaningful only, per the test philosophy (a few tests, mostly integration).
</details>

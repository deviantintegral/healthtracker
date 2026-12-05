---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift
complexity_score: 2
execution_profile: "standard-implementation"
---
# Scan language in HealthCore

## Objective
Decide, in Linux-testable code, which language a label scan prefers: its English name for the prompt and the OCR language order.

## Skills Required
swift

## Acceptance Criteria
- [ ] `ScanLanguage(identifier:)` in `Packages/HealthCore/Sources/HealthCore/LabelScanning/ScanLanguage.swift` gives `name` ("English", "French", …) and `recognitionLanguages` (identifiers, that language first, then whichever of en/fr isn't it).
- [ ] Tests cover "en", "fr", "fr-CA" and an unrelated language (for example "de": de, en, fr).
- [ ] `cd Packages/HealthCore && swift test` passes.

## Technical Requirements
Foundation only. The English name comes from `Locale(identifier: "en").localizedString(forLanguageCode:)`, falling back to the code.

## Input Dependencies
None.

## Output Artifacts
`ScanLanguage` for LabelScanning and the app.

## Implementation Notes
<details>
Normalise the identifier to its language code (the prefix before "-" or "_"), lowercased. `english` is a static convenience. Tests: meaningful only, per the test philosophy (a few tests, mostly integration).
</details>

---
id: 3
group: "label-scanning"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Repeat evaluation

## Objective
The opt-in evaluation scans each fixture 3 times and reports OCR and draft agreement, with the macOS version; a stubbed test covers the comparison on CI.

## Skills Required
swift, swift-testing

## Acceptance Criteria
- [ ] A shared helper in the LabelScanning test target scans N times (and reads OCR with the page reader on each run) and reports: OCR identical, drafts identical, each run's strategy, and for mismatches the differing fields with each run's values.
- [ ] `EvaluationTests` uses it with 3 runs, keeps the accuracy table for run 1, adds "Products with identical drafts across runs: N/M", names the macOS version in the header, and has a longer time limit.
- [ ] A stubbed `LabelScannerTests` test with a reader that answers differently on each call shows the drafts differ and lists the differing fields; a constant reader shows identical.
- [ ] The evaluation is skipped without `LABEL_SCANNING_EVALUATION=1`.

## Technical Requirements
Swift Testing, `LabelDraft` (Equatable).

## Input Dependencies
Task 2.

## Output Artifacts
`RepeatScans.swift` (test target), changed `EvaluationTests.swift`, `LabelScannerTests.swift`.

## Implementation Notes
<details>
Tests: meaningful only, per the test philosophy (a few tests, mostly integration).
</details>

---
id: 10
group: "evaluation"
dependencies: [4]
status: "completed"
created: 2026-12-03
skills:
  - swift
  - swift-testing
complexity_score: 5
---
# Device-run evaluation harness, expected values and fixture template

## Objective
Measure real scanning accuracy on the committed fixtures: per-product expected-values files, a template and instructions, and an evaluation test that runs the full pipeline on an Apple Intelligence device and writes a per-field accuracy report. Excluded from CI.

## Skills Required
swift, swift-testing.

## Acceptance Criteria
- [x] `expected.json` for each of the 4 fixture products (name, brand, basis, serving weight/volume, nutrients in canonical units), clearly marked as drafts to verify against the physical labels.
- [x] `LabelScanningEvaluation/Fixtures/expected.template.json` and README instructions for adding a product (crop, strip metadata, write expected values, review before committing).
- [x] `EvaluationTests` (in the LabelScanning package's test target, sharing its fixture helpers) runs only when `LABEL_SCANNING_EVALUATION=1` and the on-device model is available. It scans each fixture and reports per-field exact or within-tolerance accuracy, flag precision (share of flags on fields that were wrong) and recall, latency per scan, model tier and strategy, writes a Markdown report and attaches it to the test result.
- [x] Without the variable (as on CI), the evaluation is skipped and the CI run passes.
- [x] An `ExpectedValues` decoding test (runs on CI) loads every `expected.json`, so malformed files fail CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Swift Testing `.enabled(if:)`, `Attachment.record`, `ContinuousClock` for latency, LabelScanning `LabelScanner`.

## Input Dependencies
Task 4 (`LabelScanner`).

## Output Artifacts
Evaluation report (run by the user on device; not yet run).

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- Tolerance: nutrients within max(0.5 unit, 5 %); energy within 5 kcal; names compared case-insensitively.
- Run on a Mac: `LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation`. On iPhone it needs an app-hosted test target or debug runner; document the Mac route and note the iPhone route as future work if not built.
</details>

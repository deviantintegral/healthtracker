---
id: 3
group: "label-scanning"
dependencies: [2]
status: "completed"
created: 2026-12-07
skills:
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# Evaluation reports per-stage timing through the prepared path

## Objective
`RepeatScans` and `EvaluationTests` run every scan through the prepared path (prepare, wait for the early work, then scan), and report per run and on average: per-stage seconds, time before Read Label and time after it.

## Skills Required
Swift Testing.

## Acceptance Criteria
- [ ] Each run's line shows the time after Read Label, before it, and per-stage seconds.
- [ ] The report ends with an average table per stage, before, after and total.
- [ ] A stubbed test with fixed delays checks the timings and the table; the evaluation suite is still skipped without `LABEL_SCANNING_EVALUATION=1`.

## Technical Requirements
Swift Testing, the stubs in `LabelScannerTests`.

## Input Dependencies
Task 2.

## Output Artifacts
Updated `RepeatScans.swift`, `EvaluationTests.swift`, tests.

## Implementation Notes
<details>
No second pass: three scans per fixture as today. Tests: write a few, mostly integration; don't test trivial formatting beyond what the report needs.
</details>

---
id: 3
group: "ci"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - github-actions
complexity_score: 3
execution_profile: "docs-and-config"
---
# CI check of what the built apps carry

## Objective
Fail CI if the watch app carries data files or a HealthCore resource bundle, or if the iOS or Mac app lacks the data bundle.

## Skills Required
github-actions

## Acceptance Criteria
- [x] After the iPhone job's `build-for-testing`, a step checks the embedded `HealthTrackerWatch.app` has no `ReferenceFoods.json`, no `Barcodes-*` and no `HealthCore_*.bundle`, and that `HealthTracker.app` has `HealthCore_HealthCoreReferenceData.bundle` with `ReferenceFoods.json` and at least two `Barcodes-*` files.
- [x] The macOS job checks the Mac app (`Contents/Resources`) the same way after its test step.
- [x] Barcode files are matched by the `Barcodes-` prefix.
- [x] `actionlint` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
GitHub Actions shell steps, `find`.

## Input Dependencies
Task 2.

## Output Artifacts
CI steps in `.github/workflows/ci.yml`.

## Implementation Notes
<details>
Use one shared script so both jobs run the same check.
</details>

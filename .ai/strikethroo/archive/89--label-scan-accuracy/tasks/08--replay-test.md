---
id: 8
group: "healthcore-cross-check"
dependencies: [7]
status: "completed"
created: 2026-12-22
skills:
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Replay the recordings through HealthCore on Linux

## Objective
A HealthCore test builds a draft from every recorded run of every fixture and scores it against `expected.json`, so the measured accuracy of HealthCore's rules is checked on Linux and in CI and can't regress unnoticed.

## Skills Required
swift-testing (a data-driven test over committed files).

## Acceptance Criteria
- [ ] A test in `HealthCoreTests` loads each `LabelScanningEvaluation/Fixtures/<product>/recording.json` and `expected.json`, calls `LabelDraftBuilder.build` with each run's recorded reading and OCR text, and scores it with task 1's scoring.
- [ ] It fails when any field outside a committed list of known misses is wrong, flagged or not, and when a listed miss's flagged state differs from the list. It also fails when a listed miss is no longer a miss, so the list can't go stale.
- [ ] The known-miss list is in the test file, one entry per fixture, field and run, each with a short reason from task 4's findings.
- [ ] No field that is right in every run of the first run's recordings (without the cross-check) is wrong in any replayed run. Each of the six nutrient misses is right or flagged in every run. If either is false, stop and report what the recordings show; do not add the field to the known-miss list to make the test pass.
- [ ] The test prints, for each fixture and run: fields right, wrong and flagged, wrong and unflagged, and flags by reason.
- [ ] `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` passes on Linux, and the test's printed score is included in the task's report.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Tests/HealthCoreTests`, the `LabelScanEvaluation` product, the committed recordings and expected values.

## Input Dependencies
Tasks 5 to 7 (the cross-check and grounding), task 4 (recordings and findings), task 1 (scoring and recording type).

## Output Artifacts
The replay test and its known-miss list, which task 12 updates after the final run.

## Implementation Notes
<details>

- Find the fixtures from `#filePath`, as `Packages/LabelScanning/Tests/LabelScanningTests/Fixtures.swift` does (walk up to the repository root, then `LabelScanningEvaluation/Fixtures`). The files are outside the package, so don't declare them as resources.
- A fixture with no `recording.json` is skipped with a recorded note, not a failure, so the test passes on a branch where a fixture is new. Require at least one recording so the test can't pass vacuously.
- For "right before the cross-check", build each run's draft twice: once with `LabelDraftBuilder.build(from: reading)` and once with the OCR text. Compare the two scores field by field.
- Expected known misses after tasks 5 to 7, from #175's report (the recordings decide): names and brands the grounding flag can't fix (Just Soup's name and brand, Old El Paso's brand, Dole's word order), plus any nutrient row OCR didn't state clearly, which must then be flagged.
- CI already runs this test when a recording or an `expected.json` changes: `.github/workflows/ci.yml` only skips the `linux` job for `.md` files and the listed docs paths. No workflow change is needed; confirm that by reading the `skip` pattern in the `changes` job.
- This task changes tests only. If the replay shows a rule in tasks 5 to 7 is wrong, report it; fix it there, not by weakening this test.
- Test philosophy ("write a few tests, mostly integration"). Write tests for: custom business logic and algorithms; critical user workflows and data transformations; edge cases and error conditions in core functionality; integration points between components; complex validation or calculation logic. Do not write tests for: third-party library and framework functionality; simple CRUD without custom logic; trivial getters/setters and static configuration; obvious functionality that would break immediately if incorrect. Combine related scenarios into one test where it reads well.

</details>

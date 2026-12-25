---
id: 1
group: "evaluation"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Evaluation support target in HealthCore

## Objective
Give HealthCore's tests (Linux) and LabelScanning's tests (Apple-only) one shared copy of the fixtures' expected values, the recording format and the scoring, in a Foundation-only target of HealthCore's package that the app never links. Move `RecognizedPage` into HealthCore so OCR text can be recorded and read on Linux.

## Skills Required
swift (SwiftPM targets, Codable value types), swift-testing.

## Acceptance Criteria
- [ ] `RecognizedPage` lives in `Packages/HealthCore/Sources/HealthCore/LabelScanning/`, is `Codable`, and is no longer declared in `Packages/LabelScanning`. Its public name, fields and `isEmpty` are unchanged.
- [ ] HealthCore's package has a library product and target `LabelScanEvaluation` (depends on `HealthCore`, no resources, Foundation only). `HealthCoreTests` and `LabelScanningTests` depend on it. `project.yml` and the watch app do not name it.
- [ ] The target holds: the expected values type (moved from `EvaluationTests.swift`, loading `expected.json`), the recording type (see notes), and the scoring (moved from `EvaluationTests.compare` and `summary`).
- [ ] Scoring scores every run of a fixture. Its summary counts a field as right only when it is right in every run, counts flags by reason, and lists values flagged as filled or replaced from the label's text with whether each is right, apart from flag precision for the other reasons. (The filled and replaced reasons do not exist yet: take the set of "corrected" reasons as a parameter or a predicate so task 6 can supply it.)
- [ ] HealthCore tests cover the scoring on hand-written data: a field right in 2 of 3 runs counts as wrong; number tolerance (the larger of 0.5 and 5 %; energy within 5 kcal); text compared ignoring case, spacing and punctuation; flags grouped by reason.
- [ ] `cd Packages/HealthCore && swift test` passes on Linux with no warnings (`swift test -Xswiftc -warnings-as-errors`).
- [ ] `scripts/mac-vm/run.sh packages` passes (exit status 75 means no VM ran: say so, do not treat it as a failure).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftPM (`Packages/HealthCore/Package.swift`, `Packages/LabelScanning/Package.swift`), Swift Testing, Codable. No Apple-only imports in HealthCore or the new target.

## Input Dependencies
None.

## Output Artifacts
- `RecognizedPage` in HealthCore (Codable).
- The `LabelScanEvaluation` product: expected values, recording format, scoring. Tasks 2 and 8 use it.

## Implementation Notes
<details>

- `RecognizedPage` is declared today in `Packages/LabelScanning/Sources/LabelScanning/DocumentReader.swift` and uses only Foundation types. Move the struct as it is (add `Codable`; it is already `Equatable` and `Sendable`). Files that use it already import HealthCore, or need `import HealthCore` added (check `HealthTracker/Scanning/LabelScanService.swift`, `HealthTracker/RecipeImport/RecipeImportSamples.swift` and the LabelScanning tests). This is the plan's "Foundation-only value type in HealthCore"; moving the type means no mapping code is needed.
- New target, following `ReferenceFoodSources` in `Packages/HealthCore/Package.swift` (a target that is not linked into the app): `.target(name: "LabelScanEvaluation", dependencies: ["HealthCore"])` at `Packages/HealthCore/Sources/LabelScanEvaluation/`, plus `.library(name: "LabelScanEvaluation", targets: ["LabelScanEvaluation"])` so another package's test target can depend on it. In `Packages/LabelScanning/Package.swift` the test target gains `.product(name: "LabelScanEvaluation", package: "HealthCore")`.
- Expected values: move `ExpectedValues` out of `Packages/LabelScanning/Tests/LabelScanningTests/EvaluationTests.swift` and make it public. Keep `ExpectedValuesTests` working.
- Recording type (one per fixture, written to `LabelScanningEvaluation/Fixtures/<product>/recording.json` by task 2). Suggested shape: the macOS version string, the scan language, and `runs`: for each run the front and panel `RecognizedPage`, the model's raw `ScannedLabel` (nil when the scan gave no draft), the strategy's raw value and, when there was no draft, why. Encode with sorted keys and pretty printing so diffs read well. Provide load and save helpers that take the product folder URL.
- Fixtures folder lookup: `Packages/LabelScanning/Tests/LabelScanningTests/Fixtures.swift` finds the repository root from `#filePath`. Put the same lookup in the new target only if both test targets need it; otherwise leave it where it is and let HealthCore's replay test (task 8) do its own lookup.
- Scoring: move `EvaluationTests.compare` and `summary` and keep their rules. `FieldResult` should also carry the flags' reasons for the field, not only "flagged".
- Do not change `LabelDraftBuilder`, the scanner or the evaluation's behaviour here beyond what moving the code needs. Task 2 changes the evaluation.
- The Linux job runs `.github/scripts/check-ui-apostrophes.sh`; this task adds no UI text.
- Test philosophy ("write a few tests, mostly integration"). Write tests for: custom business logic and algorithms; critical user workflows and data transformations; edge cases and error conditions in core functionality; integration points between components; complex validation or calculation logic. Do not write tests for: third-party library and framework functionality; simple CRUD without custom logic; trivial getters/setters and static configuration; obvious functionality that would break immediately if incorrect. Combine related scenarios into one test where it reads well.

</details>

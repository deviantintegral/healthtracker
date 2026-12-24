---
id: 2
group: "evaluation"
dependencies: [1]
status: "completed"
created: 2026-12-22
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Scan report, recordings and attribution in the evaluation

## Objective
Make every evaluation miss traceable: the scanner's report carries the OCR text and raw reading it used, the evaluation writes a `recording.json` for each fixture, scores every run, and says for each wrong field where the value was lost.

## Skills Required
swift (the LabelScanning package), swift-testing.

## Acceptance Criteria
- [ ] `ScanReport` carries the front and panel `RecognizedPage` the scan used and the model's raw `ScannedLabel` (nil when there was no reading). The app's callers compile unchanged.
- [ ] `RepeatScans` takes the OCR text from the report and no longer reads OCR a second time; its "OCR text identical" line compares what the model was given.
- [ ] The evaluation writes `LabelScanningEvaluation/Fixtures/<product>/recording.json` for every fixture, with all 3 runs, using task 1's recording type.
- [ ] The report scores every run, and its summary counts a field as right only when it is right in every run.
- [ ] For each wrong field the report gives the OCR line for it (or "none"), the model's row for it (or "none"), and the stage that lost it: OCR, the model, or the normaliser.
- [ ] When OCR text differs between runs, the report shows the lines that differ.
- [ ] A fixture test that runs on CI fails on a malformed `recording.json` and passes when a fixture has none.
- [ ] Stubbed tests (no Apple Intelligence) cover: the report carrying OCR text and the raw reading, the recording written from stubbed runs and read back equal, and the attribution for one field lost at each of the three stages.
- [ ] The evaluation is still skipped without `LABEL_SCANNING_EVALUATION=1`.
- [ ] `scripts/mac-vm/run.sh packages` passes, then `scripts/mac-vm/run.sh build` (exit status 75: no VM ran, say so).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/LabelScanning` (`LabelScanner.swift`, `PreparedLabelScan.swift`), its tests (`EvaluationTests.swift`, `RepeatScans.swift`, `LabelScannerTests.swift`, `FixtureMetadataTests.swift`), task 1's `LabelScanEvaluation` product. Apple-only: it can't be built on Linux, so verify on a Mac VM or CI and say which.

## Input Dependencies
Task 1: `RecognizedPage` in HealthCore, the recording type, the scoring.

## Output Artifacts
- A scanner report with OCR text and the raw reading (task 9 passes that text to the draft builder).
- An evaluation that writes recordings and an attribution report (the user runs it for task 4).

## Implementation Notes
<details>

- In `LabelScanner.scan(prepared:)`, `ready.input` (a `LabelReaderInput`) holds `frontText` and `panelText`, and `reading.scanned` is the model's raw `ScannedLabel`. Add them to `ScanReport` as optional or defaulted properties set where the report is finished (`finish`), so `scan(front:panel:)` and the app are untouched.
- `RepeatScans.Run` already has `frontText` and `panelText`; fill them from the report and delete the separate `read(_:with:)` calls and the `pageReader` parameter if nothing else needs it.
- Attribution for a wrong field, in order: (1) no OCR line names the field's nutrient → "OCR"; (2) the model's raw rows have no row for it, or a row with a different amount → "model"; (3) the model's row is right but the draft's value is wrong or missing → "normaliser". For name and brand: "OCR" when the expected words are not in the front's text, otherwise "model". Use `NutrientNameMatcher.match` to find a nutrient's OCR line (table rows first, else the transcript's lines) and model row. Keep this logic small and in the test target or the evaluation-support target; it is a report, not an app rule.
- Markdown cells: a "|" in OCR text breaks a table cell; `RepeatScans.report` already escapes it. Do the same for the new columns.
- Write recordings with task 1's save helper into `Fixtures.directory/<product>/recording.json`. `latest-report.md` stays uncommitted (it is in `.gitignore`); recordings are committed by the user after the first run.
- Extend `ExpectedValuesTests` (or the fixture tests beside it) to decode every `recording.json` that exists. Do not require one: none exists until the user's first run.
- Keep the timing table and the per-run summary lines as they are.
- Update the doc comment on `EvaluationTests` to describe the recordings and every-run scoring.
- Do not change the model's instructions or `LabelDraftBuilder` here: the first run must measure today's behaviour.
- Test philosophy ("write a few tests, mostly integration"). Write tests for: custom business logic and algorithms; critical user workflows and data transformations; edge cases and error conditions in core functionality; integration points between components; complex validation or calculation logic. Do not write tests for: third-party library and framework functionality; simple CRUD without custom logic; trivial getters/setters and static configuration; obvious functionality that would break immediately if incorrect. Combine related scenarios into one test where it reads well.

</details>

---
id: 2
group: "label-scanning"
dependencies: [1]
status: "completed"
created: 2026-12-07
skills:
  - swift-concurrency
  - foundation-models
complexity_score: 7
complexity_notes: "Concurrency and cancellation across tasks; kept as one task because the prepared scan, the shared pipeline and its timing are one API whose parts can't be tested apart."
execution_profile: "demanding"
---
# Prepared label scan, prompt budget once, prewarm and per-stage timing

## Objective
In `Packages/LabelScanning`, add a prepared scan (`LabelScanner.prepare()`, `PreparedLabelScan`, `LabelScanner.scan(prepared:)`) that prewarms the on-device session, runs OCR per photo as it's added and the prompt budget once the photos are known, with `scan(front:panel:)` sharing the same implementation. Scale each photo once per size during the prompt budget. Record per-stage durations and emit signposts.

## Skills Required
Swift concurrency (tasks, cancellation, Sendable), Foundation Models.

## Acceptance Criteria
- [ ] The prompt sent to the model is unchanged (instructions, text, photos and sizes, `PromptBudget` choice).
- [ ] `scan(prepared:)` and `scan(front:panel:)` give the same outcome for the same photos (stub test).
- [ ] Replaced, removed or swapped photos never leak stale OCR or plans; cancelling stops OCR and the model; Read Label before OCR finishes awaits it (stub tests).
- [ ] Each scaled size is made once per scan and the same plan is chosen (unit test).
- [ ] The scan returns per-stage durations and the time before and after Read Label; signposts when the app passes an `OSSignposter`.
- [ ] `scripts/mac-vm/run.sh packages` passes with no warnings (or exit 75, then CI).

## Technical Requirements
`Synchronization.Mutex`, `OSSignposter`, `LanguageModelSession.prewarm()`, `EarlyScanWork` from task 1.

## Input Dependencies
Task 1.

## Output Artifacts
New public API used by the evaluation (task 3) and the app (task 4).

## Implementation Notes
<details>
Tests: write a few, mostly integration, with stubbed OCR and readers; don't test framework behaviour. Keep LabelScanning free of UI frameworks.
</details>

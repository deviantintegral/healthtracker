---
id: 4
group: "labelscanning"
dependencies: [2, 3]
status: "completed"
created: 2026-12-03
skills:
  - swift
  - foundation-models
complexity_score: 6
complexity_notes: "The model call and the orchestration share one stubbed seam; splitting them would duplicate the seam and its tests."
---
# Foundation Models parsing pipeline with availability, context budget and tier selection

## Objective
Turn OCR output and photos into a `LabelDraft` with the on-device Foundation Models model behind the `LanguageModel` protocol, with a typed "unavailable" result, prompt-size control, and tier selection that uses Private Cloud Compute only when the app supplies it.

## Skills Required
swift, foundation-models.

## Acceptance Criteria
- [x] `@Generable` `GeneratedLabel` mirrors `ScannedLabel` (name, brand, net quantity, basis text, serving texts, nutrient rows, uncertain fields) with `@Guide` descriptions and converts to `ScannedLabel`.
- [x] `LabelReader` protocol (the stub seam). `FoundationModelLabelReader` tries guided generation with image attachments first and, if that throws, falls back to an image-to-text transcription followed by a text-only guided call. The strategy used is reported.
- [x] `PromptBudget` decides, from the context size and token counts, whether to send both images, a downscaled panel, the panel only, or OCR text only. Deterministic and unit-tested.
- [x] `ModelTierSelector` picks on-device or PCC from whether the app supplied a PCC model, its availability, and on-device availability. It returns a typed `ScanUnavailableReason` instead of throwing.
- [x] `LabelScanner.scan(front:panel:) async -> ScanOutcome` runs OCR, selection, the reader and `LabelDraftBuilder`, and returns a draft (with tier and strategy), `.unavailable(reason)` or `.failed`. A PCC error falls back to on-device.
- [x] `PrivateCloudComputeLanguageModel` is not referenced anywhere in the package.
- [x] LabelScanning tests with stubs cover the pipeline flow to a flagged draft, the unavailable fallback, budget downscaling decisions and PCC selection, and pass on CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
FoundationModels (iOS/macOS 27): `LanguageModelSession(model: some LanguageModel, instructions:)`, `respond(generating:) { prompt with Attachment(cgImage) }`, `SystemLanguageModel.default.availability`, `contextSize`, `tokenCount(for: some PromptRepresentable)`.

## Input Dependencies
Tasks 2 (`LabelDraftBuilder`) and 3 (`DocumentReader`).

## Output Artifacts
`LabelScanner`, `ScanOutcome`, `LabelReader`, `ModelTierSelector` for the app (task 5) and the evaluation (task 10).

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- The spike ("does guided generation accept image attachments?") can't run on CI or Linux. Implement guided-first with automatic fallback, record the strategy per scan, and let the device evaluation report which one ran. Record this in the plan as unverified.
- Instructions: per-serving vs per-100 basis, bilingual Canadian labels (one value per nutrient), ignore %DV columns, keep kJ and kcal as separate rows, report uncertain fields.
- Downscale with CoreGraphics to a longest side of 1024 then 768 px.
- No network APIs; the app creates the PCC model only under its build flag.
</details>

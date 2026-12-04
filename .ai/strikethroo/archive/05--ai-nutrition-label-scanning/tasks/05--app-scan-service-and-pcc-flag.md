---
id: 5
group: "app"
dependencies: [4]
status: "completed"
created: 2026-12-03
skills:
  - swift
  - xcode-build-config
complexity_score: 5
---
# App scan service, stubbed scanner and the PCC build flag

## Objective
Wire the LabelScanning package into the app: a service that runs a scan and maps its outcome onto plan 3's `FoodDraft`, a stub scanner selected by a launch argument for UI tests, and a `HEALTHTRACKER_PCC` build flag (off by default) that adds the PCC entitlement and lets the app hand `PrivateCloudComputeLanguageModel` to the scanner.

## Skills Required
swift, xcode-build-config.

## Acceptance Criteria
- [x] `project.yml` adds the `LabelScanning` package to the app target.
- [x] `LabelScanService` (app, `@MainActor`) runs `LabelScanner` for a front and/or panel image and returns a `ScanReview` (the `FoodDraft`, its flags, the photos and an optional unavailable or failure reason).
- [x] `FoodDraft(labelDraft:)` maps name, brand, basis, serving sizes and nutrients.
- [x] With launch argument `-stub-label-scanner YES`, the service returns a canned draft with at least one flagged field, without OCR or a model.
- [x] `Config/HealthTracker.xcconfig` gains `HEALTHTRACKER_PCC = NO`. Entitlements are chosen from both flags; the PCC entitlement exists only in the PCC entitlements files. `HEALTHTRACKER_PCC` is added to `SWIFT_ACTIVE_COMPILATION_CONDITIONS` when on. `PrivateCloudComputeLanguageModel` appears only inside `#if HEALTHTRACKER_PCC`.
- [x] `Config/Local.xcconfig.example` documents the flag. CI builds the default configuration (no PCC entitlement).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XcodeGen `project.yml`, xcconfig variable indirection (as for `HEALTHTRACKER_CLOUDKIT`), SwiftUI-free service code in `HealthTracker/Scanning/`.

## Input Dependencies
Task 4 (`LabelScanner`, `ScanOutcome`).

## Output Artifacts
`LabelScanService`, `ScanReview`, `FoodDraft(labelDraft:)` for tasks 6–8 and 12.

## Implementation Notes
<details>
- Entitlement key `com.apple.developer.private-cloud-compute` (Boolean true) is taken from Apple developer forum posts; Apple's docs don't name it. Mark it unverified in a comment.
- Entitlement matrix: `HEALTHTRACKER_ENTITLEMENTS_$(HEALTHTRACKER_CLOUDKIT)_$(HEALTHTRACKER_PCC)`; NO_NO empty, YES_NO the existing CloudKit files, NO_YES a PCC-only file, YES_YES CloudKit + PCC per platform.
- No unit test: the mapping is plain field copying; the UI test (task 9) exercises the stubbed path.
- App code can't be built in the Linux VM; CI compiles it.
</details>

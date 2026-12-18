---
id: 5
group: "scan-sheet"
dependencies: [3]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Barcode and photo steps: words, honest notice, auto-advance

## Objective
B9, D16 and B10's small change: "No Barcode" and device-neutral footers, a before-reading Apple Intelligence notice, and an iOS photo step that moves on and reopens the camera by itself.

## Skills Required
SwiftUI (iOS, UIKit camera via representable) and XCUITest.

## Acceptance Criteria
- [ ] The barcode step's button reads "No Barcode" (`scan-skip` unchanged). iOS footer: "Barcode won't scan? Choose No Barcode to take photos of the label instead."; the Mac footers say "No barcode? Choose No Barcode to add photos of the label." No "Tap"/"Click Skip" remains (`grep -rn "Skip to" HealthTracker` finds none).
- [ ] `ScanUnavailableReason` (Packages/LabelScanning) has a before-reading message per reason (e.g. "Apple Intelligence is turned off, so labels can't be read now. The photos will wait in To Review."); `ScanFoodSheet.intelligenceNotice` uses it; the review after reading keeps `message`.
- [ ] iOS: setting the front photo (camera or Photos) moves to step 2; step 2 shows the front photo as a small row with Retake (back to step 1). The camera opens on entering the photo step and again for the panel after a camera front photo, only when camera access is authorized, the camera is available and not stubbed, and only from the cover's `onDismiss` (issue #56). The Mac is unchanged.
- [ ] `ScanFlowTests`/`BarcodeTests` updated for the new strings; a gate test takes the front photo with the stub camera and asserts step 2 appears with the front row; `testAppleIntelligenceOffKeepsThePhotos` asserts the new notice text; evidence captures step 2.
- [ ] `swift test --package-path Packages/LabelScanning` (Mac), `build`, `ios --changed`, `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`ScanFoodSheet.swift` (barcode step footers ~315/338, `photosContent`, `readLabelButton`, `addCapturedPhoto`, `addPhotos`), `Packages/LabelScanning/Sources/LabelScanning/ModelSelection.swift`.

## Input Dependencies
Task 3 (same file; avoids conflicts).

## Output Artifacts
The renamed barcode step that task 9 extracts.

## Implementation Notes
<details>
- Auto-open check: `AVCaptureDevice.authorizationStatus(for: .video) == .authorized && UIImagePickerController.isSourceTypeAvailable(.camera) && !LabelScanService.isStubbed`.
- Remember whether the front came from the camera (`capturedSlot == .front` in `addCapturedPhoto`); if so set `cameraSlot = .panel` after adding it.
- The auto-opening camera can't be tested in CI (camera stubbed): list it as unverified in the PR.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality; do not test framework behaviour, trivial getters/setters or static configuration. Combine related scenarios into one test where it reads well.
</details>

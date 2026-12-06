---
id: 2
group: "barcode-sheet"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swiftui-macos
  - xcuitest
complexity_score: 6
complexity_notes: "One sheet's macOS branch plus its UI tests; follows CaptureSheet's existing presenter pattern."
execution_profile: "standard-implementation"
---
# Scan with Camera… and Scan Label's photo slots in the Mac barcode sheet

## Objective
On macOS, `BarcodeCaptureSheet` offers Scan with Camera… at the barcode step (the camera's barcode mode from task 1), uses `PhotoSlotSection` for its Front and Nutrition Panel slots, and presents one single-file panel, one Photos picker and one camera sheet outside the form for the step and both slots. macOS UI tests cover the flow with the stub camera and attach the plan's screenshots. iOS is unchanged.

## Skills Required
SwiftUI on macOS (sheets, `fileImporter`, `photosPicker`); XCUITest on macOS.

## Acceptance Criteria
- [ ] `grep -n 'allowsMultipleSelection: true' HealthTracker/Scanning` has no matches.
- [ ] `grep -n 'PhotoSlotSection' HealthTracker/Scanning/BarcodeCaptureSheet.swift` shows it used for the Mac's front and panel slots.
- [ ] The macOS barcode step shows Choose File… (`barcode-choose`), Choose from Photos… (`barcode-choose-photos`) and, with a camera or in stub mode, Scan with Camera… (`barcode-scan-camera`, VoiceOver label "Scan the barcode with a camera").
- [ ] New macOS UI tests in `HealthTrackerUITests/BarcodeTests.swift` pass on the Mac VM: `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/BarcodeTests -only-testing:HealthTrackerUITests/ScanFlowTests` (exit 0; 75 means no VM, say so).
- [ ] The iOS build still compiles (`scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/BarcodeTests`, or a build-for-testing for iOS) with no new warnings.

## Technical Requirements
- Files: `HealthTracker/Scanning/BarcodeCaptureSheet.swift`, `HealthTrackerUITests/BarcodeTests.swift`.
- Follow `CaptureSheet.swift`'s macOS branch: `targetSlot`, `.fileImporter` single file, `.photosPicker(isPresented:)`, `.sheet(isPresented: $cameraShown, onDismiss:)`, `.observes(…)` for each presenter flag (issue #34), `canTakePhoto` from `MacCamera.hasCamera` in `.task` unless stubbed, `unreadable` messages and `photosLoads`.
- UI test rules: never `swipeUp()`/`swipeDown()` (use `scroll(to:in:)`), `waitUntilSettled` before pressing anything that animates in, the shared wait helpers (`waitToExist`, `waitToDisappear`), never `sleep`.

## Input Dependencies
Task 1: `ScannedBarcode`, `MacCamera(onBarcode:)`, StubCamera's barcode mode, `StubCamera.hasCamera`, the identifiers `camera-barcode-scanning` and `camera-cancel`.

## Output Artifacts
The Mac barcode sheet and its UI tests with screenshots named `Barcode Mac …` for the PR.

## Implementation Notes
Test philosophy: "write a few tests, mostly integration". Test critical user flows and integration points; don't test framework behaviour or trivial code. Combine scenarios into a few UI tests.

<details>
<summary>Detailed guidance</summary>

**Sheet state (macOS only, inside `#if os(macOS)`)**
- `@State private var target: ScanSlot?` — nil means the barcode step; `.front`/`.panel` a slot (`ScanSlot` is HealthCore's; `ScanPhotos` has a `ScanSlot` subscript). You may replace the private `Slot` enum with `ScanSlot` on both platforms if it simplifies; keep iOS behaviour identical.
- `photosPickerShown`, `cameraShown`, `capturedPhoto: CGImage?`, `scannedBarcode: ScannedBarcode?`, `unreadable: Set<ScanSlot>`, `barcodeUnreadable: Bool`, `photosLoads: [ScanSlot: UUID]`, `canTakePhoto = LabelScanService.isStubbed && StubCamera.hasCamera`.
- `.task`: `if !LabelScanService.isStubbed { canTakePhoto = MacCamera.hasCamera }`; `choosesFiles` → `choose(.file, for: nil)` (File > New Food from Barcode Photo… ⌥⌘O still opens the file panel for the barcode photo; title and shortcut unchanged).

**Presenters (macOS), outside the form, once:**
- `.fileImporter(isPresented:allowedContentTypes: [.image])` single file. For the barcode step: an unreadable file sets `barcodeUnreadable` (show "This file isn't a photo HealthTracker can read." in the step, identifier `barcode-message`); a readable one goes through today's `add([image])` path (reads the barcode; no barcode → `noBarcodeFound` section with Add from Photos Instead). For a slot: `set(image, in: slot)` like CaptureSheet (nil → slot message).
- iOS's `.fileImporter` (only used by `choosesFiles`) also becomes single-file; it uses the first file anyway.
- `.photosPicker(isPresented: $photosPickerShown, selection: $pickerItem, matching: .images)` and the `onChange(of: pickerItem)` load like CaptureSheet's, routing to the barcode step or the slot by `target`. Keep iOS's `PhotosPicker` buttons and their `pickerSlot` handling as they are.
- `.sheet(isPresented: $cameraShown, onDismiss: useCameraResult) { camera }` where `camera` is: barcode step → `StubCamera(barcodePhoto: LabelScanService.samplePhotos().front, onBarcode: …)` in stub mode, else `MacCamera(onBarcode: …)`; slot → `StubCamera(photo: sample[slot], onFinish: …)` in stub mode, else `MacCamera(onFinish: …)`. The callbacks store the result and set `cameraShown = false`. `useCameraResult` (runs after the camera has closed, issue #56): a scanned barcode → `Task { await found(scan.gtin, front: scan.photo) }`; a photo → `set(photo, in: slot)`.
- `.observes(cameraShown)`, `.observes(fileImporterShown)`, `.observes(photosPickerShown)` (the modifier exists; see CaptureSheet).
- `.frame(minWidth: 460, minHeight: 520)` like CaptureSheet if the slots need the room.

**Barcode step (macOS)**
- Intro text: with a camera, "Scan the barcode with a camera or your iPhone, or add a photo of the product that shows its barcode: choose a file or a photo from Photos, drop or paste it here, or use File > Import from iPhone or iPad." Without: "Add a photo of the product that shows its barcode: choose a file or a photo from Photos, drop or paste it here, or use File > Import from iPhone or iPad. To scan with a camera here, connect a camera or bring your iPhone close to this Mac, then open Scan Barcode again." (Close to Scan Label's intro; keep it plain.)
- Buttons in an `HStack`: Choose File… (`barcode-choose`), Choose from Photos… (`barcode-choose-photos`), and if `canTakePhoto` Scan with Camera… (`barcode-scan-camera`, `.accessibilityLabel("Scan the barcode with a camera")`). Use `Button` for Photos (presenter is outside the form), not an inline `PhotosPicker`.
- Keep the stub's Use Sample Barcode / Use Unknown Barcode section and the `noBarcodeFound` section. Don't touch the toolbar (No Barcode stays; #166 is separate).

**Slots (macOS)**
- In `photoSection`, macOS uses `PhotoSlotSection(title:accessibilityName:identifier:image:message:canTakePhoto:choose:remove:)` with identifiers `barcode-front` / `barcode-panel` and names `String(localized: "front photo")` / `String(localized: "nutrition panel photo")`. `choose` sets `target` and the presenter flag; `remove` clears the slot, its message and pending Photos load. iOS keeps its current section exactly.
- Drop and paste keep `add(_:to:)`'s rules (fill empty slots in order).

**UI tests (BarcodeTests.swift, inside `#if os(macOS)`)** — stub args `["-stub-label-scanner", "YES", "-barcode-region", "CA"]` (the existing `stub`). Screenshot names start `Barcode Mac` and are numbered for the flow:
1. `testMacCameraScansAProductLight` / `…Dark` (shared helper with `-ui-appearance`): Foods → `pressToolbarButton("scan-barcode", label: "Scan Barcode", in:)` → wait `barcode-scan-camera` → screenshot "Barcode Mac 01 Barcode step, <appearance>" → press it → (stub reports after ~1 s) `barcode-found-name` contains "PEANUT BUTTER" → screenshot "Barcode Mac 03 Found, empty panel, <appearance>" → press `barcode-panel-take-photo` → `camera-use-photo` → press → wait gone → `barcode-panel-photo` → screenshot "Barcode Mac 04 Found with panel, <appearance>" → `barcode-check-label` → `food-row-PEANUT BUTTER` and `pending-scan-PEANUT BUTTER`.
2. `testMacCameraScansAnUnknownBarcode`: add `-sample-barcode 006200000017` (unknown UPC-A) → scan with camera → `barcode-unknown-code` and `barcode-front-photo` (the scanned still) exist → `barcode-panel-take-photo` → use photo → screenshot "Barcode Mac 05 Unknown barcode with photos" → `barcode-read-later` → `pending-scan-Pineapple Passion Mango Cocktail`.
3. `testMacCameraScansFromAddFood`: Log → `empty-meal-add-Lunch` → `entry-scan-barcode` → `barcode-scan-camera` → `barcode-found-name` → `barcode-save` → `entry-amount` exists (the found food reached the entry form).
4. `testMacCameraScanningStateAndNoCamera`: for appearance in light, dark: launch with `-stub-camera-barcode none` → scan with camera → `camera-barcode-scanning` → screenshot "Barcode Mac 02 Scanning, <appearance>" → `camera-cancel` → wait gone → `barcode-scan-camera` still there; terminate. Then launch with `-stub-camera-state absent` → open Scan Barcode → assert `barcode-scan-camera` doesn't exist and `barcode-choose` does → screenshot "Barcode Mac 06 Barcode step without a camera".
- Look at `ScanFlowTests.swift` (`takeBothPhotosWithTheCamera`, `testCameraUnavailableStates`) and `UITestSupport.swift` for helpers (`element`, `press`, `waitUntilGone` exists privately in BarcodeTests, `attachScreenshot`).
- Existing iOS tests and the cross-platform tests must keep passing unchanged.

**Verify** with the Mac VM commands in the acceptance criteria and read the output (including `warning:`). Commit nothing; the orchestrator commits per phase.
</details>

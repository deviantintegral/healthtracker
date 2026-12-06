---
id: 39
summary: "Give the Mac Scan Barcode sheet a camera: live barcode scanning from the camera preview, and Take Photo… for the front and panel photos as in Scan Label, reusing plan 20's Mac camera"
created: 2026-12-05
---

# Plan: Mac Camera for Scan Barcode

## Original Work Order

> **#165: macOS Scan Barcode is missing the camera option**
>
> It should be the same as scanning a label.

## Plan Clarifications

The plan was first written and refined autonomously. The user then answered its one open question (2026-12-05). Each row gives its source.

| Question | Answer |
| --- | --- |
| What does "the same as scanning a label" mean on the Mac? | Auto-resolved, from `CaptureSheet.swift`, `PhotoSlotSection.swift` and `BarcodeCaptureSheet.swift`. Since plan 20, Mac Scan Label gives each photo slot Choose File…, Choose from Photos… and Take Photo… (`PhotoSlotSection`), with one camera sheet (`MacCamera`) presented outside the form. Mac Scan Barcode has no camera anywhere: its barcode step offers Choose File… and Choose from Photos…, and its Front and Nutrition Panel slots offer Choose File… and Choose from Library. The barcode sheet gets a camera everywhere it asks for a photo or a barcode, through the same camera sheet and slot buttons. |
| How does the Mac camera read the barcode? | **User (2026-12-05)**: live from the camera preview, as iOS does. The camera sheet looks for a barcode in the video frames (Vision barcode detection on `AVCaptureVideoDataOutput` frames) and closes by itself when it finds one. (The other options were taking a photo and then reading it, or doing that first and live scanning later.) |
| How is the front photo taken when the barcode is read live? (refinement) | Assumption: the moment a valid barcode is detected, the camera takes a full-resolution still with its existing photo output, and the sheet closes with the barcode and that still. The still becomes the front photo, as an opened photo is today. If the still fails, the video frame the barcode was found in is used instead, so a found barcode always has a front photo. The user doesn't review the still: a wrong front photo can be replaced with the slot's buttons in the photos step, or doesn't matter in the found step. |
| What is the barcode step's button called? (refinement) | Assumption: **Scan with Camera…**, since the sheet scans instead of taking a photo. The slots keep Scan Label's **Take Photo…**. |
| Which barcodes, and when is one accepted? (refinement) | Auto-resolved, from `LiveBarcodeScanner` (iOS) and `BarcodeReader`. EAN-13, EAN-8 and UPC-E (UPC-A reads as EAN-13), accepted on the first one that makes a valid `GTIN` (check digit included), as iOS does. The still-photo reader and the live reader share the observation-to-GTIN mapping in `BarcodeReader`. |
| Do the Front and Nutrition Panel slots change too? | Auto-resolved, from the work order. Yes. On the Mac, the barcode sheet's slots use `PhotoSlotSection`: empty, Choose File…, Choose from Photos… and Take Photo…; with a photo, Replace (the same three) and Remove. Take Photo… opens the camera in photo mode, unchanged from Scan Label. |
| Which camera, and what about Continuity Camera? | Auto-resolved, from plan 20 and `MacCamera.swift`. The same camera sheet in both modes: the system's preferred camera first (a nearby iPhone with Continuity Camera when there is one), a menu of every camera, and the no-camera and denied states. Barcode mode drops Take Photo, Retake and Use Photo, and says "Point the camera at the barcode." |
| When are the camera buttons shown? | Auto-resolved, from `CaptureSheet`. When `MacCamera.hasCamera` is true or in stub mode, checked once when the sheet opens, as Scan Label does. Otherwise they're hidden and the intro says how to get a camera. |
| What do the file panel and Photos picker do now? (refinement) | Assumption: as in Scan Label after plan 20, one single-file panel, one Photos picker and one camera sheet serve the barcode step and both slots, remembering which one asked. The barcode step's panel already uses only the first of several chosen files, so single selection loses nothing. Unreadable files and Photos items show the slot's message, as in Scan Label. Drop, paste and File > Import from iPhone or iPad stay on the whole sheet, with today's rules. |
| Does File > New Food from Barcode Photo… (⌥⌘O) change? | Assumption: no. It still opens the sheet with the file panel open for the barcode photo. Its title and shortcut stay. |
| How do UI tests on CI simulate a live detection? (refinement) | Assumption: CI's Macs have no camera. In stub mode, Scan with Camera… presents `StubCamera` in barcode mode: it shows the sample front photo as its "preview", and once it has appeared it reports `UITestSeed.sampleBarcode` (so `-sample-barcode` picks a known or unknown product) with the sample front photo, and closes itself, through the same presentation and callback as the real camera. A stub-only launch argument keeps it scanning without a result, so the scanning state can be screenshotted and cancelled. `-stub-camera-state none|denied` still shows those states. The slots' stub camera returns the sample front or panel photo, as in Scan Label. |
| Does the camera's denied message fit barcodes? (refinement) | Assumption: it says "To take photos of labels, …". It is shared, so it becomes "To scan barcodes and take photos of labels, …". The no-camera message is already general. |
| Does iOS change? | Auto-resolved: no. iOS scans live with `DataScannerViewController` and already has Take Photo in each slot. |
| Are new entitlements or Info.plist keys needed? | Auto-resolved, from `Config/HealthTracker.xcconfig` and `HealthTracker/Info.plist`. No. Plan 20 added `ENABLE_RESOURCE_ACCESS_CAMERA = YES` and `NSCameraUseContinuityCameraDeviceType`. Video data output needs no more. |
| Backwards compatibility? | Auto-resolved: none needed. No data, schema, backup, sync or settings change. Only the Mac sheet's buttons and the camera sheet change. |
| Is #166 ("Remove the No barcode button") part of this plan? | Auto-resolved: no. It is a separate bug about the barcode step's toolbar, and it touches the same sheet. See Notes. |
| How is the real camera checked? | Auto-resolved, from the "Mac blockers" practice and #136. CI and the Mac VMs have no camera, so the real path is unverified. The checks are added to #136 (real-Mac camera checks from plan 20) as a comment, so there is one list. |

## Executive Summary

On the Mac, Scan Label can take photos with any camera the Mac can see, but Scan Barcode can't use a camera at all: the user has to take a photo elsewhere and open, drop or paste it. This plan gives the barcode sheet a camera in two places.

At the barcode step, **Scan with Camera…** opens plan 20's camera sheet in a new barcode mode. It reads barcodes live from the video frames with Vision, as iOS does with its live scanner, and closes by itself on the first valid barcode (user's answer). At that moment it takes a full-resolution still, which becomes the front photo. The Front and Nutrition Panel slots switch to Scan Label's `PhotoSlotSection`, so both sheets offer the same Choose File…, Choose from Photos… and Take Photo….

The change is in the app target on macOS only: `BarcodeCaptureSheet`, a barcode mode in `MacCamera` and `StubCamera`, and a shared GTIN mapping in `BarcodeReader`. iOS is unchanged. CI covers the flow with the stub camera, which simulates a detection. The real live scanning can only be checked on a real Mac.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The Mac barcode step offers Choose File… and Choose from Photos…, and says to take the photo with an iPhone through File > Import from iPhone | It also offers Scan with Camera…, which reads the barcode live and closes by itself | #165, user's answer |
| `MacCamera` only takes photos | It also has a barcode mode: video frames read with Vision, a still taken on detection | Live scanning, reusing plan 20's camera |
| The barcode sheet's Mac slots offer Choose File… and Choose from Library, and Remove when filled | They use `PhotoSlotSection`: Choose File…, Choose from Photos…, Take Photo…, then Replace and Remove | "The same as scanning a label" |
| The barcode sheet's file panel allows several files | One single-file panel, Photos picker and camera serve the barcode step and both slots | Matches Scan Label after plan 20 |
| In stub mode, the barcode step reaches a product only through Use Sample Barcode | The stub camera in barcode mode simulates a live detection | UI tests and screenshots on CI |

### Background

- `BarcodeCaptureSheet` has three steps: `barcode` (waiting for a barcode), `found(product)` (a bundled product, with an optional panel photo to check it) and `photos(gtin)` (front and panel photos for an unknown barcode). On the Mac, a photo added at the barcode step is read with `BarcodeReader.gtin(in:)` and kept as the front photo; no barcode shows "No barcode was found in that photo." with Add from Photos Instead. `found(_:front:)` already takes a barcode and a front photo, which is what the camera returns.
- iOS uses VisionKit's `DataScannerViewController` (iOS only) through `LiveBarcodeScanner`, which reports the first valid EAN-13, EAN-8 or UPC-E once.
- Plan 20 built `MacCamera`: `MacCameraModel` (state, device list, permission) and a private `CaptureController` that owns the `AVCaptureSession` on its own queue with an `AVCapturePhotoOutput`, unmirrored. It also built `StubCamera` for both platforms with `-stub-camera-state none|denied`, `PhotoSlotSection`, and the rule that the camera is presented once from outside the form with its result added in `onDismiss` (#56/#57).
- The sheet opens from the Foods toolbar, from Log > Add Food > Scan Barcode (`EntryForm`), and from File > New Food from Barcode Photo… (⌥⌘O).
- #136 lists what plan 20 left for a real Mac.

## Architectural Approach

```mermaid
graph LR
  subgraph Sheet["BarcodeCaptureSheet (macOS)"]
    Step[Barcode step<br/>Choose File… · Photos… · Scan with Camera…]
    Front[Front slot<br/>PhotoSlotSection]
    Panel[Panel slot<br/>PhotoSlotSection]
    Drop[Whole sheet: drop · paste · Import from iPhone]
  end
  subgraph Cam["MacCamera (one session)"]
    Photo[Photo mode<br/>unchanged]
    Live[Barcode mode<br/>video frames → Vision]
    Still[Still on detection<br/>photo output]
  end
  Stub[StubCamera<br/>simulated detection]
  Map[BarcodeReader<br/>observation → GTIN]

  Step -- Scan with Camera… --> Live
  Live --> Map
  Live --> Still
  Front & Panel -- Take Photo… --> Photo
  Cam -. stub mode .-> Stub
  Still -- barcode + front --> Found[found / photos step<br/>unchanged]
  Stub --> Found
  Step -- file · Photos · drop --> Map
```

### Barcode Mode in the Mac Camera

**Objective**: Read a barcode live from the Mac's camera, as iOS does (user's answer), reusing plan 20's camera.

- `MacCamera` takes a mode: photo (today's behaviour, for Scan Label and the slots) or barcode, with a callback that receives the barcode and the front photo. Both modes share the device list, camera menu, preferred camera, permission and no-camera states, and stopping the session when the sheet closes.
- In barcode mode, `CaptureController` also adds an `AVCaptureVideoDataOutput` to the same session, unmirrored like the photo output (a mirrored barcode doesn't read), discarding late frames, with its delegate on its own queue. Frames are read with Vision barcode detection for EAN-13, EAN-8 and UPC-E, at most one frame at a time and a few frames a second, so a slow Mac isn't kept busy.
- The first observation that makes a valid `GTIN` stops further reading. The controller then takes a still with the photo output (largest photo size, as in photo mode), and the model calls the callback with the barcode and the still, or the detection frame as a `CGImage` if the still fails. The sheet then closes.
- The observation-to-GTIN mapping moves into `BarcodeReader`, used by both the still-photo reader and the live reader, so both accept exactly the same codes.
- Barcode mode shows the preview with "Point the camera at the barcode." and no Take Photo, Retake or Use Photo; Cancel (Escape) and the camera menu stay. A short "Barcode found" state shows while the still is taken, so the sheet doesn't seem to freeze.

### Barcode Step: Scan with Camera…

**Objective**: Start the live scan from the barcode sheet.

- The barcode step's buttons become Choose File…, Choose from Photos… and, when a camera is connected or in stub mode, **Scan with Camera…** (identifier `barcode-scan-camera`, VoiceOver label "Scan the barcode with a camera").
- When the camera closes with a result, the sheet calls `found(gtin, front: photo)` in `onDismiss`, which moves on to the user's own food, the found step or the photos step, with the still as the front photo. Cancel leaves the barcode step as it was.
- The intro names the camera when there is one, and otherwise says to connect a camera or bring an iPhone close and open Scan Barcode again, as Scan Label's intro does.

### Photo Slots: The Same as Scan Label

**Objective**: Give the barcode sheet's Front and Nutrition Panel photos the same buttons as Scan Label's.

- On the Mac, the found step's Nutrition Panel slot and the photos step's Front and Nutrition Panel slots use `PhotoSlotSection`, with identifiers `barcode-front-…` and `barcode-panel-…` and the same VoiceOver names as Scan Label ("front photo", "nutrition panel photo"). Take Photo… opens the camera in photo mode.
- A photo from a slot's button replaces that slot. Drop and paste keep today's barcode-sheet rules (`add(_:to:)`), which already fill empty slots in order.
- The iOS slots are unchanged.

### One Set of Presenters

**Objective**: Present the file panel, Photos picker and camera once, outside the form (#56/#57), for the barcode step and both slots.

- The sheet keeps which control asked (the barcode step, the front or the panel), as `CaptureSheet` does with `targetSlot`, and opens the camera in barcode mode for the step and photo mode for a slot.
- The file panel takes one file. A file or Photos item that can't be read shows the slot's message ("This file isn't a photo HealthTracker can read."), or for the barcode step the same text in the step.
- The camera is presented with `.sheet(…, onDismiss:)`, and its result is used once it has closed. `canTakePhoto` is set from `MacCamera.hasCamera` when the sheet opens, except in stub mode.

### Stub Mode

**Objective**: Cover the flow on CI, whose Macs have no camera.

- In stub mode, the camera buttons present `StubCamera`, which honours `-stub-camera-state`. In barcode mode it shows the sample front photo with the barcode-mode text, then reports `UITestSeed.sampleBarcode` and the sample front photo once it has appeared, through the same callback and dismissal as the real camera. A stub-only launch argument (for example `-stub-camera-barcode none`) keeps it scanning without a result. In photo mode it returns the sample front or panel photo, as in Scan Label.
- The live reader's Vision path can't run on CI. The shared observation-to-GTIN mapping is covered where it can be (the existing still-photo reader paths and HealthCore's `GTIN` tests).
- The camera's denied message changes to "To scan barcodes and take photos of labels, …" for both sheets.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Webcams may not focus well enough to read a barcode**: many built-in and USB webcams have fixed focus and work best at arm's length.
    - **Mitigation**: live reading retries every frame while the user moves the package, which is easier than retaking stills; Continuity Camera (an iPhone, which focuses) is the camera macOS picks first; Cancel and Choose File… stay available.
- **Misreads**: a blurry frame could decode as a wrong code with a valid check digit.
    - **Mitigation**: the same rule as iOS (only EAN/UPC symbologies and a valid check digit). The found step shows the product and barcode before Save, and Cancel goes back. If misreads show up on a real Mac, requiring the same code in two frames in a row is the follow-up.
- **CPU and heat from reading frames**.
    - **Mitigation**: discard late frames, read one frame at a time and only a few a second, and stop reading after the first detection and when the sheet closes.
- **The still taken after detection may be blurry or miss the moment**.
    - **Mitigation**: the detection frame is the fallback; in the photos step the front photo can be replaced with the slot's buttons.
- **The camera sheet presented three levels deep** (Log > Add Food > Scan Barcode > camera) and closing itself.
    - **Mitigation**: plan 20 found the nested Scan Label path worked. A macOS UI test scans from Add Food as well as from the Foods toolbar, with the stub camera closing itself.
</details>

<details>
<summary>Implementation Risks</summary>

- **Changing shared camera code could break Scan Label**: `MacCamera` and `StubCamera` are used by Scan Label and plan 19's recipe import (PR #144).
    - **Mitigation**: photo mode stays the default and behaves as now; the video data output is only added in barcode mode. Scan Label's macOS `ScanFlowTests` must pass unchanged.
- **Existing Mac barcode UI tests use the old slot identifiers** (`barcode-choose-…`, `barcode-library-…`, `barcode-remove-…`).
    - **Mitigation**: move them to the `PhotoSlotSection` identifiers in the same change; iOS identifiers stay.
- **Overlap with #166** (removing the No Barcode button) in the same sheet's barcode step.
    - **Mitigation**: keep the toolbar as it is here. Whichever lands second rebases. See Notes.
- **No real camera on CI, the Mac VMs or the Linux VM**.
    - **Mitigation**: the stub camera covers the flow; the real path is listed as unverified in the PR and added to #136.
</details>

## Success Criteria

### Primary Success Criteria

1. On macOS, with a camera or in stub mode, the barcode step offers Scan with Camera…. The camera sheet closes by itself when it reads a barcode, and the sheet reaches the user's own food, the found step or the photos step, with the still as the front photo.
2. On macOS, the barcode sheet's Front and Nutrition Panel slots offer Choose File…, Choose from Photos… and Take Photo…, then Replace and Remove, the same as Scan Label's.
3. With `-stub-label-scanner`, macOS UI tests (a) scan with the stub camera, reach the found product, take the panel with the panel slot's Take Photo… and Check Label; (b) scan an unknown barcode (`-sample-barcode` set to an unknown code), take the panel with Take Photo… and Read Later, with the scanned front already in the Front slot; (c) scan from Log > Add Food; and (d) show the scanning state and Cancel. Scan Label's macOS `ScanFlowTests` and the iOS barcode and scan tests pass unchanged.
4. `swift test` in `Packages/HealthCore` still passes, and CI passes.
5. Screenshots on macOS, in light and dark mode, of the barcode step with and without a camera, the barcode-mode camera sheet while scanning, the found step with an empty and a filled panel slot, and the photos step with the scanned front and a panel, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`. Numbered step screenshots show the barcode step → scanning → found → panel flow.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0.
2. On the Mac VM (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`), run the macOS `BarcodeTests` and `ScanFlowTests` before pushing.
3. Run `grep -n 'allowsMultipleSelection: true' HealthTracker/Scanning` and confirm no matches; `grep -n 'PhotoSlotSection' HealthTracker/Scanning/BarcodeCaptureSheet.swift` and confirm it is used; `grep -n 'AVCaptureVideoDataOutput' HealthTracker/Scanning/MacCamera.swift` and confirm it is added only in barcode mode.
4. Push and confirm CI passes with `gh run watch`; inspect failures with `gh run view --log-failed`.
5. UI tests attach screenshots (XCUITest attachments, exported to CI's `ui-media` artifact) with realistic sample data (the bundled peanut butter barcode, the drawn sample photos): the states in Success Criteria 5, plus numbered steps for the flow, since XCTest records no video under `xcodebuild test`. Download them with `gh run download <run-id> -n ui-media`, look at each, and check it against Demo Readiness: VoiceOver labels name the barcode step or slot, no truncation, dark mode correct.
6. Embed the screenshots in the PR per POST_EXECUTION's "Pull Request UI Evidence", read the body back and confirm every attachment URL returns HTTP 200.
7. Add a comment to #136 listing what needs a real Mac, and list the same items as unverified in the PR: live reading with the built-in camera, a USB webcam and a Continuity Camera iPhone (EAN-13, UPC-A and UPC-E packages); how quickly it reads and whether it misreads; CPU use while scanning; the still taken on detection (sharp, unmirrored, the right moment) and the frame fallback; the sheet closing by itself, including from Log > Add Food; the permission prompt when the barcode step is the first camera use; switching cameras mid-scan; and Take Photo… in the slots.

## Documentation

Yes:

- **README.md**: in "Barcodes", the "On the Mac" paragraph adds Scan with Camera… (reads the barcode live from the built-in, USB or Continuity Camera camera and keeps a photo as the front) and Take Photo… for the front and panel photos.
- **CLAUDE.md / AGENTS.md**: no change. No AGENTS.md exists.

## Resource Requirements

### Development Skills

AVFoundation capture on macOS (`AVCaptureVideoDataOutput` alongside `AVCapturePhotoOutput`, sample buffer delegates, queues), Vision barcode detection on pixel buffers, SwiftUI on macOS (sheets, `PhotosPicker`, `fileImporter`), the existing `MacCamera` and `PhotoSlotSection`, XCUITest on macOS.

### Technical Infrastructure

Xcode with the macOS 27 SDK (CI or the `utm-mac-1` VM), `xcodegen`. AVFoundation and Vision (system frameworks). No new dependencies, entitlements or Info.plist keys. A real Mac with a camera and an iPhone for the user's manual check.

## Integration Strategy

The change is confined to the macOS side of `BarcodeCaptureSheet`, a barcode mode in `MacCamera` and `StubCamera`, the shared GTIN mapping in `BarcodeReader`, one string in `CameraUnavailableView`, the macOS UI tests and README. Photo mode, `PhotoSlotSection`, the barcode lookup, pending scans and iOS are unchanged.

## Notes

### Ordering With Other Plans

- **Lands after:** plan 20 (Mac photo import and cameras, archived) and plan 28 (build warnings CI gate, archived), both done. Plans 32 and 35 (barcodes, archived) built the sheet.
- **Lands before:** plan 24 (UI text review), recommended, so it reviews the new barcode-step and camera strings.
- **No required order (whichever lands second rebases):**
  - #166 (remove the No Barcode button): the same sheet's barcode-step toolbar. This plan doesn't change the toolbar.
  - plan 19 (recipe import, PR #144): reuses `MacCamera` and `PhotoSlotSection`. This plan adds a mode to `MacCamera` without changing photo mode, and changes the shared denied string.
  - plan 23 (Add Food dialog, PR #147): changes `EntryForm`, which opens Scan Barcode. The entry point is unchanged here.
- Open PRs checked on 2026-12-05: none change `BarcodeCaptureSheet.swift`, `MacCamera.swift` or `PhotoSlotSection.swift`. PRs #156 and #143 touch `BarcodeTests.swift` and `ScanFlowTests.swift`, and several touch README; rebase before opening the PR.

### #166

#166 asks for the barcode step's No Barcode button to go, "disabled, like how the Scan Label button works". It is a separate bug fix with its own PR, kept out of scope here. If it lands first, this plan keeps whatever toolbar it leaves.

### Out of Scope

Reading several barcodes at once, highlighting the barcode in the preview, a manual Take Photo fallback in barcode mode, any change to iOS or the barcode lookup, and #166.

### Change Log

- 2026-12-05: Created (st-create-plan) autonomously for #165.
- 2026-12-05: Refinement (st-refine-plan, autonomous clarification). Baseline review found: the slots' change was implied but not stated (now its own row and section); the multi-select file panel and unreadable-file handling were unspecified (resolved to match Scan Label); the stub reader finds no barcode, so CI couldn't reach the found step through the camera (stub hook added); the denied copy names only labels (generalised); the nested Add Food path wasn't tested (risk and UI test added); and real-camera checks had no home (a comment on #136). Live reading versus photo-then-read was left as the one Open row.
- 2026-12-05: The user chose live reading from the camera preview (option B); the row is now marked **User**, and no open rows remain. Refinement (st-refine-plan) for that answer: replaced the photo-then-read barcode step with a barcode mode in `MacCamera` (video data output plus Vision, a still taken on detection with the frame as fallback) started by Scan with Camera…; shared the GTIN mapping between the still and live readers; redesigned the stub camera to simulate a detection and a scanning state; added risks for misreads, CPU use, the post-detection still and breaking Scan Label's shared camera; and widened the real-Mac checks for #136. The slots, presenters, ordering and #166 notes are unchanged.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Barcode mode for the Mac and stub cameras] --> 002[Task 002: Mac barcode sheet camera and slots, UI tests]
    002 --> 003[Task 003: README]
```

### ✅ Phase 1: Camera barcode mode
**Parallel Tasks:**
- ✔️ Task 001: Barcode mode for the Mac camera and the stub camera

### ✅ Phase 2: Barcode sheet
**Parallel Tasks:**
- ✔️ Task 002: Scan with Camera… and Scan Label's photo slots in the Mac barcode sheet (depends on: 001)

### ✅ Phase 3: Documentation
**Parallel Tasks:**
- ✔️ Task 003: README: the Mac barcode camera (depends on: 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- `MacCamera` has a barcode mode: an `AVCaptureVideoDataOutput` (added only in barcode mode, unmirrored, late frames discarded) read with Vision about four times a second for EAN-13, EAN-8 and UPC-E; on the first valid GTIN it takes a full-resolution still (the detection frame if that fails) and closes. Photo mode is unchanged.
- `BarcodeReader.gtin(payload:symbology:)` is the one GTIN rule for the still-photo and live readers.
- `StubCamera` has a barcode mode that reports `UITestSeed.sampleBarcode` about a second after it appears; `-stub-camera-barcode none` keeps it scanning, and `-stub-camera-state absent` hides the camera buttons (`StubCamera.hasCamera`).
- The Mac barcode sheet offers Choose File…, Choose from Photos… and Scan with Camera… at the barcode step, and `PhotoSlotSection` for its Front and Nutrition Panel slots, with one single-file panel, Photos picker and camera sheet outside the form.
- The shared denied message mentions barcodes. README "Barcodes" describes the Mac camera.
- Verification: `swift test` in HealthCore (251 tests) passed; on the Mac VM, macOS `BarcodeTests` + `ScanFlowTests` (17 tests) and iOS `BarcodeTests` (9 tests) passed with no build warnings, after the review fixes.

### Noteworthy Events
- Task 2's agent stopped during a usage-limit pause before running its tests; the orchestrator ran the VM tests. A first macOS run was killed partway through (exit 144) after every BarcodeTests test passed; the rerun passed.
- Review gate JSON line (the gate always skips in this environment):
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. …","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. …"}`
- Independent review (fresh subagent on `git diff origin/main...HEAD`). Fixed:
  1. Cancel could be overridden by a barcode found while the still was being taken (and the stub's late report): Cancel now stops the model at once, `finishBarcode` checks `stopped`, and the sheet keeps only the camera's first result.
  2. A slow Photos load at the barcode step could fill the panel after the camera moved the sheet on: `addBarcodePhoto` drops it unless the step is still `.barcode`.
  3. The live reader could stop for good if a barcode arrived while the camera was briefly unavailable: it starts reading again.
  4. Possible retain cycle through the video output's delegate: `stop()` removes the output.
  5. `CIContext` is now created lazily.
  6. `pickerSlot` moved under `#if os(iOS)`.
  Ignored: the iOS file importer becoming single-selection (harmless; only the first file was ever used) and `set(_:_:)` being unreachable on macOS (shared with iOS's `add(_:to:)`, no warning).

- Demo Readiness check on CI's screenshots: "Choose from Photos…" was truncated in the light barcode step. The step's buttons now stay on one row when they fit and stack otherwise (checked on the Mac VM).

### Necessary follow-ups
- Real-Mac checks (no camera on CI or the VMs) are added to #136.
- #166 (remove No Barcode) is separate and untouched.
